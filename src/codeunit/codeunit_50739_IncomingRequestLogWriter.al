codeunit 50739 "Incoming Request Log Writer"
{
    // Runs in its OWN session (StartSession from codeunit 50737), so its Insert/Modify is committed independently of the
    // API request's transaction and survives a rollback of the request. Fail-silent: nobody waits for this session.
    // Carrier.Operation: 0 = insert the log row (status Received), 1 = mark Completed, 2 = store the error text.
    TableNo = "Incoming Request Log Carrier";
    Access = Internal;
    Permissions = tabledata "Incoming Request Log Entry" = im;

    trigger OnRun()
    begin
        case Rec.Operation of
            0:
                InsertRow(Rec);
            1:
                // the row is inserted by another session that may not have committed yet: retry ~3 s
                ApplyStatus(Rec."Log ID", true, Rec."Success HTTP Code", '', 15);
            2:
                ApplyStatus(Rec."Log ID", false, 0, Rec."Error Text", 15);
        end;
    end;

    local procedure InsertRow(var Carrier: Record "Incoming Request Log Carrier")
    var
        LogEntry: Record "Incoming Request Log Entry";
        OutStr: OutStream;
        PayloadText: Text;
        i: Integer;
        ChunkRef: FieldRef;
        RecRef: RecordRef;
    begin
        LogEntry.Init();
        LogEntry."Entry No." := 0;
        LogEntry."Request ID" := Carrier."Request ID";
        LogEntry."Log ID" := Carrier."Log ID";
        LogEntry."Request Status" := LogEntry."Request Status"::Received;
        LogEntry."Request DateTime" := Carrier."Request DateTime";
        LogEntry."User ID" := Carrier."User ID";
        LogEntry.Method := Carrier.Method;
        LogEntry."API Page ID" := Carrier."API Page ID";
        LogEntry."API Page Name" := Carrier."API Page Name";

        RecRef.GetTable(Carrier);
        for i := 1 to 8 do begin
            ChunkRef := RecRef.Field(10 + i);
            PayloadText += Format(ChunkRef.Value);
        end;
        LogEntry.Payload.CreateOutStream(OutStr, TextEncoding::UTF8);
        OutStr.WriteText(PayloadText);
        LogEntry.Insert();
    end;

    // Completed = true: Status Completed + HttpCode. Completed = false: only the error text (status stays Received).
    // Attempts > 1: the row may not be committed yet, so Get() is retried with Sleep(200).
    // Returns false when the row was never found.
    procedure ApplyStatus(LogId: Guid; Completed: Boolean; HttpCode: Integer; ErrorText: Text; Attempts: Integer): Boolean
    var
        LogEntry: Record "Incoming Request Log Entry";
        i: Integer;
    begin
        LogEntry.SetCurrentKey("Log ID");
        LogEntry.SetRange("Log ID", LogId);
        for i := 1 to Attempts do begin
            if LogEntry.FindFirst() then begin
                if Completed then begin
                    LogEntry."Request Status" := LogEntry."Request Status"::Completed;
                    LogEntry."Success HTTP Code" := HttpCode;
                end else
                    LogEntry."Error Text" := CopyStr(ErrorText, 1, MaxStrLen(LogEntry."Error Text"));
                LogEntry.Modify();
                exit(true);
            end;
            if i < Attempts then
                Sleep(200);
        end;
        exit(false);
    end;
}
