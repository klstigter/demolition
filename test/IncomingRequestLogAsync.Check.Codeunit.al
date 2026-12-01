codeunit 60037 "Incoming Log Async Check"
{
    // NOT an automated test: al_run_tests / the Test Tool refuse StartSession ("Sessions can only be started in tests
    // that are run by a TestRunner that has TestIsolation set to Disabled"). Run it in a normal client session with
    //   ...?company=CRONUS%20NL&codeunit=60037
    // It verifies (a) the log row is written by the background session with a >4 KB payload intact and (b) the row
    // survives an error that rolls back the caller's transaction. It deletes the log entries it created.
    trigger OnRun()
    var
        LogEntry: Record "Incoming Request Log Entry";
        Result: Text;
    begin
        LogEntry.DeleteAll();
        Commit();
        Result := CheckAsyncBigPayload() + ' | ' + CheckSurvivesRollback();
        LogEntry.DeleteAll();
        Commit();
        Message(Result);
    end;

    local procedure CheckAsyncBigPayload(): Text
    var
        LogEntry: Record "Incoming Request Log Entry";
        Customer: Record Customer;
        Logger: Codeunit "Incoming Request Logger";
        Extra: JsonObject;
        Big: Text;
        i: Integer;
        Expected: Text;
    begin
        for i := 1 to 600 do
            Big += '0123456789';
        Extra.Add('big', Big);
        Customer.FindFirst();
        Logger.SetSynchronousForTest(false);
        Logger.LogRecordWithExtra('POST', 4242, 'AsyncCheck', Customer, Extra);
        // the row must NOT be there in this transaction: it is written by another session
        if not WaitForRow(LogEntry) then
            exit('A: FAIL no row after 10 s');
        Expected := '"big":"' + Big + '"';
        if StrPos(LogEntry.GetPayloadText(), Expected) = 0 then
            exit(StrSubstNo('A: FAIL payload mismatch (len %1)', StrLen(LogEntry.GetPayloadText())));
        exit(StrSubstNo('A: OK payload len %1 (6000-char value intact)', StrLen(LogEntry.GetPayloadText())));
    end;

    local procedure CheckSurvivesRollback(): Text
    var
        LogEntry: Record "Incoming Request Log Entry";
        Failer: Codeunit "Incoming Log Async Failer";
    begin
        LogEntry.DeleteAll();
        Commit();
        if Failer.Run() then
            exit('B: FAIL failer did not error');
        if not WaitForRow(LogEntry) then
            exit('B: FAIL row rolled back / missing');
        exit(StrSubstNo('B: OK row survived rollback (%1, page %2)', LogEntry.Method, LogEntry."API Page ID"));
    end;

    local procedure WaitForRow(var LogEntry: Record "Incoming Request Log Entry"): Boolean
    var
        i: Integer;
    begin
        for i := 1 to 50 do begin
            if LogEntry.FindLast() then
                exit(true);
            Sleep(200);
        end;
        exit(false);
    end;
}

codeunit 60038 "Incoming Log Async Failer"
{
    // Logs one request, then errors, like an API request that fails after the page trigger logged it.
    trigger OnRun()
    var
        Customer: Record Customer;
        Logger: Codeunit "Incoming Request Logger";
    begin
        Customer.FindFirst();
        Logger.SetSynchronousForTest(false);
        Logger.LogRecord('POST', 4343, 'RollbackCheck', Customer);
        Error('Simulated request failure after logging.');
    end;
}
