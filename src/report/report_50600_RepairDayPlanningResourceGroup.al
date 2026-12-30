report 50600 "RepairData"
{
    Permissions = tabledata "Default Dimension" = rmd,
                  tabledata "Cost Accounting Setup" = rm,
                  tabledata "Day Planning" = rimd,
                  tabledata "Res. Capacity Entry" = rimd,
                  tabledata "Resource Absence" = rimd,
                  tabledata "Work-Hour Template" = r,
                  tabledata "General Posting Setup" = rim,
                  tabledata "VAT Posting Setup" = rim,
                  tabledata "Gen. Business Posting Group" = r,
                  tabledata "Gen. Product Posting Group" = r,
                  tabledata "VAT Business Posting Group" = r,
                  tabledata "VAT Product Posting Group" = r,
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

    requestpage
    {
        layout
        {
            area(Content)
            {
                group(Options)
                {
                    Caption = 'Absence and Capacity';

                    field(fldMoveAbsence; MoveAbsence)
                    {
                        ApplicationArea = All;
                        Caption = 'Move Absence to Resource Absence';
                        ToolTip = 'Moves old absence capacity entries to the Resource Absence table, as full day absences.';
                    }
                    field(fldDeleteCapacity; DeleteCapacity)
                    {
                        ApplicationArea = All;
                        Caption = 'Delete All Capacity Entries';
                        ToolTip = 'Deletes all resource capacity entries. Old absence entries are moved first.';
                    }
                    field(fldCreateCapacity; CreateCapacity)
                    {
                        ApplicationArea = All;
                        Caption = 'Create Capacity 2026';
                        ToolTip = 'Creates capacity for 1 January 2026 through 31 December 2026 that follows the Day Planning hours per resource and date. Weekdays without Day Planning get 8 hours on one resource with the Default Skill. Invoice Resources of skills get no capacity, and existing capacity is not changed.';
                    }
                }
                group(DemoPosting)
                {
                    Caption = 'Demo Posting Setup';

                    field(fldGenPostingSetup; CompleteGenSetup)
                    {
                        ApplicationArea = All;
                        Caption = 'Complete General Posting Setup';
                        ToolTip = 'Creates every missing combination of business and product posting group and fills blank accounts from existing rows. Existing values are not changed.';
                    }
                    field(fldVATPostingSetup; CompleteVATSetup)
                    {
                        ApplicationArea = All;
                        Caption = 'Complete VAT Posting Setup';
                        ToolTip = 'Creates every missing combination of VAT business and VAT product posting group and fills blank accounts and VAT identifiers. Existing values are not changed.';
                    }
                    field(fldDeleteDefaultDim; DeleteDefaultDim)
                    {
                        ApplicationArea = All;
                        Caption = 'Delete All Default Dimensions';
                        ToolTip = 'Deletes all default dimensions of this company, including account type defaults, so posting cannot stop on a mandatory dimension.';
                    }
                }
                group(DayPlanningRepairs)
                {
                    Caption = 'Day Planning';

                    field(fldUndoAcceptTest; UndoAcceptTest)
                    {
                        ApplicationArea = All;
                        Caption = 'Undo accidental Accept test: Job 50000 / WO-NEW-0009 / ELEKTR / Seq 1';
                        ToolTip = 'Resets the assignment side (resource, pool resource, times, idle minutes, hours, Assigned) of the lines of Job 50000 / WO-NEW-0009 / ELEKTR / Sequence 1 that a test of the Request/Assignment board wrongly assigned. Day Line No. 1370000 and every requested field are not changed.';
                    }
                    field(fldFixAssignedPlanStatus; FixAssignedPlanStatus)
                    {
                        ApplicationArea = All;
                        Caption = 'Set Plan Status of assigned lines to In Progress';
                        ToolTip = 'Sets Plan Status to In Progress on every assigned Day Planning line with an Assigned Resource that still has In Request, for all projects. Nothing else is changed and no table trigger runs.';
                    }
                    field(fldFixAssignedFlag; FixAssignedFlag)
                    {
                        ApplicationArea = All;
                        Caption = 'Clear Assigned on incomplete lines';
                        ToolTip = 'Sets Assigned to No on every Day Planning line that is marked as assigned but has no Assigned Resource No., Start Time Assigned, End Time Assigned, Plan Date or Assigned Hours, for all projects. Nothing else is changed (also not Plan Status) and no table trigger runs.';
                    }
                    field(fldFixUnassignedPlanStatus; FixUnassignedPlanStatus)
                    {
                        ApplicationArea = All;
                        Caption = 'Set Plan Status of unassigned lines to In Request';
                        ToolTip = 'Sets Plan Status to In Request on every Day Planning line that is In Progress but is not fully assigned (Assigned Resource No., Start Time Assigned, End Time Assigned, Plan Date and Assigned Hours), for all projects. Posted lines are skipped. Nothing else is changed and no table trigger runs.';
                    }
                }
            }
        }
    }

    trigger OnPreReport()
    var
        Moved: Integer;
        Deleted: Integer;
        Created: Integer;
        Incomplete: Integer;
        Skipped: Integer;
        GenCreated: Integer;
        GenUpdated: Integer;
        VATCreated: Integer;
        VATUpdated: Integer;
        BlankAccounts: Integer;
        DimDeleted: Integer;
    begin
        if not (MoveAbsence or DeleteCapacity or CreateCapacity or CompleteGenSetup or CompleteVATSetup or DeleteDefaultDim or UndoAcceptTest or FixAssignedPlanStatus or FixAssignedFlag or FixUnassignedPlanStatus) then
            exit;
        // all questions before the first change, so answering No never leaves a half run
        if DeleteCapacity and GuiAllowed() then
            if not Confirm(DeleteCapacityQst, false) then
                exit;
        if DeleteDefaultDim and GuiAllowed() then
            if not Confirm(DeleteDefaultDimQst, false) then
                exit;

        if MoveAbsence or DeleteCapacity then
            Moved := MoveAbsenceEntries(Incomplete);
        if DeleteCapacity then
            Deleted := DeleteAllCapacityEntries();
        if CreateCapacity then
            Created := CreateCapacity2026(Skipped);

        if CompleteGenSetup then
            CompleteGeneralPostingSetup(GenCreated, GenUpdated, BlankAccounts);
        if CompleteVATSetup then
            CompleteVATPostingSetup(VATCreated, VATUpdated, BlankAccounts);
        if DeleteDefaultDim then
            DimDeleted := DeleteAllDefaultDimensions();

        if UndoAcceptTest then
            UndoAccidentalAcceptTest();
        if FixAssignedFlag then // before the Plan Status repair, which selects on Assigned
            ClearAssignedOnIncompleteLines();
        if FixAssignedPlanStatus then
            SetPlanStatusOfAssignedLines();
        if FixUnassignedPlanStatus then
            SetPlanStatusOfUnassignedLines();

        if MoveAbsence or DeleteCapacity or CreateCapacity or CompleteGenSetup or CompleteVATSetup or DeleteDefaultDim then
            Message(ResultMsg, Moved, Deleted, Created, Skipped, GenCreated, GenUpdated, VATCreated, VATUpdated, BlankAccounts, DimDeleted);
        if Incomplete > 0 then
            Message(IncompleteMsg, Incomplete);
    end;

    var
        MoveAbsence: Boolean;
        DeleteCapacity: Boolean;
        CreateCapacity: Boolean;
        CompleteGenSetup: Boolean;
        CompleteVATSetup: Boolean;
        DeleteDefaultDim: Boolean;
        UndoAcceptTest: Boolean;
        FixAssignedPlanStatus: Boolean;
        FixAssignedFlag: Boolean;
        FixUnassignedPlanStatus: Boolean;
        DeleteDefaultDimQst: Label 'Do you want to delete ALL default dimensions of this company?';
        IncompleteMsg: Label '%1 moved absence(s) have no resource, reason or date. Complete or delete them in the Resource Absence List.', Comment = '%1 = number of absences';
        DeleteCapacityQst: Label 'Do you want to delete ALL resource capacity entries of this company?';
        ResultMsg: Label 'Old absence entries moved: %1\Capacity entries deleted: %2\Capacity entries created: %3\Day Planning lines skipped (no resource found): %4\General Posting Setup rows created: %5, updated: %6\VAT Posting Setup rows created: %7, updated: %8\Account fields left blank (no row has a value): %9\Default dimensions deleted: %10', Comment = '%1 - %10 = number of records or fields';

    // The only user of the obsolete fields Type / Absence Reason Code on "Res. Capacity Entry".
    // Every old absence entry becomes (at most) one full day Resource Absence, then the old entry is deleted.
    local procedure MoveAbsenceEntries(var Incomplete: Integer) Moved: Integer
    var
        ResCapacityEntry: Record "Res. Capacity Entry";
        ResourceAbsence: Record "Resource Absence";
    begin
#pragma warning disable AL0432
        ResCapacityEntry.SetRange(Type, ResCapacityEntry.Type::Absence);
        if ResCapacityEntry.FindSet(true) then
            repeat
                ResourceAbsence.Reset();
                ResourceAbsence.SetRange("Resource No.", ResCapacityEntry."Resource No.");
                ResourceAbsence.SetRange(Date, ResCapacityEntry.Date);
                ResourceAbsence.SetRange("Absence Reason Code", ResCapacityEntry."Absence Reason Code");
                ResourceAbsence.SetRange("Full One Day", true);
                if ResourceAbsence.IsEmpty() then begin
                    ResourceAbsence.Init();
                    ResourceAbsence."Entry No." := 0;
                    ResourceAbsence.Validate(Date, ResCapacityEntry.Date);
                    // not validated: entries pointing at removed master data must move too
                    ResourceAbsence."Resource No." := ResCapacityEntry."Resource No.";
                    ResourceAbsence."Absence Reason Code" := ResCapacityEntry."Absence Reason Code";
                    if ResourceAbsence.Date <> 0D then
                        ResourceAbsence.Validate("Full One Day", true);
                    // Insert(false): an incomplete old entry moves as it is instead of stopping the run or getting lost
                    ResourceAbsence.Insert(false);
                    if (ResourceAbsence."Resource No." = '') or (ResourceAbsence."Absence Reason Code" = '') or (ResourceAbsence.Date = 0D) then
                        Incomplete += 1;
                end;
                ResCapacityEntry.Delete(true);
                Moved += 1;
            until ResCapacityEntry.Next() = 0;
#pragma warning restore AL0432
    end;

    local procedure DeleteAllCapacityEntries() Deleted: Integer
    var
        ResCapacityEntry: Record "Res. Capacity Entry";
    begin
        Deleted := ResCapacityEntry.Count();
        ResCapacityEntry.DeleteAll(true);
    end;

    // Capacity follows the Day Planning load of 2026: per resource and date the sum of
    //  - Assigned Hours of the Assigned Resource, else Requested Hours of the Requested Resource,
    //  - else Requested Hours on the least loaded resource with the skill (Default Skill as fallback).
    // A weekday without any load gets 8 hours on one Default Skill resource.
    // Start / End Time: start as in report "Set Capacity" (setup Work-Hour Template, else 07:00), end = start + hours.
    local procedure CreateCapacity2026(var Skipped: Integer) Created: Integer
    var
        DailyOptimizerSetup: Record "Daily Optimizer Setup";
        WorkHourTemplate: Record "Work-Hour Template";
        SkillCode: Record "Skill Code";
        Resource: Record Resource;
        ResourceSkill: Record "Resource Skill";
        DayPlanning: Record "Day Planning";
        TempUnassigned: Record "Day Planning" temporary;
        ResCapacityEntry: Record "Res. Capacity Entry";
        NewCapacityEntry: Record "Res. Capacity Entry";
        InvoiceResources: List of [Code[20]];
        BlockedResources: List of [Code[20]];
        ResourceGroups: Dictionary of [Code[20], Code[20]];
        SkillResources: Dictionary of [Code[20], List of [Code[20]]];
        Load: Dictionary of [Text, Decimal];
        ExistingCapacity: Dictionary of [Text, Boolean];
        LoadedDates: Dictionary of [Date, Boolean];
        DefaultSkill: Code[20];
        ResNo: Code[20];
        StartTime: Time;
        CapacityDate: Date;
        FromDate: Date;
        ToDate: Date;
        Hours: Decimal;
        Length: Duration;
        EntryNo: Integer;
    begin
        FromDate := DMY2Date(1, 1, 2026);
        ToDate := DMY2Date(31, 12, 2026);

        StartTime := 070000T;
        if DailyOptimizerSetup.Get() then begin
            DefaultSkill := DailyOptimizerSetup."Default Skill";
            if WorkHourTemplate.Get(DailyOptimizerSetup."Work hour Template") then
                if WorkHourTemplate."Default Start Time" <> 0T then
                    StartTime := WorkHourTemplate."Default Start Time";
        end;

        SkillCode.SetFilter("Invoice Resource No.", '<>%1', '');
        if SkillCode.FindSet() then
            repeat
                InvoiceResources.Add(SkillCode."Invoice Resource No.");
            until SkillCode.Next() = 0;

        // Invoice resources are left out here, so they never get capacity
        if Resource.FindSet() then
            repeat
                if not InvoiceResources.Contains(Resource."No.") then begin
                    ResourceGroups.Add(Resource."No.", Resource."Resource Group No.");
                    if Resource.Blocked then
                        BlockedResources.Add(Resource."No.");
                end;
            until Resource.Next() = 0;

        // Candidates for picking, per skill: not blocked, not an invoice resource
        ResourceSkill.SetRange(Type, ResourceSkill.Type::Resource);
        if ResourceSkill.FindSet() then
            repeat
                if ResourceGroups.ContainsKey(ResourceSkill."No.") and not BlockedResources.Contains(ResourceSkill."No.") then
                    AddSkillResource(SkillResources, ResourceSkill."Skill Code", ResourceSkill."No.");
            until ResourceSkill.Next() = 0;

        // Lines with a named resource first, so the picks below see that load
        DayPlanning.SetRange("Plan Date", FromDate, ToDate);
        if DayPlanning.FindSet() then
            repeat
                ResNo := DayPlanning."Assigned Resource No.";
                Hours := DayPlanning."Assigned Hours";
                if ResNo = '' then begin
                    ResNo := DayPlanning."Requested Resource No.";
                    Hours := DayPlanning."Requested Hours";
                end;
                if Hours > 0 then
                    if ResourceGroups.ContainsKey(ResNo) then
                        AddLoad(Load, LoadedDates, ResNo, DayPlanning."Plan Date", Hours)
                    else begin
                        TempUnassigned := DayPlanning;
                        TempUnassigned."Requested Hours" := Hours;
                        TempUnassigned.Insert();
                    end;
            until DayPlanning.Next() = 0;

        if TempUnassigned.FindSet() then
            repeat
                ResNo := PickResource(SkillResources, Load, TempUnassigned.Skill, DefaultSkill, TempUnassigned."Plan Date");
                if ResNo = '' then
                    Skipped += 1
                else
                    AddLoad(Load, LoadedDates, ResNo, TempUnassigned."Plan Date", TempUnassigned."Requested Hours");
            until TempUnassigned.Next() = 0;

        CapacityDate := FromDate;
        while CapacityDate <= ToDate do begin
            if (Date2DWY(CapacityDate, 1) <= 5) and not LoadedDates.ContainsKey(CapacityDate) then begin
                ResNo := PickResource(SkillResources, Load, DefaultSkill, DefaultSkill, CapacityDate);
                if ResNo <> '' then
                    AddLoad(Load, LoadedDates, ResNo, CapacityDate, 8);
            end;
            CapacityDate := CapacityDate + 1;
        end;

        ResCapacityEntry.LockTable();
        if ResCapacityEntry.FindLast() then
            EntryNo := ResCapacityEntry."Entry No.";
        ResCapacityEntry.SetRange(Date, FromDate, ToDate);
        ResCapacityEntry.SetLoadFields("Resource No.", Date);
        if ResCapacityEntry.FindSet() then
            repeat
                ExistingCapacity.Set(LoadKey(ResCapacityEntry."Resource No.", ResCapacityEntry.Date), true);
            until ResCapacityEntry.Next() = 0;

        foreach ResNo in ResourceGroups.Keys() do begin
            CapacityDate := FromDate;
            while CapacityDate <= ToDate do begin
                if Load.Get(LoadKey(ResNo, CapacityDate), Hours) and not ExistingCapacity.ContainsKey(LoadKey(ResNo, CapacityDate)) then begin
                    EntryNo += 1;
                    NewCapacityEntry.Init();
                    NewCapacityEntry."Entry No." := EntryNo;
                    NewCapacityEntry."Resource No." := ResNo;
                    NewCapacityEntry."Resource Group No." := ResourceGroups.Get(ResNo);
                    NewCapacityEntry.Date := CapacityDate;
                    NewCapacityEntry.Capacity := Hours;
                    NewCapacityEntry."Start Time" := StartTime;
                    Length := Round(Hours * 3600000, 1);
                    if Length > 235959T - StartTime then
                        NewCapacityEntry."End Time" := 235959T
                    else
                        NewCapacityEntry."End Time" := StartTime + Length;
                    NewCapacityEntry."Duplicate Id" := 1;
                    NewCapacityEntry.Insert(true);
                    Created += 1;
                end;
                CapacityDate := CapacityDate + 1;
            end;
        end;
    end;

    local procedure AddSkillResource(var SkillResources: Dictionary of [Code[20], List of [Code[20]]]; Skill: Code[20]; ResNo: Code[20])
    var
        Candidates: List of [Code[20]];
    begin
        if SkillResources.Get(Skill, Candidates) then;
        Candidates.Add(ResNo);
        SkillResources.Set(Skill, Candidates);
    end;

    // Least loaded resource on that date with the skill, else with the Default Skill; '' when there is none.
    local procedure PickResource(var SkillResources: Dictionary of [Code[20], List of [Code[20]]]; var Load: Dictionary of [Text, Decimal]; Skill: Code[20]; DefaultSkill: Code[20]; OnDate: Date) Picked: Code[20]
    var
        Candidates: List of [Code[20]];
        Candidate: Code[20];
        Hours: Decimal;
        LowestHours: Decimal;
    begin
        if not SkillResources.Get(Skill, Candidates) then
            if not SkillResources.Get(DefaultSkill, Candidates) then
                exit('');
        foreach Candidate in Candidates do begin
            if not Load.Get(LoadKey(Candidate, OnDate), Hours) then
                Hours := 0;
            if (Picked = '') or (Hours < LowestHours) then begin
                Picked := Candidate;
                LowestHours := Hours;
            end;
        end;
    end;

    local procedure AddLoad(var Load: Dictionary of [Text, Decimal]; var LoadedDates: Dictionary of [Date, Boolean]; ResNo: Code[20]; OnDate: Date; Hours: Decimal)
    var
        Total: Decimal;
    begin
        if Load.Get(LoadKey(ResNo, OnDate), Total) then;
        Load.Set(LoadKey(ResNo, OnDate), Total + Hours);
        LoadedDates.Set(OnDate, true);
    end;

    local procedure LoadKey(ResNo: Code[20]; OnDate: Date): Text
    begin
        exit(ResNo + '|' + Format(OnDate, 0, 9));
    end;

    // Previous one-off repair, kept for reference (not called).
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

    // Every Gen. Business Posting Group (and blank) x every Gen. Product Posting Group. Only blank accounts are filled.
    local procedure CompleteGeneralPostingSetup(var Created: Integer; var Updated: Integer; var BlankAccounts: Integer)
    var
        Setup: Record "General Posting Setup";
        BusGroup: Record "Gen. Business Posting Group";
        ProdGroup: Record "Gen. Product Posting Group";
        RecRef: RecordRef;
        BusCodes: List of [Code[20]];
        BusCode: Code[20];
        AccountFields: List of [Integer];
        Defaults: Dictionary of [Text, Text];
        Changed: Boolean;
    begin
        CollectAccountDefaults(Database::"General Posting Setup", AccountFields, Defaults);

        if Setup.FindSet(true) then
            repeat
                RecRef.GetTable(Setup);
                Changed := FillBlankAccounts(RecRef, AccountFields, Defaults, BlankAccounts);
                RecRef.SetTable(Setup);
                if Setup.Blocked then begin
                    Setup.Blocked := false;
                    Changed := true;
                end;
                if Changed then begin
                    Setup.Modify(false);
                    Updated += 1;
                end;
            until Setup.Next() = 0;

        BusCodes.Add('');
        if BusGroup.FindSet() then
            repeat
                BusCodes.Add(BusGroup.Code);
            until BusGroup.Next() = 0;
        foreach BusCode in BusCodes do
            if ProdGroup.FindSet() then
                repeat
                    if not Setup.Get(BusCode, ProdGroup.Code) then begin
                        Setup.Init();
                        Setup."Gen. Bus. Posting Group" := BusCode;
                        Setup."Gen. Prod. Posting Group" := ProdGroup.Code;
                        RecRef.GetTable(Setup);
                        FillBlankAccounts(RecRef, AccountFields, Defaults, BlankAccounts);
                        RecRef.SetTable(Setup);
                        Setup.Insert(false);
                        Created += 1;
                    end;
                until ProdGroup.Next() = 0;
    end;

    // Every VAT Business Posting Group (and blank) x every VAT Product Posting Group. A new row copies an existing
    // one (same VAT Product group first, Normal VAT first), so VAT % and VAT Identifier stay consistent.
    local procedure CompleteVATPostingSetup(var Created: Integer; var Updated: Integer; var BlankAccounts: Integer)
    var
        Setup: Record "VAT Posting Setup";
        TempSource: Record "VAT Posting Setup" temporary;
        BusGroup: Record "VAT Business Posting Group";
        ProdGroup: Record "VAT Product Posting Group";
        RecRef: RecordRef;
        BusCodes: List of [Code[20]];
        BusCode: Code[20];
        AccountFields: List of [Integer];
        Defaults: Dictionary of [Text, Text];
        Changed: Boolean;
    begin
        CollectAccountDefaults(Database::"VAT Posting Setup", AccountFields, Defaults);

        if Setup.FindSet(true) then
            repeat
                RecRef.GetTable(Setup);
                Changed := FillBlankAccounts(RecRef, AccountFields, Defaults, BlankAccounts);
                RecRef.SetTable(Setup);
                if Setup."VAT Identifier" = '' then begin
                    Setup."VAT Identifier" := GetVATIdentifier(Setup."VAT Prod. Posting Group", Setup."VAT %");
                    Changed := true;
                end;
                if Setup.Blocked then begin
                    Setup.Blocked := false;
                    Changed := true;
                end;
                if Changed then begin
                    Setup.Modify(false);
                    Updated += 1;
                end;
            until Setup.Next() = 0;

        if Setup.FindSet() then
            repeat
                TempSource := Setup;
                TempSource.Insert();
            until Setup.Next() = 0;
        if TempSource.IsEmpty() then
            exit; // nothing to copy from

        BusCodes.Add('');
        if BusGroup.FindSet() then
            repeat
                BusCodes.Add(BusGroup.Code);
            until BusGroup.Next() = 0;
        foreach BusCode in BusCodes do
            if ProdGroup.FindSet() then
                repeat
                    if not Setup.Get(BusCode, ProdGroup.Code) then begin
                        FindVATTemplate(TempSource, ProdGroup.Code);
                        Setup := TempSource;
                        Setup."VAT Bus. Posting Group" := BusCode;
                        Setup."VAT Prod. Posting Group" := ProdGroup.Code;
                        Setup.Insert(false);
                        Created += 1;
                    end;
                until ProdGroup.Next() = 0;
    end;

    local procedure FindVATTemplate(var TempSource: Record "VAT Posting Setup" temporary; ProdCode: Code[20])
    begin
        TempSource.Reset();
        TempSource.SetRange("VAT Prod. Posting Group", ProdCode);
        TempSource.SetRange("VAT Calculation Type", TempSource."VAT Calculation Type"::"Normal VAT");
        if TempSource.FindFirst() then
            exit;
        TempSource.SetRange("VAT Calculation Type");
        if TempSource.FindFirst() then
            exit;
        TempSource.SetRange("VAT Prod. Posting Group");
        TempSource.SetRange("VAT Calculation Type", TempSource."VAT Calculation Type"::"Normal VAT");
        if TempSource.FindFirst() then
            exit;
        TempSource.Reset();
        TempSource.FindFirst();
    end;

    // An identifier already used with this VAT % (same product group first), else a new one: one identifier, one %.
    local procedure GetVATIdentifier(ProdCode: Code[20]; VATPct: Decimal): Code[20]
    var
        Setup: Record "VAT Posting Setup";
        NewIdentifier: Code[20];
    begin
        Setup.SetRange("VAT %", VATPct);
        Setup.SetFilter("VAT Identifier", '<>%1', '');
        Setup.SetRange("VAT Prod. Posting Group", ProdCode);
        if Setup.FindFirst() then
            exit(Setup."VAT Identifier");
        Setup.SetRange("VAT Prod. Posting Group");
        if Setup.FindFirst() then
            exit(Setup."VAT Identifier");

        NewIdentifier := CopyStr('VAT' + Format(VATPct, 0, 9), 1, MaxStrLen(NewIdentifier));
        Setup.Reset();
        Setup.SetRange("VAT Identifier", NewIdentifier);
        Setup.SetFilter("VAT %", '<>%1', VATPct);
        if not Setup.IsEmpty() then
            NewIdentifier := CopyStr(NewIdentifier + 'X', 1, MaxStrLen(NewIdentifier));
        exit(NewIdentifier);
    end;

    // G/L account fields of a posting setup table (product group = field 2) and the value to use for a blank one:
    // from the rows with most accounts filled, a row of the same product group first.
    local procedure CollectAccountDefaults(TableNo: Integer; var AccountFields: List of [Integer]; var Defaults: Dictionary of [Text, Text])
    var
        FieldRec: Record Field;
        RecRef: RecordRef;
        FieldNo: Integer;
        Score: Integer;
        Filled: Integer;
        Value: Text;
        ProdKey: Text;
    begin
        FieldRec.SetRange(TableNo, TableNo);
        FieldRec.SetRange(Class, FieldRec.Class::Normal);
        FieldRec.SetRange(RelationTableNo, Database::"G/L Account");
        FieldRec.SetFilter(ObsoleteState, '<>%1', FieldRec.ObsoleteState::Removed);
        if FieldRec.FindSet() then
            repeat
                AccountFields.Add(FieldRec."No.");
            until FieldRec.Next() = 0;

        RecRef.Open(TableNo);
        for Score := AccountFields.Count() downto 1 do
            if RecRef.FindSet() then
                repeat
                    Filled := 0;
                    foreach FieldNo in AccountFields do
                        if Format(RecRef.Field(FieldNo).Value()) <> '' then
                            Filled += 1;
                    if Filled = Score then
                        foreach FieldNo in AccountFields do begin
                            Value := Format(RecRef.Field(FieldNo).Value());
                            if Value <> '' then begin
                                ProdKey := Format(RecRef.Field(2).Value()) + '|' + Format(FieldNo);
                                if not Defaults.ContainsKey(ProdKey) then
                                    Defaults.Add(ProdKey, Value);
                                if not Defaults.ContainsKey(Format(FieldNo)) then
                                    Defaults.Add(Format(FieldNo), Value);
                            end;
                        end;
                until RecRef.Next() = 0;
        RecRef.Close();
    end;

    local procedure FillBlankAccounts(var RecRef: RecordRef; AccountFields: List of [Integer]; Defaults: Dictionary of [Text, Text]; var BlankAccounts: Integer) Changed: Boolean
    var
        FldRef: FieldRef;
        FieldNo: Integer;
        Value: Text;
    begin
        foreach FieldNo in AccountFields do begin
            FldRef := RecRef.Field(FieldNo);
            if Format(FldRef.Value()) = '' then begin
                // not "or": AL evaluates both sides, the general value would replace the product group value
                if not Defaults.Get(Format(RecRef.Field(2).Value()) + '|' + Format(FieldNo), Value) then
                    if not Defaults.Get(Format(FieldNo), Value) then
                        Value := '';
                if Value <> '' then begin
                    FldRef.Value := Value;
                    Changed := true;
                end else
                    BlankAccounts += 1;
            end;
        end;
    end;

    // Delete(true): the table trigger also clears the global dimension fields on the master records.
    // No dialogs: the Job Task question is skipped by event; cost accounting only asks on "Prompt".
    local procedure DeleteAllDefaultDimensions() Deleted: Integer
    var
        DefaultDimension: Record "Default Dimension";
        CostAccountingSetup: Record "Cost Accounting Setup";
        SkipDimensionConfirm: Codeunit "Skip Dimension Confirm Opt.";
        RestorePrompt: Boolean;
    begin
        if CostAccountingSetup.Get() then
            RestorePrompt := CostAccountingSetup."Align G/L Account" = CostAccountingSetup."Align G/L Account"::Prompt;
        if RestorePrompt then begin
            CostAccountingSetup."Align G/L Account" := CostAccountingSetup."Align G/L Account"::Automatic;
            CostAccountingSetup.Modify();
        end;

        BindSubscription(SkipDimensionConfirm);
        Deleted := DefaultDimension.Count();
        DefaultDimension.DeleteAll(true);
        UnbindSubscription(SkipDimensionConfirm);

        if RestorePrompt then begin
            CostAccountingSetup.Get();
            CostAccountingSetup."Align G/L Account" := CostAccountingSetup."Align G/L Account"::Prompt;
            CostAccountingSetup.Modify();
        end;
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

    /// <summary>
    /// One-off repair: a test of the Request/Assignment board's Accept wrongly assigned lines of Job 50000 /
    /// WO-NEW-0009 / ELEKTR / Sequence 1. Every assigned line except Day Line No. 1370000 (assigned originally)
    /// goes back to unassigned: only the assignment side is reset. Direct assignment and Modify(false): no
    /// table trigger runs.
    /// </summary>
    local procedure UndoAccidentalAcceptTest()
    var
        DayPlanning: Record "Day Planning";
        LinesReset: Integer;
    begin
        DayPlanning.SetRange("Job No.", '50000');
        DayPlanning.SetRange("Job Task No.", 'WO-NEW-0009');
        DayPlanning.SetRange(Skill, 'ELEKTR');
        DayPlanning.SetRange("Sequence No.", 1);
        DayPlanning.SetFilter("Assigned Resource No.", '<>%1', '');
        DayPlanning.SetFilter("Day Line No.", '<>%1', 1370000);
        if DayPlanning.FindSet(true) then
            repeat
                DayPlanning."Assigned Resource No." := '';
                DayPlanning."Assigned Pool Resource No." := '';
                DayPlanning."Start Time Assigned" := 0T;
                DayPlanning."End Time Assigned" := 0T;
                DayPlanning."Idle Minutes Assigned" := 0;
                DayPlanning."Assigned Hours" := 0;
                DayPlanning.Assigned := false;
                DayPlanning.Modify(false);
                LinesReset += 1;
            until DayPlanning.Next() = 0;
        Message('%1 Day Planning line(s) of Job 50000 / WO-NEW-0009 / ELEKTR / Sequence 1 reset to unassigned.', LinesReset);
    end;

    /// <summary>
    /// Current company: assigned lines that still have "Plan Status" = "In Request" get "In Progress", so the
    /// Gantt shows them green. ModifyAll without triggers.
    /// </summary>
    local procedure SetPlanStatusOfAssignedLines()
    var
        DayPlanning: Record "Day Planning";
        LinesChanged: Integer;
    begin
        DayPlanning.SetRange(Assigned, true);
        DayPlanning.SetFilter("Assigned Resource No.", '<>%1', '');
        DayPlanning.SetRange("Plan Status", DayPlanning."Plan Status"::"In Request");
        LinesChanged := DayPlanning.Count();
        DayPlanning.ModifyAll("Plan Status", DayPlanning."Plan Status"::"In Progress", false);
        Message('%1 assigned Day Planning line(s) set to Plan Status In Progress.', LinesChanged);
    end;

    /// <summary>
    /// Current company: Assigned = true without all values table 50610's AssignedCheck requires -> false.
    /// One pass per required field; a line cleared by one pass is no longer selected by the next.
    /// </summary>
    local procedure ClearAssignedOnIncompleteLines()
    var
        DayPlanning: Record "Day Planning";
        LinesChanged: Integer;
    begin
        DayPlanning.SetRange("Assigned Resource No.", '');
        LinesChanged += ClearAssigned(DayPlanning);
        DayPlanning.SetRange("Start Time Assigned", 0T);
        LinesChanged += ClearAssigned(DayPlanning);
        DayPlanning.SetRange("End Time Assigned", 0T);
        LinesChanged += ClearAssigned(DayPlanning);
        DayPlanning.SetRange("Plan Date", 0D);
        LinesChanged += ClearAssigned(DayPlanning);
        DayPlanning.SetRange("Assigned Hours", 0);
        LinesChanged += ClearAssigned(DayPlanning);
        Message('Assigned set to No on %1 incomplete Day Planning line(s).', LinesChanged);
    end;

    local procedure ClearAssigned(var DayPlanning: Record "Day Planning") LinesChanged: Integer
    begin
        DayPlanning.SetRange(Assigned, true);
        LinesChanged := DayPlanning.Count();
        if LinesChanged > 0 then
            DayPlanning.ModifyAll(Assigned, false, false);
        DayPlanning.Reset();
    end;

    /// <summary>
    /// Current company: "Plan Status" = "In Progress" on a line that is not fully assigned -> "In Request".
    /// Tests the fields, not the stored Assigned flag. Posted lines are skipped. Modify(false): no trigger runs.
    /// </summary>
    local procedure SetPlanStatusOfUnassignedLines()
    var
        DayPlanning: Record "Day Planning";
        DayPlanning2: Record "Day Planning";
        LinesChanged: Integer;
    begin
        DayPlanning.SetRange("Plan Status", DayPlanning."Plan Status"::"In Progress");
        DayPlanning.SetRange(Posted, false);
        if DayPlanning.FindSet() then
            repeat
                if not DayPlanning.IsFullyAssigned() then begin
                    DayPlanning2 := DayPlanning;
                    DayPlanning2."Plan Status" := DayPlanning2."Plan Status"::"In Request";
                    DayPlanning2.Modify(false);
                    LinesChanged += 1;
                end;
            until DayPlanning.Next() = 0;
        Message('%1 unassigned Day Planning line(s) set to Plan Status In Request.', LinesChanged);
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