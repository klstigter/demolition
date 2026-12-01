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
                  tabledata Job = rimd;
    UsageCategory = Administration;
    ApplicationArea = All;
    Caption = 'Repair Data';
    ProcessingOnly = true;

    dataset
    {

    }

    trigger OnPreReport()
    begin
        ResetDayPlanningPosted('3fac955c-6fed-f111-84e4-70a8a581be72');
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