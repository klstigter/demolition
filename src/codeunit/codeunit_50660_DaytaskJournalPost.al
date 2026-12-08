codeunit 50660 "DayPlanning Journal Post"
{
    // Transfers DayPlanning Journal Lines into Job Journal Lines and posts them
    // using the standard BC Job Journal posting engine.
    // The EventSubs codeunit (50603) automatically marks Day Plannings as Posted
    // after Job Ledger Entries are created with matching Opt.DayPlanningDate / Opt.DayPlanningLineNo.

    EventSubscriberInstance = Manual;
    Permissions =
        tabledata "DayPlanning Journal Line" = RD,
        tabledata "Day Planning" = R,
        tabledata "Job Planning Line" = R,
        tabledata "Job Ledger Entry" = R,
        tabledata "Job Journal Line" = RID;

    procedure Post(TemplateName: Code[10]; BatchName: Code[10])
    var
        DayPlanningJnlLine: Record "DayPlanning Journal Line";
        JobJnlLine: Record "Job Journal Line";
    begin
        CheckLinesExist(TemplateName, BatchName);

        DayPlanningJnlLine.SetRange("Template Name", TemplateName);
        DayPlanningJnlLine.SetRange("Batch Name", BatchName);
        DayPlanningJnlLine.FindSet();

        // Clear lines already in the batch to avoid posting them a second time.
        JobJnlLine.SetRange("Journal Template Name", TemplateName);
        JobJnlLine.SetRange("Journal Batch Name", BatchName);
        JobJnlLine.DeleteAll(true);

        CreateJobJournalLines(DayPlanningJnlLine, JobJnlLine);

        // Post the Job Journal Batch using the standard posting codeunit
        JobJnlLine.SetRange("Journal Template Name", TemplateName);
        JobJnlLine.SetRange("Journal Batch Name", BatchName);
        JobJnlLine.FindFirst();
        CODEUNIT.Run(CODEUNIT::"Job Jnl.-Post Batch", JobJnlLine);

        // Clean up DayPlanning Journal Lines on success
        DayPlanningJnlLine.SetRange("Template Name", TemplateName);
        DayPlanningJnlLine.SetRange("Batch Name", BatchName);
        DayPlanningJnlLine.DeleteAll(true);
    end;

    procedure PreviewPost(TemplateName: Code[10]; BatchName: Code[10])
    var
        JobJnlLine: Record "Job Journal Line";
        GenJnlPostPreview: Codeunit "Gen. Jnl.-Post Preview";
        JobJnlPost: Codeunit "Job Jnl.-Post";
    begin
        CheckLinesExist(TemplateName, BatchName);

        // Nothing is written here: the Job Journal Lines are built inside the preview run
        // (see subscriber below), so the preview rollback undoes them.
        JobJnlLine."Journal Template Name" := TemplateName;
        JobJnlLine."Journal Batch Name" := BatchName;
        JobJnlLine.SetRange("Journal Template Name", TemplateName);
        JobJnlLine.SetRange("Journal Batch Name", BatchName);
        BindSubscription(JobJnlPost);
        BindSubscription(this);
        GenJnlPostPreview.Preview(JobJnlPost, JobJnlLine);
    end;

    // Only bound by PreviewPost.
    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Job Jnl.-Post", 'OnBeforeCode', '', false, false)]
    local procedure CreateJobJournalLinesOnBeforePreview(var JobJnlLine: Record "Job Journal Line")
    var
        DayPlanningJnlLine: Record "DayPlanning Journal Line";
        NewJobJnlLine: Record "Job Journal Line";
    begin
        NewJobJnlLine.SetRange("Journal Template Name", JobJnlLine."Journal Template Name");
        NewJobJnlLine.SetRange("Journal Batch Name", JobJnlLine."Journal Batch Name");
        NewJobJnlLine.DeleteAll(true);

        DayPlanningJnlLine.SetRange("Template Name", JobJnlLine."Journal Template Name");
        DayPlanningJnlLine.SetRange("Batch Name", JobJnlLine."Journal Batch Name");
        DayPlanningJnlLine.FindSet();
        CreateJobJournalLines(DayPlanningJnlLine, NewJobJnlLine);

        JobJnlLine.FindFirst();
    end;

    local procedure CreateJobJournalLines(var DayPlanningJnlLine: Record "DayPlanning Journal Line"; var JobJnlLine: Record "Job Journal Line")
    var
        NextLineNo: Integer;
        Skill: Record "Skill Code";
    begin
        NextLineNo := GetNextLineNo(DayPlanningJnlLine."Template Name", DayPlanningJnlLine."Batch Name");
        repeat
            // Precondition for resource and items alike: the Day Planning is not posted yet.
            CheckDayPlanningNotPosted(DayPlanningJnlLine);

            // Only the resource line marks the Day Planning as Posted (EventSubs), item lines never do.
            CreateItemJournalLines(DayPlanningJnlLine, NextLineNo);

            JobJnlLine.Init();
            JobJnlLine."Journal Template Name" := DayPlanningJnlLine."Template Name";
            JobJnlLine."Journal Batch Name" := DayPlanningJnlLine."Batch Name";
            JobJnlLine."Line No." := NextLineNo;
            JobJnlLine."Line Type" := JobJnlLine."Line Type"::Billable;
            JobJnlLine.Validate("Posting Date", DayPlanningJnlLine."DayPlanning Date");
            JobJnlLine."Document Date" := DayPlanningJnlLine."DayPlanning Date";
            JobJnlLine."Document No." := DayPlanningJnlLine."Document No.";
            JobJnlLine.Validate("Job No.", DayPlanningJnlLine."Job No.");
            JobJnlLine.Validate("Job Task No.", DayPlanningJnlLine."Job Task No.");
            JobJnlLine.Validate(Type, JobJnlLine.Type::Resource);
            JobJnlLine.Validate("No.", DayPlanningJnlLine."Resource No.");
            JobJnlLine.Validate(Quantity, DayPlanningJnlLine."Hours");
            JobJnlLine."Shortcut Dimension 1 Code" := DayPlanningJnlLine."Global Dimension 1 Code";
            JobJnlLine."Shortcut Dimension 2 Code" := DayPlanningJnlLine."Global Dimension 2 Code";
            JobJnlLine."Dimension Set ID" := DayPlanningJnlLine."Dimension Set ID";
            // DayPlanning traceability — picked up by EventSubs (codeunit 50603) on posting
            JobJnlLine."Opt. DayPlanning Date" := DayPlanningJnlLine."DayPlanning Date";
            JobJnlLine."Opt. DayPlanning Line No." := DayPlanningJnlLine."DayPlanning Line No.";
            JobJnlLine.Skill := DayPlanningJnlLine.Skill;
            JobJnlLine."Invoice Resource No." := DayPlanningJnlLine."Invoice Resource No.";
            Skill.Get(JobJnlLine.Skill);
            Skill.TestField("Invoice Resource No.");
            JobJnlLine."Invoice Resource No." := Skill."Invoice Resource No.";
            JobJnlLine."Approved Project Manager" := DayPlanningJnlLine."Approved Project Manager";
            JobJnlLine.Insert(true);
            NextLineNo += 10000;
        until DayPlanningJnlLine.Next() = 0;
    end;

    local procedure CheckDayPlanningNotPosted(DayPlanningJnlLine: Record "DayPlanning Journal Line")
    var
        DayPlanning: Record "Day Planning";
    begin
        if DayPlanning.Get(DayPlanningJnlLine."Job No.", DayPlanningJnlLine."Job Task No.", DayPlanningJnlLine."DayPlanning Line No.") then
            DayPlanning.TestField(Posted, false);
    end;

    local procedure CreateItemJournalLines(DayPlanningJnlLine: Record "DayPlanning Journal Line"; var NextLineNo: Integer)
    var
        SourceLine: Record "Job Journal Line";
        Skill: Record "Skill Code";
    begin
        if DayPlanningJnlLine."DayPlanning Line No." = 0 then
            exit;
        if not HasPlannedItemLines(DayPlanningJnlLine."Job No.", DayPlanningJnlLine."Job Task No.", DayPlanningJnlLine."DayPlanning Line No.") then
            exit;

        Skill.Get(DayPlanningJnlLine.Skill);
        Skill.TestField("Invoice Resource No.");

        // Only carries the values the item lines take over; never inserted.
        SourceLine."Journal Template Name" := DayPlanningJnlLine."Template Name";
        SourceLine."Journal Batch Name" := DayPlanningJnlLine."Batch Name";
        SourceLine."Posting Date" := DayPlanningJnlLine."DayPlanning Date";
        SourceLine."Document Date" := DayPlanningJnlLine."DayPlanning Date";
        SourceLine."Document No." := DayPlanningJnlLine."Document No.";
        SourceLine."Job No." := DayPlanningJnlLine."Job No.";
        SourceLine."Job Task No." := DayPlanningJnlLine."Job Task No.";
        SourceLine."Shortcut Dimension 1 Code" := DayPlanningJnlLine."Global Dimension 1 Code";
        SourceLine."Shortcut Dimension 2 Code" := DayPlanningJnlLine."Global Dimension 2 Code";
        SourceLine."Dimension Set ID" := DayPlanningJnlLine."Dimension Set ID";
        SourceLine."Opt. DayPlanning Date" := DayPlanningJnlLine."DayPlanning Date";
        SourceLine."Opt. DayPlanning Line No." := DayPlanningJnlLine."DayPlanning Line No.";
        SourceLine.Skill := DayPlanningJnlLine.Skill;
        SourceLine."Invoice Resource No." := Skill."Invoice Resource No.";
        SourceLine."Approved Project Manager" := DayPlanningJnlLine."Approved Project Manager";
        InsertPlannedItemLines(SourceLine, NextLineNo);
    end;

    // For journal lines that did not come from the DayPlanning Journal (API posting): every Resource line of a
    // Day Planning brings the planned items along. Nothing is added when the batch already holds item lines for that
    // Day Planning (the caller chose the items) or items were already posted for it (never post them twice).
    procedure AddPlannedItemLinesToBatch(TemplateName: Code[10]; BatchName: Code[10])
    var
        ResourceLine: Record "Job Journal Line";
        TempResourceLine: Record "Job Journal Line" temporary;
        NextLineNo: Integer;
    begin
        ResourceLine.SetRange("Journal Template Name", TemplateName);
        ResourceLine.SetRange("Journal Batch Name", BatchName);
        ResourceLine.SetRange(Type, ResourceLine.Type::Resource);
        ResourceLine.SetFilter("Opt. DayPlanning Line No.", '<>0');
        if not ResourceLine.FindSet() then
            exit;
        // collected first: lines are inserted into the same batch below
        repeat
            TempResourceLine := ResourceLine;
            TempResourceLine.Insert();
        until ResourceLine.Next() = 0;

        NextLineNo := GetNextLineNo(TemplateName, BatchName);
        TempResourceLine.FindSet();
        repeat
            if not ItemsAlreadyHandled(TempResourceLine) then
                InsertPlannedItemLines(TempResourceLine, NextLineNo);
        until TempResourceLine.Next() = 0;
    end;

    local procedure ItemsAlreadyHandled(ResourceLine: Record "Job Journal Line"): Boolean
    var
        JobJnlLine: Record "Job Journal Line";
        JobLedgEntry: Record "Job Ledger Entry";
    begin
        JobJnlLine.SetRange("Journal Template Name", ResourceLine."Journal Template Name");
        JobJnlLine.SetRange("Journal Batch Name", ResourceLine."Journal Batch Name");
        JobJnlLine.SetRange(Type, JobJnlLine.Type::Item);
        JobJnlLine.SetRange("Job No.", ResourceLine."Job No.");
        JobJnlLine.SetRange("Job Task No.", ResourceLine."Job Task No.");
        JobJnlLine.SetRange("Opt. DayPlanning Line No.", ResourceLine."Opt. DayPlanning Line No.");
        if not JobJnlLine.IsEmpty() then
            exit(true);

        JobLedgEntry.SetRange("Job No.", ResourceLine."Job No.");
        JobLedgEntry.SetRange("Job Task No.", ResourceLine."Job Task No.");
        JobLedgEntry.SetRange("Opt. DayPlanning Line No.", ResourceLine."Opt. DayPlanning Line No.");
        JobLedgEntry.SetRange("Entry Type", JobLedgEntry."Entry Type"::Usage);
        JobLedgEntry.SetRange(Type, JobLedgEntry.Type::Item);
        exit(not JobLedgEntry.IsEmpty());
    end;

    // Lines created by posting ("Job Ledger Entry No." <> 0) are results, not plans.
    local procedure SetPlannedItemFilters(var JobPlanningLine: Record "Job Planning Line"; JobNo: Code[20]; JobTaskNo: Code[20]; DayPlanningLineNo: Integer)
    begin
        JobPlanningLine.SetRange("Job No.", JobNo);
        JobPlanningLine.SetRange("Job Task No.", JobTaskNo);
        JobPlanningLine.SetRange("Day Planning Line No.", DayPlanningLineNo);
        JobPlanningLine.SetRange(Type, JobPlanningLine.Type::Item);
        JobPlanningLine.SetRange("Job Ledger Entry No.", 0);
    end;

    local procedure HasPlannedItemLines(JobNo: Code[20]; JobTaskNo: Code[20]; DayPlanningLineNo: Integer): Boolean
    var
        JobPlanningLine: Record "Job Planning Line";
    begin
        SetPlannedItemFilters(JobPlanningLine, JobNo, JobTaskNo, DayPlanningLineNo);
        exit(not JobPlanningLine.IsEmpty());
    end;

    // Adds one Item journal line for each planned Item Job Planning Line of the Day Planning of SourceLine.
    local procedure InsertPlannedItemLines(SourceLine: Record "Job Journal Line"; var NextLineNo: Integer)
    var
        JobPlanningLine: Record "Job Planning Line";
        JobJnlLine: Record "Job Journal Line";
        ItemQty: Decimal;
    begin
        SetPlannedItemFilters(JobPlanningLine, SourceLine."Job No.", SourceLine."Job Task No.", SourceLine."Opt. DayPlanning Line No.");
        if not JobPlanningLine.FindSet() then
            exit;

        repeat
            if JobPlanningLine."Usage Link" then
                ItemQty := JobPlanningLine."Remaining Qty."
            else
                ItemQty := JobPlanningLine.Quantity;

            if ItemQty <> 0 then begin
                Clear(JobJnlLine);
                JobJnlLine."Journal Template Name" := SourceLine."Journal Template Name";
                JobJnlLine."Journal Batch Name" := SourceLine."Journal Batch Name";
                JobJnlLine."Line No." := NextLineNo;
                JobJnlLine."Line Type" := JobJnlLine."Line Type"::Billable;
                JobJnlLine.Validate("Posting Date", SourceLine."Posting Date");
                JobJnlLine."Document Date" := SourceLine."Document Date";
                JobJnlLine."Document No." := SourceLine."Document No.";
                JobJnlLine."External Document No." := SourceLine."External Document No.";
                JobJnlLine.Validate("Job No.", SourceLine."Job No.");
                JobJnlLine.Validate("Job Task No.", SourceLine."Job Task No.");
                JobJnlLine.Validate(Type, JobJnlLine.Type::Item);
                JobJnlLine.Validate("No.", JobPlanningLine."No.");
                JobJnlLine.Validate("Variant Code", JobPlanningLine."Variant Code");
                JobJnlLine.Validate("Location Code", JobPlanningLine."Location Code");
                if JobPlanningLine."Bin Code" <> '' then
                    JobJnlLine.Validate("Bin Code", JobPlanningLine."Bin Code");
                JobJnlLine.Validate("Unit of Measure Code", JobPlanningLine."Unit of Measure Code");
                JobJnlLine.Description := JobPlanningLine.Description;
                JobJnlLine."Description 2" := JobPlanningLine."Description 2";
                JobJnlLine.Validate(Quantity, ItemQty);
                JobJnlLine.Validate("Unit Price", JobPlanningLine."Unit Price");
                // without dimensions on the source line the item keeps its own default dimensions
                if (SourceLine."Dimension Set ID" <> 0) or (SourceLine."Shortcut Dimension 1 Code" <> '') or (SourceLine."Shortcut Dimension 2 Code" <> '') then begin
                    JobJnlLine."Shortcut Dimension 1 Code" := SourceLine."Shortcut Dimension 1 Code";
                    JobJnlLine."Shortcut Dimension 2 Code" := SourceLine."Shortcut Dimension 2 Code";
                    JobJnlLine."Dimension Set ID" := SourceLine."Dimension Set ID";
                end;
                JobJnlLine."Opt. DayPlanning Date" := SourceLine."Opt. DayPlanning Date";
                JobJnlLine."Opt. DayPlanning Line No." := SourceLine."Opt. DayPlanning Line No.";
                JobJnlLine.Skill := SourceLine.Skill;
                JobJnlLine."Invoice Resource No." := SourceLine."Invoice Resource No.";
                JobJnlLine."Approved Project Manager" := SourceLine."Approved Project Manager";
                JobJnlLine.Depth := JobPlanningLine.Depth;
                JobJnlLine.Insert(true);
                NextLineNo += 10000;
            end;
        until JobPlanningLine.Next() = 0;
    end;

    local procedure GetNextLineNo(TemplateName: Code[10]; BatchName: Code[10]): Integer
    var
        JobJnlLine: Record "Job Journal Line";
    begin
        JobJnlLine.SetRange("Journal Template Name", TemplateName);
        JobJnlLine.SetRange("Journal Batch Name", BatchName);
        if JobJnlLine.FindLast() then
            exit(JobJnlLine."Line No." + 10000);
        exit(10000);
    end;

    local procedure CheckLinesExist(TemplateName: Code[10]; BatchName: Code[10])
    var
        DayPlanningJnlLine: Record "DayPlanning Journal Line";
        NoLinesToPostErr: Label 'There are no DayPlanning journal lines to post for template %1, batch %2.', Comment = '%1 = template name, %2 = batch name';
    begin
        DayPlanningJnlLine.SetRange("Template Name", TemplateName);
        DayPlanningJnlLine.SetRange("Batch Name", BatchName);
        if DayPlanningJnlLine.IsEmpty() then
            Error(NoLinesToPostErr, TemplateName, BatchName);
    end;
}
