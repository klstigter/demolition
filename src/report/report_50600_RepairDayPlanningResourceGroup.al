report 50600 "RepairData"
{
    Permissions = tabledata "Default Dimension" = rmd,
                  tabledata "Day Planning" = rimd,
                  tabledata "Res. Capacity Entry" = rimd,
                  tabledata Vendor = r,
                  tabledata Company = r,
                  tabledata "Resource Skill" = rim,
                  tabledata "Skill Code" = r,
                  tabledata "Job Task" = rimd,
                  tabledata "Job Ledger Entry" = rimd,
                  tabledata Resource = rm,
                  tabledata "Resource Unit of Measure" = rim,
                  tabledata "Unit of Measure" = r,
                  tabledata Customer = rm,
                  tabledata Contact = rm,
                  tabledata "Sales Header" = rm,
                  tabledata "Sales Invoice Header" = rm,
                  tabledata Job = rimd,
                  tabledata "Res. Ledger Entry" = rimd,
                  tabledata "Job Usage Link" = rimd,
                  tabledata "Job Planning Line Invoice" = rimd;
    UsageCategory = Administration;
    ApplicationArea = All;
    Caption = 'Repair Data';
    ProcessingOnly = true;

    dataset
    {

    }

    trigger OnPreReport()
    begin
        FillBlankSkillAndSequenceNo();
    end;

    /// <summary>
    /// Current company: set Skill = Daily Optimizer Setup's Default Skill where blank, and number every line
    /// with Sequence No. = 0 (also undated and posted lines). Old lines of one Job / Job Task / Skill stay
    /// together: the k-th unnumbered line of each date forms thread k, and a thread gets one number. A
    /// non-zero number is never changed. Nothing is deleted. Modify(false): no table trigger runs.
    /// </summary>
    local procedure FillBlankSkillAndSequenceNo()
    var
        DailyOptimizerSetup: Record "Daily Optimizer Setup";
        SkillCode: Record "Skill Code";
        DayPlanning: Record "Day Planning";
        LinesOnDate: Dictionary of [Text, Integer];
        Threads: Dictionary of [Text, List of [Guid]];
        ThreadLines: List of [Guid];
        ThreadKey: Text;
        DateKey: Text;
        LineId: Guid;
        K: Integer;
        SequenceNo: Integer;
        SkillsFilled: Integer;
        Numbered: Integer;
    begin
        DailyOptimizerSetup.Get();
        DailyOptimizerSetup.TestField("Default Skill");
        SkillCode.Get(DailyOptimizerSetup."Default Skill");

        // Pass 1: collect the unnumbered lines per thread. A blank-Skill line that already has a number is
        // saved right away, so pass 2 sees that number as taken.
        DayPlanning.SetCurrentKey("Job No.", "Job Task No.", "Plan Date", "Day Line No.");
        if DayPlanning.FindSet(true) then
            repeat
                if DayPlanning."Sequence No." = 0 then begin
                    // Not saved here: saving now would let codeunit 50695 number the line on its own.
                    if DayPlanning.Skill = '' then
                        DayPlanning.Skill := SkillCode.Code;
                    ThreadKey := StrSubstNo('%1|%2|%3', DayPlanning."Job No.", DayPlanning."Job Task No.", DayPlanning.Skill);
                    DateKey := ThreadKey + '|' + Format(DayPlanning."Plan Date", 0, 9);
                    if not LinesOnDate.Get(DateKey, K) then
                        K := 0;
                    K += 1;
                    LinesOnDate.Set(DateKey, K);
                    ThreadKey += '|' + Format(K);
                    Clear(ThreadLines);
                    if Threads.Get(ThreadKey, ThreadLines) then;
                    ThreadLines.Add(DayPlanning.SystemId);
                    Threads.Set(ThreadKey, ThreadLines);
                end else
                    if DayPlanning.Skill = '' then begin
                        DayPlanning.Skill := SkillCode.Code;
                        DayPlanning.Modify(false);
                        SkillsFilled += 1;
                    end;
            until DayPlanning.Next() = 0;

        // Pass 2: one number per thread (thread 1 of a group was added before thread 2).
        foreach ThreadKey in Threads.Keys() do begin
            ThreadLines := Threads.Get(ThreadKey);
            SequenceNo := FindFreeThreadSequenceNo(ThreadLines, SkillCode.Code);
            foreach LineId in ThreadLines do begin
                DayPlanning.GetBySystemId(LineId);
                if DayPlanning.Skill = '' then begin
                    DayPlanning.Skill := SkillCode.Code;
                    SkillsFilled += 1;
                end;
                DayPlanning."Sequence No." := SequenceNo;
                DayPlanning.Modify(false);
                Numbered += 1;
            end;
        end;

        Message('%1 Day Planning line(s) with blank Skill set to %2, %3 line(s) given a Sequence No.', SkillsFilled, SkillCode.Code, Numbered);
    end;

    // Lowest Sequence No. not held by any line of the same Job / Job Task / Skill on any date of the thread.
    local procedure FindFreeThreadSequenceNo(ThreadLines: List of [Guid]; DefaultSkill: Code[20]): Integer
    var
        DayPlanning: Record "Day Planning";
        OtherDayPlanning: Record "Day Planning";
        LineId: Guid;
        Candidate: Integer;
        Taken: Boolean;
    begin
        repeat
            Candidate += 1;
            Taken := false;
            foreach LineId in ThreadLines do
                if not Taken then begin
                    DayPlanning.GetBySystemId(LineId);
                    if DayPlanning.Skill = '' then
                        DayPlanning.Skill := DefaultSkill;
                    OtherDayPlanning.SetRange("Job No.", DayPlanning."Job No.");
                    OtherDayPlanning.SetRange("Job Task No.", DayPlanning."Job Task No.");
                    OtherDayPlanning.SetRange(Skill, DayPlanning.Skill);
                    OtherDayPlanning.SetRange("Plan Date", DayPlanning."Plan Date");
                    OtherDayPlanning.SetRange("Sequence No.", Candidate);
                    Taken := not OtherDayPlanning.IsEmpty();
                end;
        until not Taken;
        exit(Candidate);
    end;

    // Previous one-off repair, kept for reference (not called).
    /// <summary>
    /// Current company: force delete every Day Planning with Requested or Assigned Resource No. = ResourceNo
    /// (also posted lines, lines with hours and lines of another Data Owner), then set Skill = Daily Optimizer
    /// Setup's Default Skill on every Day Planning with a blank Skill. No table trigger runs.
    /// </summary>
    local procedure DeleteDayPlanningOfResourceAndFillBlankSkill(ResourceNo: Code[20])
    var
        DailyOptimizerSetup: Record "Daily Optimizer Setup";
        SkillCode: Record "Skill Code";
        DayPlanning: Record "Day Planning";
        DayPlanningSequenceMgt: Codeunit "Day Planning Sequence Mgt.";
        Deleted: Integer;
        Updated: Integer;
    begin
        DailyOptimizerSetup.Get();
        DailyOptimizerSetup.TestField("Default Skill");
        SkillCode.Get(DailyOptimizerSetup."Default Skill");

        DayPlanning.SetRange("Requested Resource No.", ResourceNo);
        Deleted := DayPlanning.Count();
        DayPlanning.DeleteAll(false);

        DayPlanning.Reset();
        DayPlanning.SetRange("Assigned Resource No.", ResourceNo);
        Deleted += DayPlanning.Count();
        DayPlanning.DeleteAll(false);

        DayPlanning.Reset();
        DayPlanning.SetRange(Skill, '');
        if DayPlanning.FindSet(true) then
            repeat
                DayPlanning.Skill := SkillCode.Code;
                DayPlanningSequenceMgt.CalcSequence(DayPlanning);
                DayPlanning.Modify(false);
                Updated += 1;
            until DayPlanning.Next() = 0;

        Message('%1 Day Planning line(s) of resource %2 deleted, %3 line(s) with blank Skill set to %4.', Deleted, ResourceNo, Updated, SkillCode.Code);
    end;

    local procedure DeleteEntries()
    var
        JobPlanningLineInvoice: record "Job Planning Line Invoice";
        JobUsageLink: record "Job Usage Link";
        JobPLanningLine: record "Job Planning Line";
        JobLE: record "Job Ledger Entry";
        ResLE: record "Res. Ledger Entry";
        DayPlanning: record "Day Planning";
    begin
        JobPlanningLineInvoice.Reset();
        JobPlanningLineInvoice.DeleteAll();
        JobUsageLink.Reset();
        JobUsageLink.DeleteAll();
        JobPLanningLine.Reset();
        JobPLanningLine.DeleteAll();
        JobLE.Reset();
        JobLE.DeleteAll();
        ResLE.Reset();
        ResLE.DeleteAll();

        DayPlanning.Reset();
        DayPlanning.ModifyAll(Posted, false);
        DayPlanning.ModifyAll("Job Entry No.", 0);
        DayPlanning.ModifyAll("Resource Entry No.", 0);
    end;

    /// <summary>
    /// Current company: "Sell-to E-Mail" of every unposted Sales Invoice and every Posted Sales Invoice = NewEmail
    /// (test address). The old addresses are overwritten. Direct assignment and Modify(false): no trigger runs.
    /// </summary>
    local procedure SetSalesInvoiceSellToEmail(NewEmail: Text[80])
    var
        SalesHeader: Record "Sales Header";
        SalesInvoiceHeader: Record "Sales Invoice Header";
        InvoicesChanged: Integer;
        PostedChanged: Integer;
    begin
        SalesHeader.SetRange("Document Type", SalesHeader."Document Type"::Invoice);
        SalesHeader.SetFilter("Sell-to E-Mail", '<>%1', NewEmail);
        if SalesHeader.FindSet(true) then
            repeat
                SalesHeader."Sell-to E-Mail" := NewEmail;
                SalesHeader.Modify(false);
                InvoicesChanged += 1;
            until SalesHeader.Next() = 0;

        SalesInvoiceHeader.SetFilter("Sell-to E-Mail", '<>%1', NewEmail);
        if SalesInvoiceHeader.FindSet(true) then
            repeat
                SalesInvoiceHeader."Sell-to E-Mail" := NewEmail;
                SalesInvoiceHeader.Modify(false);
                PostedChanged += 1;
            until SalesInvoiceHeader.Next() = 0;

        Message('Sell-to E-Mail set to %1 on %2 sales invoice(s) and %3 posted sales invoice(s).', NewEmail, InvoicesChanged, PostedChanged);
    end;

    /// <summary>
    /// Current company: E-Mail of every Customer and every Contact = NewEmail (test address, so documents are not
    /// mailed to real recipients). The old addresses are overwritten. Direct assignment and Modify(false): no
    /// trigger or Customer / Contact synchronisation runs. Existing sales documents keep their own e-mail fields.
    /// </summary>
    local procedure SetCustomerAndContactEmail(NewEmail: Text[80])
    var
        Customer: Record Customer;
        Contact: Record Contact;
        CustomersChanged: Integer;
        ContactsChanged: Integer;
    begin
        Customer.SetFilter("E-Mail", '<>%1', NewEmail);
        if Customer.FindSet(true) then
            repeat
                Customer."E-Mail" := NewEmail;
                Customer.Modify(false);
                CustomersChanged += 1;
            until Customer.Next() = 0;

        Contact.SetFilter("E-Mail", '<>%1', NewEmail);
        if Contact.FindSet(true) then
            repeat
                Contact."E-Mail" := NewEmail;
                Contact."Search E-Mail" := UpperCase(NewEmail);
                Contact.Modify(false);
                ContactsChanged += 1;
            until Contact.Next() = 0;

        Message('E-Mail set to %1 on %2 customer(s) and %3 contact(s).', NewEmail, CustomersChanged, ContactsChanged);
    end;

    /// <summary>
    /// Current company: every Resource gets Base Unit of Measure = NewUoMCode, with a matching Resource Unit of
    /// Measure (Qty. per Unit of Measure = 1, Related to Base Unit of Meas.). Other Resource Units of Measure are
    /// kept. Direct assignment and Modify(false): standard validation (e.g. existing ledger entries) is skipped.
    /// </summary>
    local procedure SetResourceBaseUnitOfMeasure(NewUoMCode: Code[10])
    var
        UnitOfMeasure: Record "Unit of Measure";
        Resource: Record Resource;
        ResourceUoM: Record "Resource Unit of Measure";
        ResourcesChanged: Integer;
        UoMInserted: Integer;
        UoMCorrected: Integer;
    begin
        UnitOfMeasure.Get(NewUoMCode);
        if Resource.FindSet(true) then
            repeat
                if not ResourceUoM.Get(Resource."No.", NewUoMCode) then begin
                    ResourceUoM.Init();
                    ResourceUoM."Resource No." := Resource."No.";
                    ResourceUoM.Code := NewUoMCode;
                    ResourceUoM."Qty. per Unit of Measure" := 1;
                    ResourceUoM."Related to Base Unit of Meas." := true;
                    ResourceUoM.Insert(false);
                    UoMInserted += 1;
                end else
                    if (ResourceUoM."Qty. per Unit of Measure" <> 1) or not ResourceUoM."Related to Base Unit of Meas." then begin
                        ResourceUoM."Qty. per Unit of Measure" := 1;
                        ResourceUoM."Related to Base Unit of Meas." := true;
                        ResourceUoM.Modify(false);
                        UoMCorrected += 1;
                    end;

                if Resource."Base Unit of Measure" <> NewUoMCode then begin
                    Resource."Base Unit of Measure" := NewUoMCode;
                    Resource.Modify(false);
                    ResourcesChanged += 1;
                end;
            until Resource.Next() = 0;
        Message('Base Unit of Measure set to %1 on %2 resource(s). Resource Unit of Measure: %3 inserted, %4 corrected.', NewUoMCode, ResourcesChanged, UoMInserted, UoMCorrected);
    end;

    /// <summary>
    /// Current company: Day Planning with Posted = true but no Job Ledger Entry of Type Resource for the same
    /// Job No., Job Task No. and Day Planning Line No. -> Posted = false and the Job / Resource Entry No.
    /// links cleared. Modify(false): no trigger runs.
    /// </summary>
    local procedure ResetPostedWithoutJobLedgerEntry()
    var
        DayPlanning: Record "Day Planning";
        JobLedgerEntry: Record "Job Ledger Entry";
        Checked: Integer;
        Fixed: Integer;
    begin
        JobLedgerEntry.SetRange(Type, JobLedgerEntry.Type::Resource);
        JobLedgerEntry.SetRange("Entry Type", JobLedgerEntry."Entry Type"::Usage);
        DayPlanning.SetRange(Posted, true);
        if DayPlanning.FindSet(true) then
            repeat
                Checked += 1;
                JobLedgerEntry.SetRange("Job No.", DayPlanning."Job No.");
                JobLedgerEntry.SetRange("Job Task No.", DayPlanning."Job Task No.");
                JobLedgerEntry.SetRange("Opt. DayPlanning Line No.", DayPlanning."Day Line No.");
                if JobLedgerEntry.IsEmpty() then begin
                    DayPlanning.Posted := false;
                    DayPlanning."Job Entry No." := 0;
                    DayPlanning."Resource Entry No." := 0;
                    DayPlanning.Modify(false);
                    Fixed += 1;
                end;
            until DayPlanning.Next() = 0;
        Message('%1 posted Day Planning line(s) checked, %2 without Job Ledger Entry set to Posted = No.', Checked, Fixed);
    end;

    /// <summary>
    /// One-off repair: Day Planning (by SystemId) back to not posted, so it can be posted again from a test.
    /// Posted = false and the Job / Resource Entry No. links cleared. Modify(false): no trigger runs.
    /// </summary>
    local procedure ResetDayPlanningPosted(DayPlanningSystemId: Text)
    var
        DayPlanning: Record "Day Planning";
        SysId: Guid;
    begin
        Evaluate(SysId, DayPlanningSystemId);
        if not DayPlanning.GetBySystemId(SysId) then begin
            Message('Day Planning %1 not found in this company.', DayPlanningSystemId);
            exit;
        end;
        DayPlanning.Posted := false;
        DayPlanning."Job Entry No." := 0;
        DayPlanning."Resource Entry No." := 0;
        DayPlanning.Modify(false);
        Message('Day Planning %1 / %2 / %3 set to Posted = No.', DayPlanning."Job No.", DayPlanning."Job Task No.", DayPlanning."Day Line No.");
    end;

    /// <summary>
    /// All companies: Default Dimension of Job (167), Job Task (1001) and Resource (156) with Value Posting
    /// &lt;&gt; blank -> set to blank (0). Modify(false) so no Default Dimension triggers/checks run.
    /// </summary>
    local procedure ClearDefaultDimensionValuePosting()
    var
        Company: Record Company;
        DefaultDimension: Record "Default Dimension";
        Fixed: Integer;
        TotalFixed: Integer;
        CompanyCount: Integer;
    begin
        if Company.FindSet() then
            repeat
                CompanyCount += 1;
                Clear(DefaultDimension);
                DefaultDimension.ChangeCompany(Company.Name);
                DefaultDimension.SetFilter("Table ID", '%1|%2|%3', Database::Job, Database::"Job Task", Database::Resource);
                DefaultDimension.SetFilter("Value Posting", '<>%1', DefaultDimension."Value Posting"::" ");
                Fixed := 0;
                if DefaultDimension.FindSet(true) then
                    repeat
                        DefaultDimension."Value Posting" := DefaultDimension."Value Posting"::" ";
                        DefaultDimension.Modify(false);
                        Fixed += 1;
                    until DefaultDimension.Next() = 0;
                TotalFixed += Fixed;
            until Company.Next() = 0;
        Message('%1 Default Dimension(s) (Job, Job Task, Resource) set to Value Posting blank across %2 company(ies).', TotalFixed, CompanyCount);
    end;

    // Previous one-off repair, kept for reference (not called).
    local procedure DeleteAccountTypeDefaultDimensions()
    var
        Company: Record Company;
        DefaultDimension: Record "Default Dimension";
        DeletedCount: Integer;
        TotalDeleted: Integer;
        CompanyCount: Integer;
    begin
        if Company.FindSet() then
            repeat
                CompanyCount += 1;
                DefaultDimension.ChangeCompany(Company.Name);
                DefaultDimension.SetRange("No.", '');
                DeletedCount := DefaultDimension.Count();
                if DeletedCount > 0 then begin
                    DefaultDimension.DeleteAll(true);
                    TotalDeleted += DeletedCount;
                end;
            until Company.Next() = 0;
        Message('%1 Account Type Default Dimension(s) deleted across %2 company(ies).', TotalDeleted, CompanyCount);
    end;

    local procedure RecalculateDayPlanningHours()
    var
        DayPlanning: Record "Day Planning";
        OldRequested: Decimal;
        OldAssigned: Decimal;
        OldRealized: Decimal;
        Counter: Integer;
    begin
        // Hours depend only on start/end times and Non Working Minutes. Modify(false) so no trigger runs.
        if DayPlanning.FindSet(true) then
            repeat
                OldRequested := DayPlanning."Requested Hours";
                OldAssigned := DayPlanning."Assigned Hours";
                OldRealized := DayPlanning."Realized Hours";
                DayPlanning.CalculateWorkingHours();
                if (OldRequested <> DayPlanning."Requested Hours") or
                   (OldAssigned <> DayPlanning."Assigned Hours") or
                   (OldRealized <> DayPlanning."Realized Hours")
                then begin
                    DayPlanning.Modify(false);
                    Counter += 1;
                end;
            until DayPlanning.Next() = 0;
        Message('%1 Day Planning line(s) recalculated.', Counter);
    end;



}