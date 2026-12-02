page 50739 "Invoice Line Opt"
{
    // Dedicated PageType = API subpage for Invoice Lines.
    PageType = API;
    Caption = 'Invoice Line API';
    APIPublisher = 'BC365Optimizer';
    APIGroup = 'Planning';
    APIVersion = 'v1.0';
    EntityName = 'invoiceLine';
    EntitySetName = 'invoiceLines';
    SourceTable = "Day Planning";
    ODataKeyFields = SystemId;
    DelayedInsert = true;
    InsertAllowed = true;
    ModifyAllowed = false;
    DeleteAllowed = false;
    Permissions = tabledata "Job Ledger Entry" = r;

    layout
    {
        area(Content)
        {
            repeater(GroupName)
            {
                field(DayPlanningSystemId; DayPlanningSystemId)
                {
                    Caption = 'DayPlanning System Id';
                    trigger OnValidate()
                    begin
                        SentFields.Add('DayPlanningSystemId');
                    end;
                }
            }
        }
    }

    trigger OnOpenPage()
    var
        ErrLbl: Label 'You must specify a Job No. and Job Task No. filter to access invoice lines.';
    begin
        // Prevent unfiltered access — caller must supply a Job No. and Job Task No. filter.
        // When used as a nested subpage, BC injects the SubPageLink filter automatically.
        if (Rec.GetFilter(SystemId) = '') and
           (Rec.GetFilter("Job No.") = '') and
           (Rec.GetFilter("Job Task No.") = '')
        then
            Error(ErrLbl);
        GlobalSessionVar.ResetDayPlanningTemp();
    end;

    trigger OnAfterGetRecord()
    begin
        DayPlanningSystemId := Format(Rec.SystemId, 0, 4);
    end;

    trigger OnInsertRecord(BelowxRec: Boolean): Boolean
    var
        IncomingRequestLogger: Codeunit "Incoming Request Logger";
        DayPlanning: Record "Day Planning";
        JobLedgerEntry: Record "Job Ledger Entry";
        LogExtra: JsonObject;
        DayPlanningId: Guid;
        NoJobLedgerEntryErr: Label 'Day Planning %1 has no Job Ledger Entry of type Resource for Job No. %2, Job Task No. %3, Day Planning Line No. %4, Resource No. %5.';
        HeaderMismatchErr: Label 'Day Planning %1 belongs to Job No. %2 / Job Task No. %3, which does not match the header Job No. %4 / Job Task No. %5.';
    begin
        // DayPlanningSystemId is a page variable, not a field of Rec: add it to the log explicitly.
        if SentFields.Contains('DayPlanningSystemId') then
            LogExtra.Add('DayPlanningSystemId', DayPlanningSystemId);
        IncomingRequestLogger.LogRecordWithMapAndExtra('POST', Page::"Invoice Line Opt", 'invoiceLines', Rec, GetPayloadFieldMap(), SentFields, LogExtra);
        Clear(SentFields);
        if GlobalSessionVar.IsHeaderInsertPending() then begin
            IncomingRequestLogger.MarkCompleted(Page::"Invoice Line Opt", 'POST');
            exit(false); // phantom pre-header bind of the first line - the real deep-insert pass follows
        end;

        Evaluate(DayPlanningId, DayPlanningSystemId);
        DayPlanning.GetBySystemId(DayPlanningId);

        // Line must belong to the header's Job / Job Task (SubPageLink filters on Rec)
        if (DayPlanning."Job No." <> Rec.GetFilter("Job No.")) or (DayPlanning."Job Task No." <> Rec.GetFilter("Job Task No.")) then
            Error(HeaderMismatchErr, DayPlanningSystemId, DayPlanning."Job No.", DayPlanning."Job Task No.", Rec.GetFilter("Job No."), Rec.GetFilter("Job Task No."));

        DayPlanning.TestField(Posted, true);

        // The posting must really exist: a Resource Job Ledger Entry of the assigned resource for this Day Planning
        JobLedgerEntry.SetRange("Job No.", DayPlanning."Job No.");
        JobLedgerEntry.SetRange("Job Task No.", DayPlanning."Job Task No.");
        JobLedgerEntry.SetRange("Opt. DayPlanning Line No.", DayPlanning."Day Line No.");
        JobLedgerEntry.SetRange(Type, JobLedgerEntry.Type::Resource);
        JobLedgerEntry.SetRange("No.", DayPlanning."Assigned Resource No.");
        if not JobLedgerEntry.FindSet() then
            Error(NoJobLedgerEntryErr, DayPlanningSystemId, DayPlanning."Job No.", DayPlanning."Job Task No.", DayPlanning."Day Line No.", DayPlanning."Assigned Resource No.");
        repeat
            GlobalSessionVar.AddInvoiceEntryNo(JobLedgerEntry."Entry No."); // header creates the planning lines for all of them at once
        until JobLedgerEntry.Next() = 0;

        GlobalSessionVar.SetDayPlanningTemp(DayPlanning); // returned to the caller by the header's postResult

        // The line itself is not inserted: it only references an existing Day Planning
        IncomingRequestLogger.MarkCompleted(Page::"Invoice Line Opt", 'POST');
        exit(false);
    end;

    var
        GlobalSessionVar: Codeunit "Global Session Var Opt.";
        DayPlanningSystemId: Text[50];
        SentFields: List of [Text];

    procedure GetPayloadFieldMap() FieldMap: Dictionary of [Text, Text]
    begin
        // The only payload field is a page variable, logged through LogExtra. The map must not be empty (the logger
        // would then log every field of Rec); SystemId is never in SentFields, so it adds nothing to the payload.
        FieldMap.Add('SystemId', 'systemId');
    end;
}
