codeunit 50602 "Incoming Request Log Test"
{
    // Tests for codeunit 50737 "Incoming Request Logger" and page 50736 "Incoming Request Log Entries".
    // API pages cannot be driven through TestPage, so the logger is called directly (as the API page triggers do).
    Subtype = Test;
    TestPermissions = Disabled;

    var
        TestCustNo: Code[20];

    local procedure Initialize()
    var
        LogEntry: Record "Incoming Request Log Entry";
        Logger: Codeunit "Incoming Request Logger";
    begin
        // Tests read the log right after logging: use the in-session insert (StartSession is not allowed in these tests anyway).
        Logger.SetSynchronousForTest(true);
        TestCustNo := 'IRLTST-CUST';
        LogEntry.DeleteAll();
        UnregisterPage(Page::"SkillCodeApi Opt");
        SetCapture(true);
    end;

    local procedure SetCapture(Capture: Boolean)
    var
        DailyOptimizerSetup: Record "Daily Optimizer Setup";
    begin
        if not DailyOptimizerSetup.Get() then begin
            DailyOptimizerSetup.Init();
            DailyOptimizerSetup.Insert();
        end;
        DailyOptimizerSetup."Capture Incoming Payload" := Capture;
        DailyOptimizerSetup.Modify();
    end;

    local procedure RegisterPage(PageId: Integer)
    var
        APIRecordExposed: Record "API Record Exposed Opti";
    begin
        if not APIRecordExposed.Get(PageId) then begin
            APIRecordExposed.Init();
            APIRecordExposed."API Page No." := PageId;
            APIRecordExposed.Insert();
        end;
    end;

    local procedure UnregisterPage(PageId: Integer)
    var
        APIRecordExposed: Record "API Record Exposed Opti";
    begin
        if APIRecordExposed.Get(PageId) then
            APIRecordExposed.Delete();
    end;

    local procedure CreateCustomer(var Customer: Record Customer)
    begin
        if Customer.Get(TestCustNo) then
            Customer.Delete(false);
        Customer.Init();
        Customer."No." := TestCustNo;
        Customer.Name := 'Log Test Customer';
        Customer."Credit Limit (LCY)" := 1234.5;
        Customer."Prices Including VAT" := true;
        Customer."Last Date Modified" := DMY2Date(5, 3, 2026);
        Customer.Insert(false);
    end;

    local procedure GetLastEntry(var LogEntry: Record "Incoming Request Log Entry")
    begin
        LogEntry.FindLast();
    end;

    local procedure GetPayload(LogEntry: Record "Incoming Request Log Entry"; var Payload: JsonObject)
    begin
        if not Payload.ReadFrom(LogEntry.GetPayloadText()) then
            Error('Payload is not valid JSON.');
    end;

    local procedure GetPayloadValue(Payload: JsonObject; FieldName: Text): Text
    var
        Token: JsonToken;
    begin
        if not Payload.Get(FieldName, Token) then
            exit('<missing>');
        exit(Token.AsValue().AsText());
    end;

    local procedure AssertAreEqual(Expected: Variant; Actual: Variant; ErrMsg: Text)
    begin
        if Format(Expected) <> Format(Actual) then
            Error('%1 Expected: %2, Actual: %3', ErrMsg, Format(Expected), Format(Actual));
    end;

    [Test]
    procedure GivenRegisteredPage_WhenLogRecordPost_ThenOneEntryWithPayload()
    var
        Customer: Record Customer;
        LogEntry: Record "Incoming Request Log Entry";
        Logger: Codeunit "Incoming Request Logger";
        Payload: JsonObject;
    begin
        Initialize();
        RegisterPage(Page::"SkillCodeApi Opt");
        CreateCustomer(Customer);

        Logger.LogRecord('POST', Page::"SkillCodeApi Opt", 'SkillCodes', Customer);

        AssertAreEqual(1, LogEntry.Count(), 'Log entry count.');
        GetLastEntry(LogEntry);
        AssertAreEqual('POST', LogEntry.Method, 'Method.');
        AssertAreEqual(Page::"SkillCodeApi Opt", LogEntry."API Page ID", 'API Page ID.');
        AssertAreEqual(UserId(), LogEntry."User ID", 'User ID.');
        GetPayload(LogEntry, Payload);
        AssertAreEqual(TestCustNo, GetPayloadValue(Payload, 'No.'), 'Payload No.');
        AssertAreEqual('Log Test Customer', GetPayloadValue(Payload, 'Name'), 'Payload Name.');
    end;

    [Test]
    procedure GivenRegisteredPage_WhenPatchAndDelete_ThenRightMethodsLogged()
    var
        Customer: Record Customer;
        LogEntry: Record "Incoming Request Log Entry";
        Logger: Codeunit "Incoming Request Logger";
        Payload: JsonObject;
    begin
        Initialize();
        RegisterPage(Page::"SkillCodeApi Opt");
        CreateCustomer(Customer);

        Logger.LogRecord('PATCH/PUT', Page::"SkillCodeApi Opt", 'SkillCodes', Customer);
        GetLastEntry(LogEntry);
        AssertAreEqual('PATCH/PUT', LogEntry.Method, 'PATCH/PUT method.');

        Logger.LogRecord('DELETE', Page::"SkillCodeApi Opt", 'SkillCodes', Customer);
        AssertAreEqual(2, LogEntry.Count(), 'Log entry count.');
        GetLastEntry(LogEntry);
        AssertAreEqual('DELETE', LogEntry.Method, 'DELETE method.');
        GetPayload(LogEntry, Payload);
        AssertAreEqual(TestCustNo, GetPayloadValue(Payload, 'No.'), 'DELETE payload No.');
    end;

    [Test]
    procedure GivenUnregisteredPage_WhenLogRecord_ThenEntryIsLogged()
    var
        Customer: Record Customer;
        LogEntry: Record "Incoming Request Log Entry";
        Logger: Codeunit "Incoming Request Logger";
    begin
        Initialize();
        CreateCustomer(Customer);

        Logger.LogRecord('POST', Page::"SkillCodeApi Opt", 'SkillCodes', Customer);

        AssertAreEqual(1, LogEntry.Count(), 'Log entry count.');
    end;

    [Test]
    procedure GivenCaptureOff_WhenLogRecord_ThenNoEntryCreated()
    var
        Customer: Record Customer;
        LogEntry: Record "Incoming Request Log Entry";
        Logger: Codeunit "Incoming Request Logger";
    begin
        Initialize();
        SetCapture(false);
        CreateCustomer(Customer);

        Logger.LogRecord('POST', Page::"SkillCodeApi Opt", 'SkillCodes', Customer);

        AssertAreEqual(0, LogEntry.Count(), 'Log entry count with capture off.');
    end;

    [Test]
    procedure GivenLogTableRecord_WhenLogRecord_ThenNoRecursion()
    var
        LogEntry: Record "Incoming Request Log Entry";
        Logger: Codeunit "Incoming Request Logger";
    begin
        Initialize();
        RegisterPage(Page::"Incoming Request Log Entries");
        LogEntry.Init();
        LogEntry.Insert();
        LogEntry.Reset();
        AssertAreEqual(1, LogEntry.Count(), 'Seed entry count.');

        Logger.LogRecord('POST', Page::"Incoming Request Log Entries", 'Log', LogEntry);

        AssertAreEqual(1, LogEntry.Count(), 'Log entry count after logging a log record.');
        UnregisterPage(Page::"Incoming Request Log Entries");
    end;

    [Test]
    procedure GivenCustomerRecord_WhenLogRecord_ThenPayloadIsFormattedAndFiltered()
    var
        Customer: Record Customer;
        LogEntry: Record "Incoming Request Log Entry";
        Logger: Codeunit "Incoming Request Logger";
        Payload: JsonObject;
    begin
        Initialize();
        RegisterPage(Page::"SkillCodeApi Opt");
        CreateCustomer(Customer);

        Logger.LogRecord('POST', Page::"SkillCodeApi Opt", 'SkillCodes', Customer);

        GetLastEntry(LogEntry);
        GetPayload(LogEntry, Payload);
        AssertAreEqual('2026-03-05', GetPayloadValue(Payload, 'Last Date Modified'), 'Date format.');
        AssertAreEqual('1234.5', GetPayloadValue(Payload, 'Credit Limit (LCY)'), 'Decimal format.');
        AssertAreEqual('true', GetPayloadValue(Payload, 'Prices Including VAT'), 'Boolean format.');
        AssertAreEqual('<missing>', GetPayloadValue(Payload, 'Address'), 'Empty field must be omitted.');
        AssertAreEqual('<missing>', GetPayloadValue(Payload, 'Balance'), 'FlowField must be omitted.');
        AssertAreEqual('<missing>', GetPayloadValue(Payload, 'Image'), 'Media must be omitted.');
    end;

    [Test]
    procedure GivenFieldMap_WhenFieldNotInSentFields_ThenNotLogged()
    var
        Customer: Record Customer;
        LogEntry: Record "Incoming Request Log Entry";
        Logger: Codeunit "Incoming Request Logger";
        FieldMap: Dictionary of [Text, Text];
        SentFields: List of [Text];
        Payload: JsonObject;
    begin
        Initialize();
        CreateCustomer(Customer);
        FieldMap.Add('No.', 'no');
        FieldMap.Add('Name', 'displayName');
        SentFields.Add('displayName');

        Logger.LogRecordWithMap('POST', Page::"SkillCodeApi Opt", 'SkillCodes', Customer, FieldMap, SentFields);

        GetLastEntry(LogEntry);
        GetPayload(LogEntry, Payload);
        AssertAreEqual('Log Test Customer', GetPayloadValue(Payload, 'displayName'), 'Sent mapped field uses API name.');
        AssertAreEqual('<missing>', GetPayloadValue(Payload, 'no'), 'Mapped field not sent must be omitted.');
        AssertAreEqual('<missing>', GetPayloadValue(Payload, 'Name'), 'Table field name must not be used.');
        AssertAreEqual('<missing>', GetPayloadValue(Payload, 'Credit Limit (LCY)'), 'Unmapped field must be omitted.');
    end;

    [Test]
    procedure GivenFieldMap_WhenSentFieldIsBlank_ThenStillLogged()
    var
        Customer: Record Customer;
        LogEntry: Record "Incoming Request Log Entry";
        Logger: Codeunit "Incoming Request Logger";
        FieldMap: Dictionary of [Text, Text];
        SentFields: List of [Text];
        Payload: JsonObject;
    begin
        Initialize();
        CreateCustomer(Customer);
        Customer.Address := '';
        Customer."Credit Limit (LCY)" := 0;
        FieldMap.Add('Address', 'addressLine1');
        FieldMap.Add('Credit Limit (LCY)', 'creditLimit');
        SentFields.Add('addressLine1');
        SentFields.Add('creditLimit');

        Logger.LogRecordWithMap('PATCH/PUT', Page::"SkillCodeApi Opt", 'SkillCodes', Customer, FieldMap, SentFields);

        GetLastEntry(LogEntry);
        GetPayload(LogEntry, Payload);
        AssertAreEqual('', GetPayloadValue(Payload, 'addressLine1'), 'Sent blank text must be logged.');
        AssertAreEqual('0', GetPayloadValue(Payload, 'creditLimit'), 'Sent zero must be logged.');
    end;

    [Test]
    procedure GivenMultipleCalls_WhenOpeningListPage_ThenDescendingReadOnly()
    var
        Customer: Record Customer;
        LogEntry: Record "Incoming Request Log Entry";
        Logger: Codeunit "Incoming Request Logger";
        LogPage: TestPage "Incoming Request Log Entries";
        FirstNo: Integer;
    begin
        Initialize();
        RegisterPage(Page::"SkillCodeApi Opt");
        CreateCustomer(Customer);

        Logger.LogRecord('POST', Page::"SkillCodeApi Opt", 'SkillCodes', Customer);
        GetLastEntry(LogEntry);
        FirstNo := LogEntry."Entry No.";
        Logger.LogRecord('PATCH/PUT', Page::"SkillCodeApi Opt", 'SkillCodes', Customer);
        GetLastEntry(LogEntry);
        if LogEntry."Entry No." <= FirstNo then
            Error('Entry No. did not increase.');

        LogPage.OpenView();
        AssertAreEqual(false, LogPage.Editable(), 'Page editable.');
        AssertAreEqual(false, LogPage.Method.Editable(), 'Method editable.');
        AssertAreEqual(LogEntry."Entry No.", LogPage."Entry No.".AsInteger(), 'First row is the newest entry.');
        LogPage.Next();
        AssertAreEqual(FirstNo, LogPage."Entry No.".AsInteger(), 'Second row is the older entry.');
        LogPage.Close();
    end;

    [Test]
    procedure GivenTwoLogCallsInARow_WhenLogRecord_ThenSameRequestId()
    var
        Customer: Record Customer;
        LogEntry: Record "Incoming Request Log Entry";
        Logger: Codeunit "Incoming Request Logger";
        FirstId: Guid;
    begin
        Initialize();
        RegisterPage(Page::"SkillCodeApi Opt");
        CreateCustomer(Customer);

        Logger.LogRecord('POST', Page::"SkillCodeApi Opt", 'SkillCodes', Customer);
        Logger.LogRecord('POST', Page::"SkillCodeApi Opt", 'SkillCodes', Customer);

        LogEntry.FindFirst();
        FirstId := LogEntry."Request ID";
        if IsNullGuid(FirstId) then
            Error('Request ID is empty.');
        LogEntry.FindLast();
        AssertAreEqual(FirstId, LogEntry."Request ID", 'Request ID of the second row.');
    end;

    [Test]
    procedure GivenJobJournalPayload_WhenLogHeaderThenLine_ThenRowsLoggedWithSameRequestId()
    var
        TempBatch: Record "Job Journal Batch" temporary;
        TempLine: Record "Job Journal Line" temporary;
        LogEntry: Record "Incoming Request Log Entry";
        Logger: Codeunit "Incoming Request Logger";
        Payload: JsonObject;
        FirstId: Guid;
    begin
        Initialize();
        RegisterPage(Page::"JobJournal Opt");
        RegisterPage(Page::"Job Journal Line API Opt.");

        TempBatch.Init();
        TempBatch."Journal Template Name" := 'PROJECT';
        TempBatch.Name := 'CONTOSO';
        TempBatch.Insert(false);

        TempLine.Init();
        TempLine."Journal Template Name" := 'PROJECT';
        TempLine."Journal Batch Name" := 'CONTOSO';
        TempLine."Line No." := 10000;
        TempLine."Line Type" := TempLine."Line Type"::Billable;
        TempLine."Posting Date" := DMY2Date(1, 12, 2026);
        TempLine."Document No." := 'TC-88958';
        TempLine."Job No." := '10000';
        TempLine."Job Task No." := '1010';
        TempLine.Type := TempLine.Type::Resource;
        TempLine."No." := 'MEMBER1';
        TempLine.Quantity := 8;
        TempLine."Unit of Measure Code" := 'UUR';
        TempLine."Gen. Prod. Posting Group" := 'SERVICES';
        TempLine.Skill := 'DATABASE';
        TempLine.Insert(false);

        Logger.LogRecord('POST', Page::"JobJournal Opt", 'JobJournals', TempBatch);
        Logger.LogRecord('POST', Page::"Job Journal Line API Opt.", 'JobJournalLines', TempLine);
        Logger.LogRecord('PATCH/PUT', Page::"Job Journal Line API Opt.", 'JobJournalLines', TempLine);
        Logger.LogRecord('DELETE', Page::"Job Journal Line API Opt.", 'JobJournalLines', TempLine);

        AssertAreEqual(4, LogEntry.Count(), 'Log entry count.');
        LogEntry.FindFirst();
        FirstId := LogEntry."Request ID";
        if IsNullGuid(FirstId) then
            Error('Request ID is empty.');
        LogEntry.Next();
        AssertAreEqual(FirstId, LogEntry."Request ID", 'Request ID of the line row.');
        GetPayload(LogEntry, Payload);
        AssertAreEqual('2026-12-01', GetPayloadValue(Payload, 'Posting Date'), 'Posting Date.');
        AssertAreEqual('TC-88958', GetPayloadValue(Payload, 'Document No.'), 'Document No.');
        AssertAreEqual('10000', GetPayloadValue(Payload, 'Job No.'), 'Job No.');
        AssertAreEqual('8', GetPayloadValue(Payload, 'Quantity'), 'Quantity.');

        UnregisterPage(Page::"JobJournal Opt");
        UnregisterPage(Page::"Job Journal Line API Opt.");
    end;

    [Test]
    procedure GivenRecordWithBlobMediaFlowFields_WhenLogRecord_ThenNoError()
    var
        Customer: Record Customer;
        Logger: Codeunit "Incoming Request Logger";
    begin
        Initialize();
        RegisterPage(Page::"SkillCodeApi Opt");
        CreateCustomer(Customer);
        Customer.CalcFields(Balance);

        Logger.LogRecord('POST', Page::"SkillCodeApi Opt", 'SkillCodes', Customer);
        Logger.LogRecord('PATCH/PUT', Page::"SkillCodeApi Opt", 'SkillCodes', Customer);
        Logger.LogRecord('DELETE', Page::"SkillCodeApi Opt", 'SkillCodes', Customer);
    end;

    [Test]
    procedure GivenSessionCannotStart_WhenLogRecord_ThenFallsBackToInSessionInsert()
    var
        Customer: Record Customer;
        LogEntry: Record "Incoming Request Log Entry";
        Logger: Codeunit "Incoming Request Logger";
        Payload: JsonObject;
    begin
        // In this test run StartSession is refused ('Sessions can only be started in tests ... TestIsolation Disabled'),
        // so the async path must swallow that and fall back to a normal insert: the row must exist.
        Initialize();
        CreateCustomer(Customer);
        Logger.SetSynchronousForTest(false);

        Logger.LogRecord('POST', Page::"SkillCodeApi Opt", 'SkillCodes', Customer);

        Logger.SetSynchronousForTest(true);
        AssertAreEqual(1, LogEntry.Count(), 'Log entry count after StartSession fallback.');
        GetLastEntry(LogEntry);
        GetPayload(LogEntry, Payload);
        AssertAreEqual(TestCustNo, GetPayloadValue(Payload, 'No.'), 'Fallback payload No.');
    end;

    [Test]
    procedure GivenLoggedRequest_WhenNotMarked_ThenStatusIsReceivedWithLogId()
    var
        Customer: Record Customer;
        LogEntry: Record "Incoming Request Log Entry";
        Logger: Codeunit "Incoming Request Logger";
    begin
        Initialize();
        CreateCustomer(Customer);

        Logger.LogRecord('POST', Page::"SkillCodeApi Opt", 'SkillCodes', Customer);

        GetLastEntry(LogEntry);
        AssertAreEqual(Format(LogEntry."Request Status"::Received), Format(LogEntry."Request Status"), 'Default status.');
        AssertAreEqual(0, LogEntry."Success HTTP Code", 'Success HTTP Code before completion.');
        AssertAreEqual('', LogEntry."Error Text", 'Error text before failure.');
        if IsNullGuid(LogEntry."Log ID") then
            Error('Log ID must be filled.');
        AssertAreEqual(Format(LogEntry."Log ID"), Format(Logger.GetLastLogId(Page::"SkillCodeApi Opt")), 'Remembered Log ID.');
    end;

    [Test]
    procedure GivenLoggedRequest_WhenMarkCompleted_ThenCompletedWithMethodCode()
    begin
        Initialize();
        AssertCompletedCode('POST', 201);
        AssertCompletedCode('PATCH/PUT', 200);
        AssertCompletedCode('PUT', 200);
        AssertCompletedCode('PATCH', 200);
        AssertCompletedCode('DELETE', 204);
    end;

    local procedure AssertCompletedCode(Method: Text[10]; ExpectedCode: Integer)
    var
        Customer: Record Customer;
        LogEntry: Record "Incoming Request Log Entry";
        Logger: Codeunit "Incoming Request Logger";
    begin
        CreateCustomer(Customer);
        Logger.LogRecord(Method, Page::"SkillCodeApi Opt", 'SkillCodes', Customer);

        Logger.MarkCompleted(Page::"SkillCodeApi Opt", Method);

        GetLastEntry(LogEntry);
        AssertAreEqual(Format(LogEntry."Request Status"::Completed), Format(LogEntry."Request Status"), 'Status after MarkCompleted ' + Method);
        AssertAreEqual(ExpectedCode, LogEntry."Success HTTP Code", 'Success HTTP Code ' + Method);
        AssertAreEqual(Format(LogEntry."Request Status"::Completed), Format(LogEntry."Request Status"), 'Still completed.');
    end;

    [Test]
    procedure GivenCompletedRow_WhenMarkCompletedAgainOrNothingLogged_ThenNoOtherRowTouched()
    var
        Customer: Record Customer;
        LogEntry: Record "Incoming Request Log Entry";
        Logger: Codeunit "Incoming Request Logger";
    begin
        Initialize();
        CreateCustomer(Customer);
        Logger.LogRecord('POST', Page::"SkillCodeApi Opt", 'SkillCodes', Customer);
        Logger.MarkCompleted(Page::"SkillCodeApi Opt", 'POST');
        // second row logged but never marked; a repeated MarkCompleted must not touch the first row's id again
        Logger.LogRecord('POST', Page::"SkillCodeApi Opt", 'SkillCodes', Customer);
        SetCapture(false);
        // capture off: nothing logged, the remembered id is forgotten, so MarkCompleted is a no-op
        Logger.LogRecord('POST', Page::"SkillCodeApi Opt", 'SkillCodes', Customer);
        Logger.MarkCompleted(Page::"SkillCodeApi Opt", 'POST');

        AssertAreEqual(2, LogEntry.Count(), 'Log entry count.');
        LogEntry.FindLast();
        AssertAreEqual(Format(LogEntry."Request Status"::Received), Format(LogEntry."Request Status"), 'Second row stays Received.');
        LogEntry.FindFirst();
        AssertAreEqual(Format(LogEntry."Request Status"::Completed), Format(LogEntry."Request Status"), 'First row Completed.');
    end;

    [Test]
    procedure GivenLoggedRequest_WhenMarkFailed_ThenErrorTextStoredAndTruncated()
    var
        Customer: Record Customer;
        LogEntry: Record "Incoming Request Log Entry";
        Logger: Codeunit "Incoming Request Logger";
        LongText: Text;
        i: Integer;
    begin
        Initialize();
        CreateCustomer(Customer);
        Logger.LogRecord('POST', Page::"SkillCodeApi Opt", 'SkillCodes', Customer);
        Logger.MarkFailed(Page::"SkillCodeApi Opt", 'Short error');
        GetLastEntry(LogEntry);
        AssertAreEqual('Short error', LogEntry."Error Text", 'Error text.');
        AssertAreEqual(Format(LogEntry."Request Status"::Received), Format(LogEntry."Request Status"), 'Failed row stays Received.');

        Logger.LogRecord('POST', Page::"SkillCodeApi Opt", 'SkillCodes', Customer);
        for i := 1 to 400 do
            LongText += '0123456789';
        Logger.MarkFailed(Page::"SkillCodeApi Opt", LongText);
        GetLastEntry(LogEntry);
        AssertAreEqual(2048, StrLen(LogEntry."Error Text"), 'Error text truncated to field length.');
    end;

    [Test]
    procedure GivenSessionCannotStart_WhenMarkCompleted_ThenFallsBackToInSessionUpdate()
    var
        Customer: Record Customer;
        LogEntry: Record "Incoming Request Log Entry";
        Logger: Codeunit "Incoming Request Logger";
    begin
        // StartSession is refused in this test run: the status update must fall back to an update in the caller's session.
        Initialize();
        CreateCustomer(Customer);
        Logger.LogRecord('DELETE', Page::"SkillCodeApi Opt", 'SkillCodes', Customer);
        Logger.SetSynchronousForTest(false);

        Logger.MarkCompleted(Page::"SkillCodeApi Opt", 'DELETE');

        Logger.SetSynchronousForTest(true);
        GetLastEntry(LogEntry);
        AssertAreEqual(204, LogEntry."Success HTTP Code", 'Fallback Success HTTP Code.');
    end;
}
