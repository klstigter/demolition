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
    /// Same as "Create Planning Lines for Invoice" > Optimizer on the Project Ledger Entries, for all Job Ledger
    /// Entries the lines collected. Deep insert has no "after the last line" trigger, so this runs when postResult
    /// is read for the response, after the lines. Entries are taken from the list, so a second read does nothing.
    /// </summary>
    local procedure CreatePlanningLinesForInvoice()
    var
        JobLedgerEntry: Record "Job Ledger Entry";
        JobPlanningLine: Record "Job Planning Line";
        GlobalSessionVar: Codeunit "Global Session Var Opt.";
        JobPlanningLinesPrepMgt: Codeunit "Job Planning Lines Prep. Mgt.";
        EntryNos: List of [Integer];
        EntryNo: Integer;
        LinesCreated: Integer;
        ProcessedCount: Integer;
        AlreadyLinkedCount: Integer;
    begin
        EntryNos := GlobalSessionVar.TakeInvoiceEntryNos();
        if EntryNos.Count() = 0 then
            exit;
        foreach EntryNo in EntryNos do begin
            JobLedgerEntry.Get(EntryNo);
            JobLedgerEntry.Mark(true);
        end;
        JobLedgerEntry.MarkedOnly(true);
        LinesCreated := JobPlanningLinesPrepMgt.PrepareJobPlanningLinesFromJobLedgerEntry(JobLedgerEntry, JobPlanningLine, AlreadyLinkedCount, ProcessedCount);
        GlobalSessionVar.AddInvoiceResult(LinesCreated, ProcessedCount, AlreadyLinkedCount);
        CreateSalesInvoice(EntryNos);
        PostAndSendSalesInvoices(FindUnpostedSalesInvoices(EntryNos));
    end;

    /// <summary>
    /// "Create Sales Invoice" for the Project Planning Lines linked to the given Job Ledger Entries that still have
    /// a quantity to invoice (one or more lines, e.g. one per Invoice Resource No.): one new unposted Sales Invoice,
    /// Posting / Document Date = WorkDate. The standard action asks for these on a request page, so its underlying
    /// procedure is called directly. Codeunit 50738 adds the related Item planning lines.
    /// </summary>
    local procedure CreateSalesInvoice(EntryNos: List of [Integer])
    var
        JobUsageLink: Record "Job Usage Link";
        JobPlanningLine: Record "Job Planning Line";
        JobCreateInvoice: Codeunit "Job Create-Invoice";
        EntryNo: Integer;
    begin
        foreach EntryNo in EntryNos do begin
            JobUsageLink.SetRange("Entry No.", EntryNo);
            if JobUsageLink.FindSet() then
                repeat
                    if JobPlanningLine.Get(JobUsageLink."Job No.", JobUsageLink."Job Task No.", JobUsageLink."Line No.") then
                        if JobPlanningLine."Contract Line" and (JobPlanningLine."Qty. to Transfer to Invoice" <> 0) then
                            JobPlanningLine.Mark(true);
                until JobUsageLink.Next() = 0;
        end;
        JobPlanningLine.MarkedOnly(true);
        if JobPlanningLine.FindFirst() then
            JobCreateInvoice.CreateSalesInvoiceLines(JobPlanningLine."Job No.", JobPlanningLine, '', true, WorkDate(), WorkDate(), false);
    end;

    // Same records as "Sales Invoices/Credit Memos" on the Project Planning Lines ("Job Planning Line Invoice"; the
    // action itself only opens a page), for the planning lines linked to the entries.
    // Returns the unposted Sales Invoices: the one just created and any created before (earlier request or by a user).
    // Invoices posted earlier are added to the response only.
    local procedure FindUnpostedSalesInvoices(EntryNos: List of [Integer]) InvoiceNos: List of [Code[20]]
    var
        JobUsageLink: Record "Job Usage Link";
        JobPlanningLineInvoice: Record "Job Planning Line Invoice";
        SalesHeader: Record "Sales Header";
        GlobalSessionVar: Codeunit "Global Session Var Opt.";
        PostedBeforeNos: List of [Code[20]];
        InvoiceJson: JsonObject;
        EntryNo: Integer;
        AlreadyPostedLbl: Label 'Already posted earlier: not posted or sent again.';
    begin
        foreach EntryNo in EntryNos do begin
            JobUsageLink.SetRange("Entry No.", EntryNo);
            if JobUsageLink.FindSet() then
                repeat
                    JobPlanningLineInvoice.SetRange("Job No.", JobUsageLink."Job No.");
                    JobPlanningLineInvoice.SetRange("Job Task No.", JobUsageLink."Job Task No.");
                    JobPlanningLineInvoice.SetRange("Job Planning Line No.", JobUsageLink."Line No.");
                    if JobPlanningLineInvoice.FindSet() then
                        repeat
                            case JobPlanningLineInvoice."Document Type" of
                                JobPlanningLineInvoice."Document Type"::Invoice:
                                    if not InvoiceNos.Contains(JobPlanningLineInvoice."Document No.") then
                                        if SalesHeader.Get(SalesHeader."Document Type"::Invoice, JobPlanningLineInvoice."Document No.") then
                                            InvoiceNos.Add(JobPlanningLineInvoice."Document No.");
                                JobPlanningLineInvoice."Document Type"::"Posted Invoice":
                                    if not PostedBeforeNos.Contains(JobPlanningLineInvoice."Document No.") then begin
                                        PostedBeforeNos.Add(JobPlanningLineInvoice."Document No.");
                                        Clear(InvoiceJson);
                                        InvoiceJson.Add('salesInvoiceNo', '');
                                        InvoiceJson.Add('postedSalesInvoiceNo', JobPlanningLineInvoice."Document No.");
                                        InvoiceJson.Add('sendStatus', AlreadyPostedLbl);
                                        GlobalSessionVar.AddInvoiceDocument(InvoiceJson);
                                    end;
                            end;
                        until JobPlanningLineInvoice.Next() = 0;
                until JobUsageLink.Next() = 0;
        end;
    end;

    /// <summary>
    /// "Post and Send" for the invoices. A posting error is returned as the error of the request and nothing of the
    /// request is kept (planning lines, new invoice, postings), which gives the check of "Preview Posting": the
    /// standard preview only shows its result on a page. Sending starts after all are posted and committed, because
    /// an e-mail cannot be rolled back; a sending error is reported in sendStatus, the invoice stays posted.
    /// </summary>
    local procedure PostAndSendSalesInvoices(InvoiceNos: List of [Code[20]])
    var
        SalesHeader: Record "Sales Header";
        SalesInvoiceHeader: Record "Sales Invoice Header";
        GlobalSessionVar: Codeunit "Global Session Var Opt.";
        InvoiceAPISend: Codeunit "Invoice API Send Opt.";
        PostedInvoiceNos: List of [Code[20]];
        InvoiceJson: JsonObject;
        SendStatus: Text;
        Index: Integer;
        SendingProblem: Text;
        EmailAddress: Text;
        SentLbl: Label 'Sending requested according to the Document Sending Profile.';
        EmailRequestedLbl: Label 'Sending requested to %1. The e-mail can run as a background job: see Job Queue Log Entries and Sent Emails.', Comment = '%1 = e-mail address';
        NotSentLbl: Label 'Not sent: %1', Comment = '%1 = what is missing';
        SendFailedLbl: Label 'Posted, but sending failed: %1', Comment = '%1 = error text';
    begin
        if InvoiceNos.Count() = 0 then
            exit;

        for Index := 1 to InvoiceNos.Count() do begin
            SalesHeader.Get(SalesHeader."Document Type"::Invoice, InvoiceNos.Get(Index));
            PostSalesInvoice(SalesHeader);
            if SalesHeader."Last Posting No." <> '' then
                PostedInvoiceNos.Add(SalesHeader."Last Posting No.")
            else
                PostedInvoiceNos.Add(SalesHeader."No.");
        end;
        Commit();

        for Index := 1 to InvoiceNos.Count() do begin
            SalesInvoiceHeader.Get(PostedInvoiceNos.Get(Index));
            SendingProblem := InvoiceAPISend.GetSendingProblem(SalesInvoiceHeader, EmailAddress);
            if SendingProblem <> '' then
                SendStatus := StrSubstNo(NotSentLbl, SendingProblem)
            else
                if not Codeunit.Run(Codeunit::"Invoice API Send Opt.", SalesInvoiceHeader) then
                    SendStatus := StrSubstNo(SendFailedLbl, GetLastErrorText())
                else
                    if EmailAddress <> '' then
                        SendStatus := StrSubstNo(EmailRequestedLbl, EmailAddress)
                    else
                        SendStatus := SentLbl;
            Commit(); // Codeunit.Run for the next invoice needs a clean transaction

            Clear(InvoiceJson);
            InvoiceJson.Add('salesInvoiceNo', InvoiceNos.Get(Index));
            InvoiceJson.Add('postedSalesInvoiceNo', SalesInvoiceHeader."No.");
            InvoiceJson.Add('sendStatus', SendStatus);
            GlobalSessionVar.AddInvoiceDocument(InvoiceJson);
        end;
    end;

    // Commits inside posting are suppressed, so an error rolls back the whole request
    [CommitBehavior(CommitBehavior::Ignore)]
    local procedure PostSalesInvoice(var SalesHeader: Record "Sales Header")
    var
        SalesPost: Codeunit "Sales-Post";
    begin
        SalesPost.SetSuppressCommit(true);
        SalesPost.Run(SalesHeader);
    end;

    var
        SentFields: List of [Text];

    procedure GetPayloadFieldMap() FieldMap: Dictionary of [Text, Text]
    begin
        FieldMap.Add('Job No.', 'jobNo_');
        FieldMap.Add('Job Task No.', 'jobTaskNo_');
    end;
}
