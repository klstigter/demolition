// Incoming Request Logger
// KNOWN LIMITATIONS
//  (a) AL cannot read the raw HTTP body of an API request, so the payload is a reconstruction of the
//      record as BC received it in the page trigger (non-default, non-FlowField, non-blob fields).
//  (b) The log row lives in the same transaction as the request; if the request later errors and
//      rolls back, the log row is rolled back too.
//  (c) PATCH and PUT cannot be told apart in AL, so both are logged as 'PATCH/PUT'.
// SCOPE: every custom API page that calls this codeunit logs; no registration is needed. Standard BC API pages
// do not call it, so they are never logged. Logging is only active while "Daily Optimizer Setup"."Capture Incoming
// Payload" is on (read on every call, so a change takes effect immediately); when off, no log entry is created.
codeunit 50737 "Incoming Request Logger"
{
    Access = Public;
    SingleInstance = true;
    Permissions = tabledata "Incoming Request Log Entry" = i,
                  tabledata "Daily Optimizer Setup" = r;

    var
        CurrentRequestId: Guid;
        LastLogTime: DateTime;
        LastSessionId: Integer;

    procedure LogRecord(Method: Text[10]; APIPageId: Integer; APIPageName: Text[100]; RecVariant: Variant)
    var
        RecRef: RecordRef;
    begin
        RecRef.GetTable(RecVariant);
        LogRequest(Method, APIPageId, APIPageName, RecRef);
    end;

    // Same as LogRecord, plus Extra: JSON properties that are NOT fields of the record, i.e. API page variables
    // (e.g. "triggerPost", "DayPlanningSystemId" on page 50623). They are merged into the payload.
    procedure LogRecordWithExtra(Method: Text[10]; APIPageId: Integer; APIPageName: Text[100]; RecVariant: Variant; Extra: JsonObject)
    var
        RecRef: RecordRef;
    begin
        RecRef.GetTable(RecVariant);
        LogRequestWithExtra(Method, APIPageId, APIPageName, RecRef, Extra);
    end;

    procedure LogRequest(Method: Text[10]; APIPageId: Integer; APIPageName: Text[100]; var RecRef: RecordRef)
    var
        Extra: JsonObject;
    begin
        LogRequestWithExtra(Method, APIPageId, APIPageName, RecRef, Extra);
    end;

    procedure LogRequestWithExtra(Method: Text[10]; APIPageId: Integer; APIPageName: Text[100]; var RecRef: RecordRef; Extra: JsonObject)
    var
        LogEntry: Record "Incoming Request Log Entry";
        DailyOptimizerSetup: Record "Daily Optimizer Setup";
        Payload: JsonObject;
        ExtraToken: JsonToken;
        ExtraKey: Text;
        PayloadText: Text;
        OutStr: OutStream;
    begin
        DailyOptimizerSetup.SetLoadFields("Capture Incoming Payload");
        if not DailyOptimizerSetup.Get() then
            exit;
        if not DailyOptimizerSetup."Capture Incoming Payload" then
            exit;

        if RecRef.Number = Database::"Incoming Request Log Entry" then
            exit;

        LogEntry.Init();
        LogEntry."Request ID" := GetRequestId();
        LogEntry."Request DateTime" := CurrentDateTime();
        LogEntry."User ID" := CopyStr(UserId(), 1, MaxStrLen(LogEntry."User ID"));
        LogEntry.Method := Method;
        LogEntry."API Page ID" := APIPageId;
        LogEntry."API Page Name" := APIPageName;

        FillPayload(RecRef, Payload);
        foreach ExtraKey in Extra.Keys() do begin
            Extra.Get(ExtraKey, ExtraToken);
            Payload.Add(ExtraKey, ExtraToken);
        end;

        Payload.WriteTo(PayloadText);
        LogEntry.Payload.CreateOutStream(OutStr, TextEncoding::UTF8);
        OutStr.WriteText(PayloadText);
        LogEntry.Insert();
    end;

    // Groups log rows of one request (e.g. deep insert: header row + line rows, logged one after another in
    // the same transaction). Rule: same session and the previous log call was <= 5 s ago -> same Request ID.
    // Limit: two separate requests in the same session within 5 s would share an ID.
    local procedure GetRequestId(): Guid
    var
        NowTime: DateTime;
    begin
        NowTime := CurrentDateTime();
        // LastLogTime is a blank DateTime until the first call: never subtract a blank DateTime.
        if IsNullGuid(CurrentRequestId) or (SessionId() <> LastSessionId) or (LastLogTime = 0DT) then
            CurrentRequestId := CreateGuid()
        else
            if NowTime - LastLogTime > 5000 then
                CurrentRequestId := CreateGuid();
        LastLogTime := NowTime;
        LastSessionId := SessionId();
        exit(CurrentRequestId);
    end;

    local procedure FillPayload(var RecRef: RecordRef; var Payload: JsonObject)
    var
        FRef: FieldRef;
        i: Integer;
        ValueText: Text;
    begin
        for i := 1 to RecRef.FieldCount() do begin
            FRef := RecRef.FieldIndex(i);
            if FRef.Class = FieldClass::Normal then
                if not (FRef.Type in [FieldType::Blob, FieldType::Media, FieldType::MediaSet]) then begin
                    ValueText := Format(FRef.Value, 0, 9);
                    if not (ValueText in ['', '0', 'false', '00000000-0000-0000-0000-000000000000']) then
                        Payload.Add(FRef.Name, ValueText);
                end;
        end;
    end;
}
