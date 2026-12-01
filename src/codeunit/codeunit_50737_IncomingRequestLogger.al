// Incoming Request Logger
// KNOWN LIMITATIONS
//  (a) AL cannot read the raw HTTP body of an API request. Pages that pass a field map log the properties
//      PRESENT in the request (detected by each page field's OnValidate trigger, which fills SentFields),
//      named exactly as on the API page, with the value as stored in the record after validation. It is
//      still not the raw HTTP body, and a property BC ignores or never validates would be missed.
//      Callers that pass no field map (LogRecord) get the old behaviour: all non-default table fields.
//  (b) The log row is written in its OWN session (StartSession -> codeunit 50739 "Incoming Request Log Writer"), so
//      it is committed independently of the API request and survives an error/rollback of the request. Only the
//      field values of a record cross the session boundary (Blob fields do not), so the JSON payload is handed over
//      as 8 x Text[2048] chunks (table 50739, 16 KB) and rebuilt into the Payload blob. Honest limits:
//      (1) failures BEFORE the page's insert/modify/delete trigger runs (invalid JSON, wrong URL, authentication, or a
//          field-validation error while BC assigns the properties, e.g. 'The date is not valid') never reach AL
//          code, so nothing can be logged for them;
//      (2) the insert is asynchronous: rows of one request may land slightly out of order, and a row can appear a
//          few ms after the request returns. If StartSession fails, or the payload is over 16 KB, the logger falls
//          back to inserting in the request's own transaction (then the row IS rolled back with the request).
//  (c) PATCH and PUT cannot be told apart in AL, so both are logged as 'PATCH/PUT'.
//  (d) STATUS. Every row starts as 'Received' (written when the page trigger starts). When the page's own
//      insert/modify/delete trigger finished, the page calls MarkCompleted: the row becomes 'Completed' with 'Success HTTP Code'
//      = 201 (POST), 200 (PATCH/PUT) or 204 (DELETE). The real HTTP status code is NOT available to AL: that code is
//      simply the code BC returns on success for that method. Received without Completed = the request failed or had
//      not finished (the status update is asynchronous, like the insert). Errors before the page trigger runs are not
//      logged at all (see (b)1). 'Error Text' is only filled for code paths that catch their own error and call
//      MarkFailed before re-raising it (currently only page 50623 POST); for all other pages a failed request is
//      Received with an empty Error Text. AL pages have no OnAfterInsert/Modify/Delete trigger, so for pages whose
//      trigger returns true (BC performs the DB operation AFTER the trigger) MarkCompleted is called at the end of the
//      trigger: 'Completed' then means 'the page trigger finished without error'; an error raised later by the table's
//      own triggers/validation would still leave the row Completed. Pages that do the DML themselves and return false
//      (50623, 50606 lines, 50728/50730 lines) mark after their own DML. Deep insert: header and line rows each complete on their own trigger, so a
//      header row can be Completed although a later line failed and rolled the whole request back (a failed line
//      stays Received); a 'phantom' pre-header line row is marked Completed too. The row to update is the last row
//      logged for the same API page ID in this session (one request is handled in one session at a time).
// SCOPE: every custom API page that calls this codeunit logs; no registration is needed. Standard BC API pages
// do not call it, so they are never logged. Logging is only active while "Daily Optimizer Setup"."Capture Incoming
// Payload" is on (read on every call, so a change takes effect immediately); when off, no log entry is created.
codeunit 50737 "Incoming Request Logger"
{
    Access = Public;
    SingleInstance = true;
    Permissions = tabledata "Incoming Request Log Entry" = im,
                  tabledata "Daily Optimizer Setup" = r;

    var
        CurrentRequestId: Guid;
        LastLogTime: DateTime;
        LastSessionId: Integer;
        SynchronousForTest: Boolean;
        LastLogIds: Dictionary of [Integer, Guid];

    // Tests: insert the log row in the caller's session instead of a background session.
    procedure SetSynchronousForTest(Sync: Boolean)
    begin
        SynchronousForTest := Sync;
    end;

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

    // Same as LogRecord, but the payload only holds the FieldMap fields whose API name is in SentFields (key = table field name, value = API
    // control name; several API names for one table field are separated by '|'), named by the API control name.
    procedure LogRecordWithMap(Method: Text[10]; APIPageId: Integer; APIPageName: Text[100]; RecVariant: Variant; FieldMap: Dictionary of [Text, Text]; SentFields: List of [Text])
    var
        Extra: JsonObject;
    begin
        LogRecordWithMapAndExtra(Method, APIPageId, APIPageName, RecVariant, FieldMap, SentFields, Extra);
    end;

    procedure LogRecordWithMapAndExtra(Method: Text[10]; APIPageId: Integer; APIPageName: Text[100]; RecVariant: Variant; FieldMap: Dictionary of [Text, Text]; SentFields: List of [Text]; Extra: JsonObject)
    var
        RecRef: RecordRef;
    begin
        RecRef.GetTable(RecVariant);
        LogRequestWithExtra(Method, APIPageId, APIPageName, RecRef, Extra, FieldMap, SentFields);
    end;

    procedure LogRequest(Method: Text[10]; APIPageId: Integer; APIPageName: Text[100]; var RecRef: RecordRef)
    var
        Extra: JsonObject;
    begin
        LogRequestWithExtra(Method, APIPageId, APIPageName, RecRef, Extra);
    end;

    procedure LogRequestWithExtra(Method: Text[10]; APIPageId: Integer; APIPageName: Text[100]; var RecRef: RecordRef; Extra: JsonObject)
    var
        EmptyMap: Dictionary of [Text, Text];
        EmptySent: List of [Text];
    begin
        LogRequestWithExtra(Method, APIPageId, APIPageName, RecRef, Extra, EmptyMap, EmptySent);
    end;

    procedure LogRequestWithExtra(Method: Text[10]; APIPageId: Integer; APIPageName: Text[100]; var RecRef: RecordRef; Extra: JsonObject; FieldMap: Dictionary of [Text, Text]; SentFields: List of [Text])
    var
        LogEntry: Record "Incoming Request Log Entry";
        DailyOptimizerSetup: Record "Daily Optimizer Setup";
        Payload: JsonObject;
        ExtraToken: JsonToken;
        ExtraKey: Text;
        PayloadText: Text;
        OutStr: OutStream;
    begin
        // forget the Log ID of an earlier call of this page: if nothing is logged now, MarkCompleted must do nothing
        if LastLogIds.ContainsKey(APIPageId) then
            LastLogIds.Remove(APIPageId);
        DailyOptimizerSetup.SetLoadFields("Capture Incoming Payload");
        if not DailyOptimizerSetup.Get() then
            exit;
        if not DailyOptimizerSetup."Capture Incoming Payload" then
            exit;

        if RecRef.Number = Database::"Incoming Request Log Entry" then
            exit;

        LogEntry.Init();
        LogEntry."Request ID" := GetRequestId();
        LogEntry."Log ID" := CreateGuid();
        LogEntry."Request Status" := LogEntry."Request Status"::Received;
        LogEntry."Request DateTime" := CurrentDateTime();
        LogEntry."User ID" := CopyStr(UserId(), 1, MaxStrLen(LogEntry."User ID"));
        LogEntry.Method := Method;
        LogEntry."API Page ID" := APIPageId;
        LogEntry."API Page Name" := APIPageName;

        if FieldMap.Count() > 0 then
            FillPayloadFromMap(RecRef, FieldMap, SentFields, Payload)
        else
            FillPayload(RecRef, Payload);
        foreach ExtraKey in Extra.Keys() do begin
            Extra.Get(ExtraKey, ExtraToken);
            Payload.Add(ExtraKey, ExtraToken);
        end;

        Payload.WriteTo(PayloadText);
        LastLogIds.Set(APIPageId, LogEntry."Log ID");
        if not SynchronousForTest then
            if TryWriteInOwnSession(LogEntry, PayloadText) then
                exit;

        LogEntry.Payload.CreateOutStream(OutStr, TextEncoding::UTF8);
        OutStr.WriteText(PayloadText);
        LogEntry.Insert();
    end;

    // Log ID of the last row logged for this API page in this session (null = nothing logged / already marked).
    procedure GetLastLogId(APIPageId: Integer): Guid
    var
        LogId: Guid;
    begin
        if LastLogIds.Get(APIPageId, LogId) then;
        exit(LogId);
    end;

    // Called by the API page when its own insert/modify/delete finished: marks the last row of this page Completed.
    procedure MarkCompleted(APIPageId: Integer; Method: Text[10])
    var
        LogId: Guid;
    begin
        if not LastLogIds.Get(APIPageId, LogId) then
            exit;
        LastLogIds.Remove(APIPageId);
        MarkCompletedById(LogId, Method);
    end;

    procedure MarkCompletedById(LogId: Guid; Method: Text[10])
    begin
        SendStatus(LogId, 1, GetSuccessHttpCode(Method), '');
    end;

    // Stores the error text on the last row of this API page (status stays Received).
    procedure MarkFailed(APIPageId: Integer; ErrorText: Text)
    var
        LogId: Guid;
    begin
        if not LastLogIds.Get(APIPageId, LogId) then
            exit;
        LastLogIds.Remove(APIPageId);
        MarkFailedById(LogId, ErrorText);
    end;

    procedure MarkFailedById(LogId: Guid; ErrorText: Text)
    begin
        SendStatus(LogId, 2, 0, ErrorText);
    end;

    // The code BC returns on success; the real HTTP status is not available to AL.
    procedure GetSuccessHttpCode(Method: Text[10]): Integer
    begin
        case Method of
            'POST':
                exit(201);
            'DELETE':
                exit(204);
            'PATCH', 'PUT', 'PATCH/PUT':
                exit(200);
        end;
    end;

    // Operation 1 = Completed, 2 = error text. Own session (asynchronous, retries inside the session because the
    // insert session may not have committed the row yet); in tests / if StartSession fails: in the caller's session.
    local procedure SendStatus(LogId: Guid; Operation: Integer; HttpCode: Integer; ErrorText: Text)
    var
        Carrier: Record "Incoming Request Log Carrier";
        Writer: Codeunit "Incoming Request Log Writer";
        Started: Boolean;
    begin
        if IsNullGuid(LogId) then
            exit;
        if not SynchronousForTest then begin
            Carrier.Init();
            Carrier."Log ID" := LogId;
            Carrier.Operation := Operation;
            Carrier."Success HTTP Code" := HttpCode;
            Carrier."Error Text" := CopyStr(ErrorText, 1, MaxStrLen(Carrier."Error Text"));
            if TryStartSession(Carrier, Started) then
                if Started then
                    exit;
        end;
        Writer.ApplyStatus(LogId, Operation = 1, HttpCode, ErrorText, 1);
    end;

    // Hands the finished row to codeunit 50739 in a new session. False = nothing was started (caller falls back).
    local procedure TryWriteInOwnSession(var LogEntry: Record "Incoming Request Log Entry"; PayloadText: Text): Boolean
    var
        Carrier: Record "Incoming Request Log Carrier";
        Started: Boolean;
    begin
        if StrLen(PayloadText) > 8 * 2048 then
            exit(false);
        Carrier.Init();
        Carrier."Request ID" := LogEntry."Request ID";
        Carrier."Log ID" := LogEntry."Log ID";
        Carrier.Operation := 0;
        Carrier."Request DateTime" := LogEntry."Request DateTime";
        Carrier."User ID" := LogEntry."User ID";
        Carrier.Method := LogEntry.Method;
        Carrier."API Page ID" := LogEntry."API Page ID";
        Carrier."API Page Name" := LogEntry."API Page Name";
        SetChunks(Carrier, PayloadText);
        if not TryStartSession(Carrier, Started) then
            exit(false);
        exit(Started);
    end;

    local procedure SetChunks(var Carrier: Record "Incoming Request Log Carrier"; PayloadText: Text)
    var
        RecRef: RecordRef;
        ChunkRef: FieldRef;
        i: Integer;
    begin
        RecRef.GetTable(Carrier);
        for i := 1 to 8 do begin
            ChunkRef := RecRef.Field(10 + i);
            ChunkRef.Value := CopyStr(PayloadText, (i - 1) * 2048 + 1, 2048);
        end;
        RecRef.SetTable(Carrier);
    end;

    [TryFunction]
    local procedure TryStartSession(Carrier: Record "Incoming Request Log Carrier"; var Started: Boolean)
    var
        NewSessionId: Integer;
    begin
        Started := StartSession(NewSessionId, Codeunit::"Incoming Request Log Writer", CompanyName(), Carrier);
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

    local procedure FillPayloadFromMap(var RecRef: RecordRef; FieldMap: Dictionary of [Text, Text]; SentFields: List of [Text]; var Payload: JsonObject)
    var
        FRef: FieldRef;
        i: Integer;
        TableFieldName: Text;
        ApiNames: Text;
    begin
        for i := 1 to RecRef.FieldCount() do begin
            FRef := RecRef.FieldIndex(i);
            if FieldMap.Get(FRef.Name, ApiNames) then
                AddMappedField(FRef, ApiNames, SentFields, Payload);
        end;
        // System fields may not be returned by FieldIndex; AddMappedField skips names already added
        foreach TableFieldName in FieldMap.Keys() do
            if TableFieldName in ['SystemId', 'SystemCreatedAt', 'SystemCreatedBy', 'SystemModifiedAt', 'SystemModifiedBy'] then begin
                FRef := RecRef.Field(GetSystemFieldNo(TableFieldName));
                FieldMap.Get(TableFieldName, ApiNames);
                AddMappedField(FRef, ApiNames, SentFields, Payload);
            end;
    end;

    local procedure GetSystemFieldNo(FieldName: Text): Integer
    begin
        case FieldName of
            'SystemId':
                exit(2000000000);
            'SystemCreatedAt':
                exit(2000000001);
            'SystemCreatedBy':
                exit(2000000002);
            'SystemModifiedAt':
                exit(2000000003);
            'SystemModifiedBy':
                exit(2000000004);
        end;
    end;

    local procedure AddMappedField(var FRef: FieldRef; ApiNames: Text; SentFields: List of [Text]; var Payload: JsonObject)
    var
        ApiName: Text;
        ValueText: Text;
    begin
        if FRef.Class <> FieldClass::Normal then
            exit;
        if FRef.Type in [FieldType::Blob, FieldType::Media, FieldType::MediaSet] then
            exit;
        ValueText := Format(FRef.Value, 0, 9);
        // Only properties that were present in the request (SentFields), even when the value is blank/0/false
        foreach ApiName in ApiNames.Split('|') do
            if SentFields.Contains(ApiName) then
                if not Payload.Contains(ApiName) then
                    Payload.Add(ApiName, ValueText);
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
