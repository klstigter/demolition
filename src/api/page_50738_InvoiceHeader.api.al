page 50738 "Invoice Header Opt"
{
    PageType = API;
    Caption = 'Invoice Header API';
    APIPublisher = 'BC365Optimizer';
    APIGroup = 'Planning';
    APIVersion = 'v1.0';
    EntityName = 'Invoice';
    EntitySetName = 'Invoices';
    SourceTable = "Job Task";
    SourceTableTemporary = true;
    ODataKeyFields = "Job No.", "Job Task No.";
    DelayedInsert = true;
    InsertAllowed = true;
    ModifyAllowed = false;
    DeleteAllowed = false;
    Permissions = tabledata "Job Ledger Entry" = r,
                  tabledata "Job Usage Link" = r,
                  tabledata "Job Planning Line" = r,
                  tabledata "Job Planning Line Invoice" = r,
                  tabledata "Sales Header" = r,
                  tabledata "Sales Invoice Header" = r;

    layout
    {
        area(Content)
        {
            group(General)
            {
                field(jobNo_; Rec."Job No.")
                {
                    Caption = 'No.';
                    trigger OnValidate()
                    begin
                        SentFields.Add('jobNo_');
                    end;
                }
                field(jobTaskNo_; Rec."Job Task No.")
                {
                    Caption = 'Task No.';
                    trigger OnValidate()
                    begin
                        SentFields.Add('jobTaskNo_');
                    end;
                }
                field(postResult; GetPostresult())
                {
                    Caption = 'Description';
                }
            }
            // Nested EntitySetName must stay camelCase, otherwise BC only processes the first line
            part(invoiceLines; "Invoice Line Opt")
            {
                EntityName = 'invoiceLine';
                EntitySetName = 'invoiceLines';
                SubPageLink = "Job No." = field("Job No."),
                              "Job Task No." = field("Job Task No.");
            }
        }
    }

    trigger OnNewRecord(BelowxRec: Boolean)
    var
        GlobalSessionVar: Codeunit "Global Session Var Opt.";
    begin
        // BC binds the first nested line once before the header insert (phantom insert) - lines skip while pending
        GlobalSessionVar.SetHeaderInsertPending(true);
        GlobalSessionVar.ResetDayPlanningTemp();
        GlobalSessionVar.ResetInvoiceRequest();
    end;

    trigger OnInsertRecord(BelowxRec: Boolean): Boolean
    var
        IncomingRequestLogger: Codeunit "Incoming Request Logger";
        JobTask: Record "Job Task";
        GlobalSessionVar: Codeunit "Global Session Var Opt.";
    begin
        IncomingRequestLogger.LogRecordWithMap('POST', Page::"Invoice Header Opt", 'Invoices', Rec, GetPayloadFieldMap(), SentFields);
        Clear(SentFields);
        GlobalSessionVar.SetHeaderInsertPending(false);

        // Validate the referenced Job Task exists before accepting any lines
        if not JobTask.Get(Rec."Job No.", Rec."Job Task No.") then
            Error('Job Task ''%1 / %2'' does not exist. Create the Job Task in Business Central first.', Rec."Job No.", Rec."Job Task No.");

        // Copy real Job Task data into the temp Rec so SubPageLink fields are correct
        Rec.TransferFields(JobTask, false);
        // Skip Job Task.OnInsert for this temp insert: it writes real Job Task Dimension rows
        BindSubscription(SkipTempJobTaskInsert);
        IncomingRequestLogger.MarkCompleted(Page::"Invoice Header Opt", 'POST');
        exit(true); // insert into temp table so the nested part can resolve its SubPageLink
    end;

    var
        SkipTempJobTaskInsert: Codeunit "Skip Temp Job Task Insert Opt."; // page-level: must stay bound until BC inserts after OnInsertRecord

    local procedure GetPostresult(): Text
    var
        DayPlanningTemp: Record "Day Planning" temporary;
        GlobalSessionVar: Codeunit "Global Session Var Opt.";
        ResultJson: JsonObject;
        LinesArray: JsonArray;
        LineJson: JsonObject;
        ResultText: Text;
        LinesCreated: Integer;
        ProcessedCount: Integer;
        AlreadyLinkedCount: Integer;
    begin
        CreatePlanningLinesForInvoice();

        GlobalSessionVar.GetDayPlanningTemp(DayPlanningTemp);
        DayPlanningTemp.Reset();
        if DayPlanningTemp.FindSet() then
            repeat
                Clear(LineJson);
                LineJson.Add('systemId', DayPlanningTemp.SystemId);
                LineJson.Add('taskDate', Format(DayPlanningTemp."Plan Date", 0, '<Year4>-<Month,2>-<Day,2>'));
                LineJson.Add('dayLineNo', DayPlanningTemp."Day Line No.");
                LineJson.Add('jobNo', DayPlanningTemp."Job No.");
                LineJson.Add('jobTaskNo', DayPlanningTemp."Job Task No.");
                LinesArray.Add(LineJson);
            until DayPlanningTemp.Next() = 0;

        ResultJson.Add('InvoiceLines', LinesArray);
        GlobalSessionVar.GetInvoiceResult(LinesCreated, ProcessedCount, AlreadyLinkedCount);
        ResultJson.Add('planningLinesCreated', LinesCreated);
        ResultJson.Add('ledgerEntriesProcessed', ProcessedCount);
        ResultJson.Add('ledgerEntriesAlreadyLinked', AlreadyLinkedCount);
        ResultJson.Add('salesInvoices', GlobalSessionVar.GetInvoiceDocuments());
        ResultJson.WriteTo(ResultText);
        exit(ResultText);
    end;

    /// <summary>
    /// Deep insert has no "after the last line" trigger, so this runs when postResult is read for the response,
    /// after the lines. A second read does nothing. The invoice logic is shared with the Job Journals API:
    /// codeunit "Invoice API Mgt. Opt.".
    /// </summary>
    local procedure CreatePlanningLinesForInvoice()
    var
        DayPlanningTemp: Record "Day Planning" temporary;
        GlobalSessionVar: Codeunit "Global Session Var Opt.";
        InvoiceAPIMgt: Codeunit "Invoice API Mgt. Opt.";
    begin
        if GlobalSessionVar.WasInvoiceRun() then
            exit;
        GlobalSessionVar.GetDayPlanningTemp(DayPlanningTemp);
        InvoiceAPIMgt.ProcessDayPlannings(DayPlanningTemp);
    end;

    var
        SentFields: List of [Text];

    procedure GetPayloadFieldMap() FieldMap: Dictionary of [Text, Text]
    begin
        FieldMap.Add('Job No.', 'jobNo_');
        FieldMap.Add('Job Task No.', 'jobTaskNo_');
    end;
}
