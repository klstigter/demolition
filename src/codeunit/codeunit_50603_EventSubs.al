codeunit 50603 "EventSubs"
{
    Permissions = tabledata "Res. Ledger Entry" = rm,
                  tabledata "Job Ledger Entry" = rm,
                  tabledata "Day Planning" = rm,
                  tabledata "Job Usage Link" = rd,
                  tabledata "Sales Invoice Header" = r,
                  tabledata "Sales Invoice Line" = r,
                  tabledata "Job Planning Line" = r;

    trigger OnRun()
    begin
    end;

    // ─────────────────────────────────────────────────────────────────────────
    // Day Planning traceability: copy "Opt. DayPlanning Date" and "Opt. DayPlanning Line No."
    // from the Job Journal Line into the Job Ledger Entry (all types) and, when
    // the line type is Resource, also into the already-inserted Res. Ledger Entry.
    //
    // Sequence inside "Job Jnl.-Post Line" (codeunit 1012):
    //   1. If Type = Resource → Res. Ledger Entry is inserted first;
    //      its Entry No. is stored in JobLedgEntry."Ledger Entry No."
    //   2. OnBeforeJobLedgEntryInsert fires ← we act here
    //   3. Job Ledger Entry is inserted
    //
    // Using Modify() on Res. Ledger Entry is safe because we are still inside
    // the same database transaction; no commit has occurred yet.
    // ─────────────────────────────────────────────────────────────────────────
    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Job Jnl.-Post Line", 'OnBeforeJobLedgEntryInsert', '', false, false)]
    local procedure CopyDayPlanningFieldsOnBeforeJobLedgEntryInsert(var JobLedgerEntry: Record "Job Ledger Entry"; JobJournalLine: Record "Job Journal Line")
    var
        ResLedgEntry: Record "Res. Ledger Entry";
    begin
        // ── Job Ledger Entry ──────────────────────────────────────────────────
        JobLedgerEntry."Opt. DayPlanning Date" := JobJournalLine."Opt. DayPlanning Date";
        JobLedgerEntry."Opt. DayPlanning Line No." := JobJournalLine."Opt. DayPlanning Line No.";
        JobLedgerEntry.Skill := JobJournalLine.Skill;
        JobLedgerEntry."Invoice Resource No." := JobJournalLine."Invoice Resource No.";
        JobLedgerEntry."Approved Project Manager" := JobJournalLine."Approved Project Manager";
        JobLedgerEntry.Depth := JobJournalLine.Depth;

        // ── Res. Ledger Entry (Resource lines only) ───────────────────────────
        // "Ledger Entry No." on the job entry = Entry No. of the already-inserted
        // Res. Ledger Entry. Modify it before the job entry is committed.
        if (JobJournalLine.Type = JobJournalLine.Type::Resource) and
           (JobLedgerEntry."Ledger Entry No." <> 0) then
            if ResLedgEntry.Get(JobLedgerEntry."Ledger Entry No.") then begin
                ResLedgEntry."Opt. DayPlanning Date" := JobJournalLine."Opt. DayPlanning Date";
                ResLedgEntry."Opt. DayPlanning Line No." := JobJournalLine."Opt. DayPlanning Line No.";
                ResLedgEntry.Skill := JobJournalLine.Skill;
                ResLedgEntry."Invoice Resource No." := JobJournalLine."Invoice Resource No.";
                ResLedgEntry."Approved Project Manager" := JobJournalLine."Approved Project Manager";
                ResLedgEntry.Modify();
            end;
    end;

    // Sales invoice / credit memo posting: the Sale entry takes the Day Planning fields of the Usage entries behind
    // the invoiced planning line (no fields on the sales tables). They are put on the posting's journal line, so the
    // OnBeforeJobLedgEntryInsert subscriber above writes them. A planning line can group several Usage entries
    // (e.g. several Day Plannings on one invoice resource line): a value they do not share stays blank.
    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Job Transfer Line", 'OnAfterFromPlanningSalesLineToJnlLine', '', false, false)]
    local procedure CopyDayPlanningFieldsToSaleJnlLine(var JobJnlLine: Record "Job Journal Line"; JobPlanningLine: Record "Job Planning Line")
    var
        JobUsageLink: Record "Job Usage Link";
        UsageEntry: Record "Job Ledger Entry";
        FirstEntry: Boolean;
    begin
        FirstEntry := true;
        JobUsageLink.SetRange("Job No.", JobPlanningLine."Job No.");
        JobUsageLink.SetRange("Job Task No.", JobPlanningLine."Job Task No.");
        JobUsageLink.SetRange("Line No.", JobPlanningLine."Line No.");
        if JobUsageLink.FindSet() then
            repeat
                if UsageEntry.Get(JobUsageLink."Entry No.") then
                    MergeUsageEntry(JobJnlLine, UsageEntry, FirstEntry);
            until JobUsageLink.Next() = 0;

        // planning line created from a ledger entry by the posting (no usage link)
        if FirstEntry then
            if UsageEntry.Get(JobPlanningLine."Job Ledger Entry No.") then
                MergeUsageEntry(JobJnlLine, UsageEntry, FirstEntry);
    end;

    local procedure MergeUsageEntry(var JobJnlLine: Record "Job Journal Line"; UsageEntry: Record "Job Ledger Entry"; var FirstEntry: Boolean)
    begin
        if UsageEntry."Entry Type" <> UsageEntry."Entry Type"::Usage then
            exit;

        if FirstEntry then begin
            FirstEntry := false;
            JobJnlLine."Opt. DayPlanning Date" := UsageEntry."Opt. DayPlanning Date";
            JobJnlLine."Opt. DayPlanning Line No." := UsageEntry."Opt. DayPlanning Line No.";
            JobJnlLine.Skill := UsageEntry.Skill;
            JobJnlLine."Invoice Resource No." := UsageEntry."Invoice Resource No.";
            JobJnlLine."Approved Project Manager" := UsageEntry."Approved Project Manager";
            exit;
        end;

        if (JobJnlLine."Opt. DayPlanning Date" <> UsageEntry."Opt. DayPlanning Date") or
           (JobJnlLine."Opt. DayPlanning Line No." <> UsageEntry."Opt. DayPlanning Line No.")
        then begin
            JobJnlLine."Opt. DayPlanning Date" := 0D;
            JobJnlLine."Opt. DayPlanning Line No." := 0;
        end;
        if JobJnlLine.Skill <> UsageEntry.Skill then
            JobJnlLine.Skill := '';
        if JobJnlLine."Invoice Resource No." <> UsageEntry."Invoice Resource No." then
            JobJnlLine."Invoice Resource No." := '';
        if JobJnlLine."Approved Project Manager" <> UsageEntry."Approved Project Manager" then
            JobJnlLine."Approved Project Manager" := '';
    end;

    // Native posting builds the Job Planning Line from the Job Ledger Entry (not from the
    // journal line), which already carries the journal's Day Planning Line No. - see above.
    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Job Transfer Line", 'OnAfterFromJobLedgEntryToPlanningLine', '', false, false)]
    local procedure CopyDayPlanningLineNoOnAfterFromJobLedgEntryToPlanningLine(var JobPlanningLine: Record "Job Planning Line"; JobLedgEntry: Record "Job Ledger Entry")
    begin
        JobPlanningLine."Day Planning Line No." := JobLedgEntry."Opt. DayPlanning Line No.";
        JobPlanningLine.Depth := JobLedgEntry.Depth;
    end;

    // Day Planning lines must carry Skill and Invoice Resource No. before posting.
    // Validated in the standard check codeunit (1011) rather than during insert, so the
    // error is raised before any ledger entry is written. The same journal line values are
    // copied to both the Job Ledger Entry and the Res. Ledger Entry, so one check covers both.
    // A posted Day Planning blocks further posting, except for Item lines.
    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Job Jnl.-Check Line", 'OnAfterRunCheck', '', false, false)]
    local procedure CheckDayPlanningFieldsOnAfterRunCheck(var JobJnlLine: Record "Job Journal Line")
    var
        DayPlanning: Record "Day Planning";
    begin
        // Sale entries (invoice posting) carry the Day Planning fields for information only
        if (JobJnlLine."Entry Type" <> JobJnlLine."Entry Type"::Usage) or (JobJnlLine."Opt. DayPlanning Line No." = 0) then
            exit;

        JobJnlLine.TestField(Skill);
        JobJnlLine.TestField("Invoice Resource No.");

        if JobJnlLine.Type = JobJnlLine.Type::Item then
            exit;
        if DayPlanning.Get(JobJnlLine."Job No.", JobJnlLine."Job Task No.", JobJnlLine."Opt. DayPlanning Line No.") then
            DayPlanning.TestField(Posted, false);
    end;

    // ─────────────────────────────────────────────────────────────────────────
    // After the Job Ledger Entry of a Resource line is inserted (Entry No. is now known),
    // mark the originating Day Planning as Posted and record the ledger entry nos.
    // Other line types never change the Day Planning.
    // ─────────────────────────────────────────────────────────────────────────
    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Job Jnl.-Post Line", 'OnAfterJobLedgEntryInsert', '', false, false)]
    local procedure UpdateDayPlanningAfterJobLedgEntryInsert(var JobLedgerEntry: Record "Job Ledger Entry"; JobJournalLine: Record "Job Journal Line")
    var
        DayPlanning: Record "Day Planning";
    begin
        if (JobJournalLine."Entry Type" <> JobJournalLine."Entry Type"::Usage) or (JobJournalLine.Type <> JobJournalLine.Type::Resource) then
            exit;
        if (JobJournalLine."Opt. DayPlanning Date" = 0D) or (JobJournalLine."Opt. DayPlanning Line No." = 0) then
            exit;
        if not DayPlanning.Get(
            JobJournalLine."Job No.",
            JobJournalLine."Job Task No.",
            JobJournalLine."Opt. DayPlanning Line No.")
        then
            exit;

        DayPlanning.Posted := true;
        DayPlanning."Job Entry No." := JobLedgerEntry."Entry No.";
        DayPlanning."Resource Entry No." := JobLedgerEntry."Ledger Entry No.";
        DayPlanning.Modify();
    end;

    // Day-Planning-to-Invoice (Release 1): when a generated invoice planning line is
    // deleted (BC's own delete logic already allowed it - we react after the fact and
    // never fight standard BC delete logic here), drop the matching Job Usage Link
    // rows so the underlying usage entries become invoiceable again on the next
    // "Prepare Invoice Lines" run.
    [EventSubscriber(ObjectType::Table, Database::"Job Planning Line", 'OnAfterDeleteEvent', '', false, false)]
    local procedure JobPlanningLine_OnAfterDeleteEvent(var Rec: Record "Job Planning Line"; RunTrigger: Boolean)
    var
        JobUsageLink: Record "Job Usage Link";
    begin
        if Rec.IsTemporary() then
            exit;

        // Also drop any standard "Job Usage Link" rows pointing at this line (created by
        // codeunit 50607's dual-write, or by the JobUsageLink_OnAfterInsertEvent sync
        // subscriber below) - once the line is gone, these would otherwise be orphaned,
        // pointing at a Line No. that no longer exists.
        JobUsageLink.SetRange("Job No.", Rec."Job No.");
        JobUsageLink.SetRange("Job Task No.", Rec."Job Task No.");
        JobUsageLink.SetRange("Line No.", Rec."Line No.");
        JobUsageLink.DeleteAll(false);
    end;

    // Day-Planning-to-Invoice (Release 1): when a Job Planning Line is transferred to a
    // Sales Invoice and that invoice is posted, standard BC creates a new Job Ledger Entry
    // (Entry Type = Sale) for it. codeunit "Sales-Post"'s OnAfterPostSalesDoc fires once
    // everything from this posting run exists - the Posted Sales Invoice AND that Sale
    // entry - so this is the reliable point to correlate them (unlike table 1022 "Job
    // Planning Line Invoice", whose own "Job Ledger Entry No." field was found to go stale:
    // its owning row can be deleted and re-inserted by a different part of native posting
    // logic after the value is written).
    //
    // Chain (confirmed by decompiling base app source): "Sales Invoice Line"."Job Contract
    // Entry No." (field 1002, copied from Sales Line during posting) matches "Job Planning
    // Line"."Job Contract Entry No." (field 1030) - this is the SAME cross-reference native
    // code itself uses (see SalesLine.Table.al's own OnValidate logic:
    // JobPlanningLine.SetCurrentKey("Job Contract Entry No.");
    // JobPlanningLine.SetRange("Job Contract Entry No.", ...)). Once the originating Job
    // Planning Line is known, the resulting Job Ledger Entry is found by Entry Type = Sale,
    // Document No. = the posted invoice's own No., Posting Date = its Posting Date.


    // Vendor No. able to fill in if resource is pool
    [EventSubscriber(ObjectType::Table, Database::"Resource", 'OnAfterValidateEvent', 'Vendor No.', false, false)]
    local procedure Table_Resource_OnAfterValidateEvent(var Rec: Record Resource; xRec: Record Resource; CurrFieldNo: Integer)
    var
        Res: Record Resource;
        IsExternal: Boolean;
    begin
        IsExternal := (Rec."Vendor No." <> '') and (Rec."Pool Resource No." = '');
        Rec."Is External" := IsExternal;
        Rec.Modify();
        // update "External Resource" = true for all member if this resource is a pool
        if Rec."No." = Rec."Pool Resource No." then begin
            Res.SetRange("Pool Resource No.", Rec."No.");
            Res.SetFilter("No.", '<>%1', Rec."No.");
            if Res.FindSet() then
                Res.ModifyAll("Is Pool Member", true);
        end;
    end;

    // Default Project Manager on every new Job; a supplied value wins. Never blocks Job creation.
    [EventSubscriber(ObjectType::Table, Database::Job, 'OnBeforeInsertEvent', '', false, false)]
    local procedure SetDefaultProjectManagerOnBeforeInsertJob(var Rec: Record Job)
    var
        OptimizerSetup: Record "Daily Optimizer Setup";
    begin
        if Rec.IsTemporary() or (Rec."Project Manager" <> '') then
            exit;
        // Users without the app's permission set must still be able to create projects.
        if not OptimizerSetup.ReadPermission() then
            exit;
        if OptimizerSetup.Get() then
            Rec."Project Manager" := OptimizerSetup."Default Project Manager";
    end;

}
