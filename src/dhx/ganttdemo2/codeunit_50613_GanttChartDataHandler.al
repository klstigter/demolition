codeunit 50613 "GanttChartDataHandler"
{
    var
        GenUtils: Codeunit "General Planning Utilities";
        ParentJobTaskId: array[10] of Text;
        SkillFilterText: Text;
        ResourceFilterActive: Boolean;
        AllowedResources: Dictionary of [Code[20], Boolean];
        AllowedResourceFilter: Text;
        MatchDP: Record "Day Planning" temporary;
        ScopePairSet: List of [Text];
        InFilterActive: Boolean;
        ScopeUsesPairs: Boolean;
        ResourceNameCache: Dictionary of [Code[20], Text];

    // Resource-panel bars show ALL Day Plannings of a listed resource, but only those matching the
    // active Job/Task/Skill filter (or, task-scoped, the requested "JobNo|JobTaskNo" keys) may count
    // in hours. InitInFilter* set that scope; AddInFilterFlag then adds "in_filter": false to the
    // JSON of every row outside it (flag omitted = in filter / no filter active).
    local procedure InitInFilter(JobNo: Text; JobTaskNo: Text)
    begin
        ScopeUsesPairs := false;
        MatchDP.Reset();
        MatchDP.DeleteAll();
        InFilterActive := (JobNo <> '') or (JobTaskNo <> '') or (SkillFilterText <> '');
        if JobNo <> '' then
            MatchDP.SetFilter("Job No.", JobNo);
        if JobTaskNo <> '' then
            MatchDP.SetFilter("Job Task No.", JobTaskNo);
        if SkillFilterText <> '' then
            MatchDP.SetFilter(Skill, SkillFilterText);
    end;

    local procedure InitInFilterPairs(PairSet: List of [Text])
    begin
        ScopePairSet := PairSet;
        ScopeUsesPairs := true;
        InFilterActive := true;
    end;

    local procedure AddInFilterFlag(var JsonObject: JsonObject; var DayPlanning: Record "Day Planning")
    var
        InFilter: Boolean;
    begin
        if not InFilterActive then
            exit;
        if ScopeUsesPairs then
            InFilter := ScopePairSet.Contains(DayPlanning."Job No." + '|' + DayPlanning."Job Task No.")
        else begin
            MatchDP.Init();
            MatchDP."Job No." := DayPlanning."Job No.";
            MatchDP."Job Task No." := DayPlanning."Job Task No.";
            MatchDP."Day Line No." := 1;
            MatchDP.Skill := DayPlanning.Skill;
            MatchDP.Insert();
            InFilter := not MatchDP.IsEmpty();
            MatchDP.Delete();
        end;
        if not InFilter then
            JsonObject.Add('in_filter', false);
    end;

    /// <summary>Optional Skill filter applied to every Day Planning read (and the task list) of this instance.</summary>
    procedure SetSkillFilter(pSkillFilter: Text)
    begin
        SkillFilterText := pSkillFilter;
    end;

    /// <summary>
    /// Optional Resource No./Name/Resource Group filter: the task list keeps only Posting tasks with a
    /// Day Planning of a matching resource (Assigned, else Requested), the resource panel lists only
    /// matching resources (and no '- NONE -' row). All blank = no resource filter.
    /// </summary>
    procedure SetResourceFilter(pResourceNoFilter: Text; pResourceNameFilter: Text; pResourceGroupFilter: Text)
    var
        Resource: Record Resource;
    begin
        Clear(AllowedResources);
        AllowedResourceFilter := '';
        ResourceFilterActive := (pResourceNoFilter <> '') or (pResourceNameFilter <> '') or (pResourceGroupFilter <> '');
        if not ResourceFilterActive then
            exit;
        Resource.SetLoadFields("No.");
        if pResourceNoFilter <> '' then
            Resource.SetFilter("No.", pResourceNoFilter);
        if pResourceNameFilter <> '' then
            Resource.SetFilter(Name, pResourceNameFilter);
        if pResourceGroupFilter <> '' then
            Resource.SetFilter("Resource Group No.", pResourceGroupFilter);
        if Resource.FindSet() then
            repeat
                AllowedResources.Add(Resource."No.", true);
                if AllowedResourceFilter <> '' then
                    AllowedResourceFilter += '|';
                AllowedResourceFilter += '''' + Resource."No." + '''';
            until Resource.Next() = 0;
    end;

    local procedure IsResourceAllowed(ResourceNo: Code[20]): Boolean
    begin
        if not ResourceFilterActive then
            exit(true);
        exit(AllowedResources.ContainsKey(ResourceNo));
    end;

    procedure GetDateRange(GanttSetup: Record "Gantt Chart Setup";
                           AchorDate: Date;
                           var StartDate: Date;
                           var EndDate: Date)
    var
        DHXDataHandler: Codeunit "DHX Data Handler";
    begin
        case GanttSetup."Date Range Type" of
            GanttSetup."Date Range Type"::"Date Range":
                begin
                    StartDate := GanttSetup."From Date";
                    EndDate := GanttSetup."To Date";
                end;
            GanttSetup."Date Range Type"::Weekly:
                begin
                    DHXDataHandler.GetWeekPeriodDates(AchorDate, StartDate, EndDate);
                    // anchor week + 4 more = 5 weeks
                    EndDate := Calcdate('<4W>', EndDate);
                end;
            GanttSetup."Date Range Type"::Calculated:
                begin
                    GanttSetup.TestField("From Data Formula");
                    GanttSetup.TestField("To Data Formula");
                    StartDate := CalcDate(GanttSetup."From Data Formula", AchorDate);
                    EndDate := CalcDate(GanttSetup."To Data Formula", AchorDate);
                end;
        end;
        if EndDate = 0D then
            EndDate := DMY2Date(31, 12, 9999); // Far future date
        if StartDate > EndDate then
            EndDate := StartDate;
    end;

    procedure GetJobTasksAsJson(AchorDate: Date; pJobFilter: Text) JsonText: Text //StartDate: Date; JobNo: Code[20]
    begin
        exit(GetJobTasksAsJson(AchorDate, pJobFilter, ''));
    end;

    procedure GetJobTasksAsJson(AchorDate: Date; pJobFilter: Text; pJobTaskFilter: Text) JsonText: Text
    var
        GanttSetup: Record "Gantt Chart Setup";
        JobTaskByPlanned: Record "Job Task";
        JobTaskByConstraint: Record "Job Task";
        JobTask: Record "Job Task";
        StartDate: Date;
        EndDate: Date;
        EffectiveStartDate: Date;
        EffectiveEndDate: Date;
        JsonArray: JsonArray;
        JsonObject: JsonObject;
        JobNoFilter: Text;
        OldJobNo: Code[20];
        Skip: Boolean;
        HasPlannedRow: Boolean;
        HasConstraintRow: Boolean;
        KeyCompare: Integer;
        FromConstraintRow: Boolean;
        SkillDayPlanning: Record "Day Planning";
        SkillTaskKeys: List of [Text];
        SkillTaskKey: Text;
        SkillPass: Integer;
    begin
        GanttSetup.Get(UserId);
        JobNoFilter := GanttSetup."Job No. Filter";
        if pJobFilter <> '' then
            JobNoFilter := pJobFilter;
        GetDateRange(GanttSetup, AchorDate, StartDate, EndDate);

        // Two independently server-side-filtered cursors, merge-joined below in primary-key
        // (Job No., Job Task No.) order - NOT a single unfiltered FindSet() over the whole table.
        // Cursor 1: tasks whose own Planned dates overlap the visible window (original behavior).
        if JobNoFilter <> '' then
            JobTaskByPlanned.SetFilter("Job No.", JobNoFilter);
        if pJobTaskFilter <> '' then
            JobTaskByPlanned.SetFilter("Job Task No.", pJobTaskFilter);
        JobTaskByPlanned.SetFilter(VisualBarStartDate, '<=%1', EndDate);
        JobTaskByPlanned.SetFilter(VisualBarEndDate, '>=%1', StartDate);

        // Cursor 2: tasks whose persisted constraint-derived period ("Constraint Calc. - Start/End
        // Date", kept up to date by UpdateConstraintCalcDates in tableext 50605) overlaps the
        // visible window. Mirrors Cursor 1's shape exactly, now that the constraint math is
        // precomputed at write time instead of on every read - bounded by how many tasks actually
        // use constraint scheduling, NOT by overall Job Task table size.
        if JobNoFilter <> '' then
            JobTaskByConstraint.SetFilter("Job No.", JobNoFilter);
        if pJobTaskFilter <> '' then
            JobTaskByConstraint.SetFilter("Job Task No.", pJobTaskFilter);
        JobTaskByConstraint.SetFilter("Constraint Calc. - Start Date", '<=%1', EndDate);
        JobTaskByConstraint.SetFilter("Constraint Calc. - End Date", '>=%1', StartDate);

        // Skill filter: Job Task has no skill field, so keep only Posting tasks that have at least
        // one Day Planning with that Skill (non-posting parent rows stay so the tree is not orphaned).
        // Resource filter works the same way: keep Posting tasks with a Day Planning of a matching
        // resource (Assigned, else Requested) - pass 1 = Assigned, pass 2 = only Requested.
        if (SkillFilterText <> '') or ResourceFilterActive then
            for SkillPass := 1 to 2 do
                if (SkillPass = 1) or ResourceFilterActive then begin
                    SkillDayPlanning.Reset();
                    SkillDayPlanning.SetLoadFields("Job No.", "Job Task No.", Skill, "Assigned Resource No.", "Requested Resource No.");
                    if JobNoFilter <> '' then
                        SkillDayPlanning.SetFilter("Job No.", JobNoFilter);
                    if pJobTaskFilter <> '' then
                        SkillDayPlanning.SetFilter("Job Task No.", pJobTaskFilter);
                    if SkillFilterText <> '' then
                        SkillDayPlanning.SetFilter(Skill, SkillFilterText);
                    if ResourceFilterActive then
                        if SkillPass = 1 then
                            SkillDayPlanning.SetFilter("Assigned Resource No.", AllowedResourceFilter)
                        else begin
                            SkillDayPlanning.SetRange("Assigned Resource No.", '');
                            SkillDayPlanning.SetFilter("Requested Resource No.", AllowedResourceFilter);
                        end;
                    if (not ResourceFilterActive) or (AllowedResourceFilter <> '') then
                        if SkillDayPlanning.FindSet() then
                            repeat
                                SkillTaskKey := SkillDayPlanning."Job No." + '|' + SkillDayPlanning."Job Task No.";
                                if not SkillTaskKeys.Contains(SkillTaskKey) then
                                    SkillTaskKeys.Add(SkillTaskKey);
                            until SkillDayPlanning.Next() = 0;
                end;

        HasPlannedRow := JobTaskByPlanned.FindSet();
        HasConstraintRow := JobTaskByConstraint.FindSet();
        while HasPlannedRow or HasConstraintRow do begin
            // Merge-join: both cursors are already ordered by primary key, so at each step take
            // whichever current row sorts first. A row satisfying BOTH filters (valid Planned
            // dates AND a populated constraint) appears in both cursors - KeyCompare = 0 dedupes
            // it to a single processing pass via the Planned-dates cursor and advances both.
            if HasPlannedRow and HasConstraintRow then
                KeyCompare := CompareJobTaskKey(JobTaskByPlanned, JobTaskByConstraint)
            else
                if HasPlannedRow then
                    KeyCompare := -1 else
                    KeyCompare := 1;

            FromConstraintRow := KeyCompare > 0;
            if FromConstraintRow then
                JobTask := JobTaskByConstraint
            else
                JobTask := JobTaskByPlanned;
            if OldJobNo <> JobTask."Job No." then begin
                OldJobNo := JobTask."Job No.";
                clear(ParentJobTaskId);
            end;
            Skip := (JobTask."Job Task Type" = JobTask."Job Task Type"::"End-Total") or
                 (JobTask."Job Task Type" = JobTask."Job Task Type"::"Total");
            if (not Skip) and ((SkillFilterText <> '') or ResourceFilterActive) and (JobTask."Job Task Type" = JobTask."Job Task Type"::Posting) then
                Skip := not SkillTaskKeys.Contains(JobTask."Job No." + '|' + JobTask."Job Task No.");
            if not Skip then begin
                // GetEffectivePeriod is now a plain field pick (no date math - see below), so this
                // re-check is cheap. Still needed: a row can have BOTH complete-but-out-of-window
                // Planned dates (fails Cursor 1) AND an in-window Constraint Calc period (passes
                // Cursor 2) - GetEffectivePeriod always prefers real Planned dates when both are
                // set, so without this guard such a row would slip through via Cursor 2 and then
                // render at its out-of-window Planned position instead of being excluded.
                GetEffectivePeriod(JobTask, EffectiveStartDate, EffectiveEndDate);
                if (EffectiveStartDate = 0D) or (EffectiveEndDate = 0D) or
                   (EffectiveStartDate > EndDate) or (EffectiveEndDate < StartDate)
                then
                    Skip := true;
            end;
            if not skip then begin
                JsonObject := CreateJobTaskJsonObject(JobTask);
                JsonArray.Add(JsonObject);
            end;
            if KeyCompare = 0 then begin
                HasPlannedRow := JobTaskByPlanned.Next() <> 0;
                HasConstraintRow := JobTaskByConstraint.Next() <> 0;
            end else
                if FromConstraintRow then
                    HasConstraintRow := JobTaskByConstraint.Next() <> 0
                else
                    HasPlannedRow := JobTaskByPlanned.Next() <> 0;
        end;

        JsonArray.WriteTo(JsonText);
    end;

    /// <summary>
    /// Compares two Job Task records by primary key (Job No., Job Task No.) for the merge-join
    /// in GetJobTasksAsJson. Returns -1 if A sorts before B, 0 if equal, 1 if A sorts after B.
    /// </summary>
    local procedure CompareJobTaskKey(A: Record "Job Task"; B: Record "Job Task") Result: Integer
    begin
        if A."Job No." < B."Job No." then
            exit(-1);
        if A."Job No." > B."Job No." then
            exit(1);
        if A."Job Task No." < B."Job Task No." then
            exit(-1);
        if A."Job Task No." > B."Job Task No." then
            exit(1);
        exit(0);
    end;

    /// <summary>
    /// Resolves the effective Start/Finish period used to place a Job Task's bar on the Gantt.
    /// When both PlannedStartDate and PlannedEndDate are populated, they are used unchanged.
    /// Otherwise falls back to the persisted "Constraint Calc. - Start/End Date" fields (tableext
    /// 50605), which UpdateConstraintCalcDates keeps up to date whenever "Constraint Type"/
    /// "Constraint Date"/"Max Duration" change - the constraint math itself no longer happens
    /// here, this is now a plain field pick. Those calc fields are already 0D/0D when the
    /// constraint isn't fully populated, so no source is available and the caller excludes the row.
    /// </summary>
    local procedure GetEffectivePeriod(JobTask: Record "Job Task"; var EffectiveStartDate: Date; var EffectiveEndDate: Date)
    begin
        if (JobTask.VisualBarStartDate <> 0D) and (JobTask.VisualBarEndDate <> 0D) then begin
            EffectiveStartDate := JobTask.VisualBarStartDate;
            EffectiveEndDate := JobTask.VisualBarEndDate;
        end else begin
            EffectiveStartDate := JobTask."Constraint Calc. - Start Date";
            EffectiveEndDate := JobTask."Constraint Calc. - End Date";
        end;
    end;

    local procedure CreateJobTaskJsonObject(JobTask: Record "Job Task") JsonObject: JsonObject
    var
        VisualDefaultSettings: Codeunit "Visual Default Settings";
        ColorTxt: Text;
        StartDateText: Text;
        StartEndText: Text;
        ConstraintDateText: Text;
        SchedulingTypeText: Text;
        GanttDuration: Integer;
        EffectiveStartDate: Date;
        EffectiveEndDate: Date;
        ConstraintTypeText: Text;
    begin

        GetEffectivePeriod(JobTask, EffectiveStartDate, EffectiveEndDate);

        JsonObject.Add('id', Format(JobTask."Job No.") + '|' + Format(JobTask."Job Task No."));
        JsonObject.Add('text', (JobTask."Job Task Type" = JobTask."Job Task Type"::Posting ? JobTask."Job Task No." + ' - ' : '') + JobTask.Description);
        // Start date (format: dd-MM-yyyy)
        if EffectiveStartDate <> 0D then
            StartDateText := FormatDate(EffectiveStartDate)
        else
            StartDateText := '';
        JsonObject.Add('start_date', StartDateText);

        // Deliberately NOT JobTask.Duration - that stored field can go stale relative to
        // PlannedStartDate/PlannedEndDate (e.g. a task whose dates were reshuffled by a path
        // that doesn't call CalculateDuration() afterward), and DHTMLX's own "duration" is an
        // INCLUSIVE day count (end_date = start_date + duration, exclusive) - the same "+1"
        // formula CalculateDuration() itself uses (tableext 50605: PlannedEndDate -
        // PlannedStartDate + 1). Recomputing it fresh here from the two dates guarantees the
        // rendered bar can never desync from what the task's own card shows, regardless of
        // whether the stored Duration field happens to be in sync.
        // EffectiveStartDate/EffectiveEndDate fall back to the constraint-derived period when
        // Planned dates aren't both populated (see GetEffectivePeriod).
        if (EffectiveStartDate <> 0D) and (EffectiveEndDate <> 0D) then
            GanttDuration := EffectiveEndDate - EffectiveStartDate + 1
        else
            GanttDuration := JobTask.Duration;
        JsonObject.Add('duration', GanttDuration);
        JsonObject.Add('bcJobNo', JobTask."Job No.");
        JsonObject.Add('bcJobTaskNo', JobTask."Job Task No.");
        SchedulingTypeText := GetSchedulingTypeText(JobTask."Scheduling Type");
        JsonObject.Add('schedulingType', SchedulingTypeText);

        // "Constraint Type" always carries a value (InitValue = ASAP - see tableext 50605's
        // UpdateConstraintCalcDates comment), so it isn't a reliable "is a constraint populated"
        // signal on its own. Gate on "Constraint Date" instead, same as the rest of the constraint
        // logic does. Format() on an enum returns its Caption (human-readable text), not its Name.
        // NOTE: bcConstraintType/bcConstraintDate/bcMaxDuration are distinct from DHTMLX's own
        // built-in constraint_type/constraint_date auto-scheduling keys used elsewhere in this
        // pipeline (codeunit 50616, wrapper.js) - do not conflate the two.
        if JobTask."Constraint Date" <> 0D then
            ConstraintTypeText := Format(JobTask."Constraint Type")
        else
            ConstraintTypeText := '';
        JsonObject.Add('bcConstraintType', ConstraintTypeText);
        JsonObject.Add('bcConstraintDate', FormatDate(JobTask."Constraint Date"));
        JsonObject.Add('bcMaxDuration', JobTask."Max Duration");

        JsonObject.Add('progress', JobTask."Progress" / 100); // Convert percentage to a value between 0 and 1
        // Colour for every task bar:
        // Starting seed colour for every task bar, (sole source)
        // "Daily Optimizer Setup"."GTB Color" via codeunit 50609's GetGanttTaskBarColor for
        // Posting Job Tasks, or "Daily Optimizer Setup"."GTB Color (non posting)" via that
        // codeunit's GetGanttTaskBarColorNonPosting for every other Job Task Type, each falling
        // back to that codeunit's own built-in default when unset. The progressColor (darker
        // shade, or "Daily Optimizer Setup"."GTB Progress Color" when set) is derived in JS from
        // this value - see wrapper.js's onTaskLoading/_gtbProgressOverride.
        if JobTask."Job Task Type" = JobTask."Job Task Type"::Posting then
            ColorTxt := VisualDefaultSettings.GetGanttTaskBarColor()
        else
            ColorTxt := VisualDefaultSettings.GetGanttTaskBarColorNonPosting();

        JsonObject.Add('color', ColorTxt);

        JsonObject.Add('indentation', JobTask.Indentation);
        JsonObject.Add('bold', JobTask."Job Task Type" <> jobtask."Job Task Type"::Posting);
        IF JobTask."Job Task Type" <> JobTask."Job Task Type"::Posting THEN begin
            ParentJobTaskId[JobTask.Indentation + 2] := Format(JobTask."Job No.") + '|' + Format(JobTask."Job Task No.");
            JsonObject.Add('open', true); // tell DHTMLX to render this parent row expanded
        end;
        JsonObject.Add('parent', ParentJobTaskId[JobTask.Indentation + 1]);
    end;

    local procedure FormatDate(InputDate: Date) FormattedDate: Text
    begin
        if InputDate = 0D then
            exit('');

        FormattedDate := Format(InputDate, 0, '<Year4>-<Month,2>-<Day,2>');
    end;

    local procedure GetSchedulingTypeText(SchedulingType: Enum schedulingType) SchedulingTypeText: Text
    begin
        case SchedulingType of
            SchedulingType::FixedDuration:
                SchedulingTypeText := 'fixed_duration';
            //TODO
            // SchedulingType::FixedUnits:
            //     SchedulingTypeText := 'fixed_units';
            SchedulingType::FixedWork:
                SchedulingTypeText := 'fixed_work';
            else
                SchedulingTypeText := '';
        end;
    end;

    procedure GetResourcesAsJson() JsonText: Text
    var
        Resource: Record Resource;
        JsonArray: JsonArray;
        JsonObject: JsonObject;
    begin
        GetEmptyResourceAsJson(JsonArray);
        if Resource.FindSet() then
            repeat
                JsonObject.Add('key', 'RES-' + Resource."No.");
                JsonObject.Add('label', Resource.Name + ' (' + Resource."No." + ')');
                JsonArray.Add(JsonObject);
                Clear(JsonObject);
            until Resource.Next() = 0;

        JsonArray.WriteTo(JsonText);
    end;

    // Returns only resources used by the Day Plannings GetDayPlanningsAsJson(AnchorDate, JobNo, JobTaskNo)
    // would load (same period + filters, same two passes, same Assigned-else-Requested rule as GetResourceId).
    procedure GetResourcesAsJson(AnchorDate: Date; JobNo: Text; JobTaskNo: Text) JsonText: Text
    var
        Resource: Record Resource;
        UsedResources: Dictionary of [Code[20], Boolean];
        JsonArray: JsonArray;
        JsonObject: JsonObject;
    begin
        CollectUsedResources(AnchorDate, JobNo, JobTaskNo, UsedResources);

        GetEmptyResourceAsJson(JsonArray);
        Resource.SetLoadFields("No.", Name);
        if Resource.FindSet() then
            repeat
                if UsedResources.ContainsKey(Resource."No.") then begin
                    JsonObject.Add('key', 'RES-' + Resource."No.");
                    JsonObject.Add('label', Resource.Name + ' (' + Resource."No." + ')');
                    JsonArray.Add(JsonObject);
                    Clear(JsonObject);
                end;
            until Resource.Next() = 0;

        JsonArray.WriteTo(JsonText);
    end;

    // Collects the resources listed in the resource panel (Default scope): those used by the Day
    // Plannings matching the Job/Job Task/Skill filters in the period (same two passes, same
    // Assigned-else-Requested rule as GetResourceId). Only decides which resource ROWS are listed -
    // the bars of those rows are loaded by resource, not by these filters (see
    // SetDayPlanningPassFilters).
    local procedure CollectUsedResources(AnchorDate: Date; JobNo: Text; JobTaskNo: Text; var UsedResources: Dictionary of [Code[20], Boolean])
    var
        GanttSetup: Record "Gantt Chart Setup";
        DayPlanning: Record "Day Planning";
        JobTask: Record "Job Task";
        UsedResourcesQuery: Query "Day Planning Used Resources";
        ResourceNo: Code[20];
        StartDate: Date;
        EndDate: Date;
    begin
        GanttSetup.Get(UserId);
        GetDateRange(GanttSetup, AnchorDate, StartDate, EndDate);
        if JobNo <> '' then
            UsedResourcesQuery.SetFilter(JobNoFilter, JobNo);
        if JobTaskNo <> '' then
            UsedResourcesQuery.SetFilter(JobTaskNoFilter, JobTaskNo);
        if SkillFilterText <> '' then
            UsedResourcesQuery.SetFilter(SkillFilter, SkillFilterText);
        if AnchorDate <> 0D then
            UsedResourcesQuery.SetRange(PlanDateFilter, StartDate, EndDate);
        if UsedResourcesQuery.Open() then
            while UsedResourcesQuery.Read() do begin
                ResourceNo := UsedResourcesQuery.AssignedResourceNo;
                if ResourceNo = '' then
                    ResourceNo := UsedResourcesQuery.RequestedResourceNo;
                if (ResourceNo <> '') and IsResourceAllowed(ResourceNo) then
                    if not UsedResources.ContainsKey(ResourceNo) then
                        UsedResources.Add(ResourceNo, true);
            end;
        UsedResourcesQuery.Close();

        DayPlanning.SetLoadFields("Assigned Resource No.", "Requested Resource No.", "Job No.", "Job Task No.", "Plan Date", "Plan Status", "Order Intake No.");
        if JobNo <> '' then
            DayPlanning.SetFilter("Job No.", JobNo);
        if JobTaskNo <> '' then
            DayPlanning.SetFilter("Job Task No.", JobTaskNo);
        if SkillFilterText <> '' then
            DayPlanning.SetFilter(Skill, SkillFilterText);
        DayPlanning.SetRange("Plan Status", DayPlanning."Plan Status"::"In Request");
        DayPlanning.SetRange("Plan Date", 0D);
        DayPlanning.SetFilter("Order Intake No.", '<>%1', '');
        if DayPlanning.FindSet() then
            repeat
                if JobTask.Get(DayPlanning."Job No.", DayPlanning."Job Task No.") then
                    if (JobTask."Placeholder Date" >= StartDate) and (JobTask."Placeholder Date" <= EndDate) then
                        AddUsedResource(UsedResources, DayPlanning);
            until DayPlanning.Next() = 0;
    end;

    local procedure BuildResourceFilter(UsedResources: Dictionary of [Code[20], Boolean]) ResFilter: Text
    var
        ResourceNo: Code[20];
    begin
        foreach ResourceNo in UsedResources.Keys() do begin
            if ResFilter <> '' then
                ResFilter += '|';
            ResFilter += ResourceNo;
        end;
    end;

    // Filters DayPlanning for one of the six resource-panel passes. The bars of a listed resource
    // row depend ONLY on the resource and the date range - never on Job/Job Task/Skill:
    //   1: dated, Assigned Resource in ResFilter        4: undated placeholder, Assigned in ResFilter
    //   2: dated, no Assigned, Requested in ResFilter   5: undated placeholder, no Assigned, Requested in ResFilter
    //   3: dated, no resource at all ('- NONE -' row)   6: undated placeholder, no resource at all
    // Passes 3 and 6 have no resource to filter on, so they keep the Job/Job Task/Skill filters.
    // Returns false when the pass has nothing to load (resource pass with an empty ResFilter).
    local procedure SetDayPlanningPassFilters(var DayPlanning: Record "Day Planning"; Pass: Integer; ResFilter: Text; FromDate: Date; ToDate: Date; JobNo: Text; JobTaskNo: Text): Boolean
    begin
        DayPlanning.Reset();
        if ((Pass = 1) or (Pass = 2) or (Pass = 4) or (Pass = 5)) and (ResFilter = '') then
            exit(false);
        case Pass of
            1, 4:
                DayPlanning.SetFilter("Assigned Resource No.", ResFilter);
            2, 5:
                begin
                    DayPlanning.SetRange("Assigned Resource No.", '');
                    DayPlanning.SetFilter("Requested Resource No.", ResFilter);
                end;
            3, 6:
                begin
                    if ResourceFilterActive then
                        exit(false); // a resource filter hides the '- NONE -' row
                    DayPlanning.SetRange("Assigned Resource No.", '');
                    DayPlanning.SetRange("Requested Resource No.", '');
                    if JobNo <> '' then
                        DayPlanning.SetFilter("Job No.", JobNo);
                    if JobTaskNo <> '' then
                        DayPlanning.SetFilter("Job Task No.", JobTaskNo);
                    if SkillFilterText <> '' then
                        DayPlanning.SetFilter(Skill, SkillFilterText);
                end;
        end;
        if Pass <= 3 then begin
            if (FromDate <> 0D) and (ToDate <> 0D) then
                DayPlanning.SetRange("Plan Date", FromDate, ToDate)
            else
                if FromDate <> 0D then
                    DayPlanning.SetFilter("Plan Date", '>=%1', FromDate)
                else
                    if ToDate <> 0D then
                        DayPlanning.SetFilter("Plan Date", '<=%1', ToDate);
        end else begin
            DayPlanning.SetRange("Plan Status", DayPlanning."Plan Status"::"In Request");
            DayPlanning.SetRange("Plan Date", 0D);
            DayPlanning.SetFilter("Order Intake No.", '<>%1', '');
        end;
        exit(true);
    end;

    // Real daily capacity of the listed resources (Default scope), as a flat JSON array
    // [{"r":"RES-<No>","d":"yyyy-mm-dd","h":<summed Res. Capacity Entry.Capacity>}], for the resource
    // panel's cell colour. One query for all listed resources + the displayed period.
    procedure GetResourceCapacityAsJson(AnchorDate: Date; JobNo: Text; JobTaskNo: Text) JsonText: Text
    var
        GanttSetup: Record "Gantt Chart Setup";
        UsedResources: Dictionary of [Code[20], Boolean];
        StartDate: Date;
        EndDate: Date;
    begin
        GanttSetup.Get(UserId);
        GetDateRange(GanttSetup, AnchorDate, StartDate, EndDate);
        CollectUsedResources(AnchorDate, JobNo, JobTaskNo, UsedResources);
        if AnchorDate = 0D then begin
            StartDate := 0D;
            EndDate := 0D;
        end;
        exit(BuildCapacityJson(BuildResourceFilter(UsedResources), StartDate, EndDate));
    end;

    // Same for the task-scoped ('Show Job Resources') panel.
    procedure GetResourceCapacityByJobTaskAsJson(JobTaskKeys: List of [Text]; FromDate: Date; ToDate: Date) JsonText: Text
    var
        ResourceNos: List of [Code[20]];
        ResFilter: Text;
        ResNo: Code[20];
    begin
        CollectResourceNosByJobTask(JobTaskKeys, FromDate, ToDate, ResourceNos);
        foreach ResNo in ResourceNos do begin
            if ResFilter <> '' then
                ResFilter += '|';
            ResFilter += ResNo;
        end;
        exit(BuildCapacityJson(ResFilter, FromDate, ToDate));
    end;

    local procedure BuildCapacityJson(ResFilter: Text; FromDate: Date; ToDate: Date) JsonText: Text
    var
        CapacityQry: Query "Resource Capacity Per Day";
        JsonArray: JsonArray;
        JsonObject: JsonObject;
    begin
        if ResFilter <> '' then begin
            CapacityQry.SetFilter(ResourceNoFilter, ResFilter);
            if (FromDate <> 0D) and (ToDate <> 0D) then
                CapacityQry.SetRange(DateFilter, FromDate, ToDate);
            if CapacityQry.Open() then begin
                while CapacityQry.Read() do begin
                    Clear(JsonObject);
                    JsonObject.Add('r', 'RES-' + CapacityQry.ResourceNo);
                    JsonObject.Add('d', Format(CapacityQry.CapacityDate, 0, '<Year4>-<Month,2>-<Day,2>'));
                    JsonObject.Add('h', CapacityQry.Capacity);
                    JsonArray.Add(JsonObject);
                end;
                CapacityQry.Close();
            end;
        end;
        JsonArray.WriteTo(JsonText);
    end;

    // Cheap change marker (record count + latest SystemModifiedAt) over exactly the Day Plannings the
    // Default resource panel shows (same listed resources, same six passes). Used by page 50620 to
    // detect changes after a sub page closes.
    procedure GetDayPlanningFingerprint(AnchorDate: Date; JobNo: Text; JobTaskNo: Text; var Cnt: Integer; var MaxModified: DateTime)
    var
        GanttSetup: Record "Gantt Chart Setup";
        DayPlanning: Record "Day Planning";
        UsedResources: Dictionary of [Code[20], Boolean];
        ResFilter: Text;
        StartDate: Date;
        EndDate: Date;
        FromDate: Date;
        ToDate: Date;
        Pass: Integer;
    begin
        Cnt := 0;
        MaxModified := 0DT;
        GanttSetup.Get(UserId);
        GetDateRange(GanttSetup, AnchorDate, StartDate, EndDate);
        if AnchorDate <> 0D then begin
            FromDate := StartDate;
            ToDate := EndDate;
        end;
        CollectUsedResources(AnchorDate, JobNo, JobTaskNo, UsedResources);
        ResFilter := BuildResourceFilter(UsedResources);
        for Pass := 1 to 6 do
            if SetDayPlanningPassFilters(DayPlanning, Pass, ResFilter, FromDate, ToDate, JobNo, JobTaskNo) then begin
                DayPlanning.SetLoadFields(SystemModifiedAt);
                AddToFingerprint(DayPlanning, Cnt, MaxModified);
            end;
    end;

    // Same as above for the task-scoped ('Show Job Resources') panel: listed resources come from the
    // given "JobNo|JobTaskNo" keys, bars are those resources' Day Plannings in FromDate..ToDate.
    procedure GetDayPlanningFingerprintByJobTask(JobTaskKeys: List of [Text]; FromDate: Date; ToDate: Date; var Cnt: Integer; var MaxModified: DateTime)
    var
        DayPlanning: Record "Day Planning";
        ResourceNos: List of [Code[20]];
        ResFilter: Text;
        ResNo: Code[20];
        Pass: Integer;
    begin
        Cnt := 0;
        MaxModified := 0DT;
        CollectResourceNosByJobTask(JobTaskKeys, FromDate, ToDate, ResourceNos);
        foreach ResNo in ResourceNos do begin
            if ResFilter <> '' then
                ResFilter += '|';
            ResFilter += ResNo;
        end;
        for Pass := 1 to 2 do
            if SetDayPlanningPassFilters(DayPlanning, Pass, ResFilter, FromDate, ToDate, '', '') then begin
                DayPlanning.SetLoadFields(SystemModifiedAt);
                AddToFingerprint(DayPlanning, Cnt, MaxModified);
            end;
    end;

    local procedure AddToFingerprint(var DayPlanning: Record "Day Planning"; var Cnt: Integer; var MaxModified: DateTime)
    begin
        if DayPlanning.FindSet() then
            repeat
                Cnt += 1;
                if DayPlanning.SystemModifiedAt > MaxModified then
                    MaxModified := DayPlanning.SystemModifiedAt;
            until DayPlanning.Next() = 0;
    end;

    local procedure AddUsedResource(var UsedResources: Dictionary of [Code[20], Boolean]; DayPlanning: Record "Day Planning")
    var
        ResourceNo: Code[20];
    begin
        ResourceNo := DayPlanning."Assigned Resource No.";
        if ResourceNo = '' then
            ResourceNo := DayPlanning."Requested Resource No.";
        if (ResourceNo <> '') and IsResourceAllowed(ResourceNo) then
            if not UsedResources.ContainsKey(ResourceNo) then
                UsedResources.Add(ResourceNo, true);
    end;

    // Returns only resources assigned to the given Job Task via Day Plannings.
    // Falls back to all resources if no Day Planning assignments exist.
    /// <summary>
    /// Returns day planning JSON for all job tasks in the marked set, filtered to FromDate..ToDate.
    /// Used to reload only the relevant events in the resource panel when the user
    /// right-clicks a task in the Gantt → Show Job Resources.
    /// </summary>
    /// <summary>
    /// Returns day planning JSON for the given "JobNo|JobTaskNo" keys (one entry per Job Task,
    /// same convention as page 50620's ResourcePanelChildTaskIds), filtered to FromDate..ToDate.
    /// Single pass over a Query on "Day Planning" - replaces the previous var-Record/marked-set
    /// signature, whose per-Job-Task FindSet() loop was an N+1 round trip against a huge table.
    /// Plain Text keys (not Record marks) also make this callable from a Page Background Task's
    /// own read-only session, where marks set on the interactive session's Record don't exist.
    /// </summary>
    procedure GetDayPlanningsByJobTaskAsJson(JobTaskKeys: List of [Text]; FromDate: Date; ToDate: Date) JsonText: Text
    var
        DayPlanningByJobTaskQry: Query "Day Planning By Job Task";
        DayPlanning: Record "Day Planning";
        JsonArray: JsonArray;
        JsonObject: JsonObject;
        JobNoFilterText: Text;
        JobTaskNoFilterText: Text;
        PairSet: List of [Text];
        ResourceNos: List of [Code[20]];
        RowResourceNo: Code[20];
        ResNo: Code[20];
        ResFilter: Text;
        Pass: Integer;
    begin
        if JobTaskKeys.Count() = 0 then begin
            JsonArray.WriteTo(JsonText);
            exit;
        end;

        BuildJobTaskKeyFilters(JobTaskKeys, JobNoFilterText, JobTaskNoFilterText, PairSet);
        if (JobNoFilterText = '') or (JobTaskNoFilterText = '') then begin
            JsonArray.WriteTo(JsonText);
            exit;
        end;

        InitInFilterPairs(PairSet);

        // Pass 1: the requested Job Tasks. Rows WITH a resource only contribute that resource to the
        // listed rows (their bars come from the resource-scoped load below); rows WITHOUT a resource
        // (the '- NONE -' row) have nothing to scope by, so they stay Job Task scoped.
        DayPlanningByJobTaskQry.SetFilter(JobNoFilter, JobNoFilterText);
        DayPlanningByJobTaskQry.SetFilter(JobTaskNoFilter, JobTaskNoFilterText);
        ApplyPlanDateFilter(DayPlanningByJobTaskQry, FromDate, ToDate);
        if DayPlanningByJobTaskQry.Open() then begin
            while DayPlanningByJobTaskQry.Read() do
                // The two OR-lists above are independent (all distinct Job Nos | all distinct Job
                // Task Nos across the requested keys), so a row could in principle satisfy both
                // without being one of the actual requested pairs - re-check against the exact
                // key set before including it. Cheap in-memory check, no extra DB round trip.
                if PairSet.Contains(DayPlanningByJobTaskQry.JobNo + '|' + DayPlanningByJobTaskQry.JobTaskNo) then begin
                    RowResourceNo := DayPlanningByJobTaskQry.AssignedResourceNo;
                    if RowResourceNo = '' then
                        RowResourceNo := DayPlanningByJobTaskQry.RequestedResourceNo;
                    if RowResourceNo <> '' then begin
                        if not ResourceNos.Contains(RowResourceNo) then
                            ResourceNos.Add(RowResourceNo);
                    end else
                        JsonArray.Add(BuildDayPlanningJsonObject(
                            DayPlanningByJobTaskQry.SystemId, DayPlanningByJobTaskQry.JobNo, DayPlanningByJobTaskQry.JobTaskNo,
                            DayPlanningByJobTaskQry.PlanDate, DayPlanningByJobTaskQry.DayLineNo, DayPlanningByJobTaskQry.StartTimeAssigned,
                            DayPlanningByJobTaskQry.EndTimeAssigned, DayPlanningByJobTaskQry.StartTimeRequested, DayPlanningByJobTaskQry.EndTimeRequested,
                            DayPlanningByJobTaskQry.AssignedHours, DayPlanningByJobTaskQry.RequestedHours, DayPlanningByJobTaskQry.NonWorkingMinutesAssigned,
                            DayPlanningByJobTaskQry.NonWorkingMinutesRequested, DayPlanningByJobTaskQry.AssignedResourceNo, DayPlanningByJobTaskQry.RequestedResourceNo,
                            DayPlanningByJobTaskQry.VendorNo, DayPlanningByJobTaskQry.PlanStatus, DayPlanningByJobTaskQry.WorkOrderNo,
                            DayPlanningByJobTaskQry.Skill, DayPlanningByJobTaskQry.SequenceNo, DayPlanningByJobTaskQry.Assigned));
                end;
            DayPlanningByJobTaskQry.Close();
        end;

        // Pass 2: every Day Planning of the listed resources in the period, whatever Job/Task/Skill.
        foreach ResNo in ResourceNos do begin
            if ResFilter <> '' then
                ResFilter += '|';
            ResFilter += ResNo;
        end;
        for Pass := 1 to 2 do
            if SetDayPlanningPassFilters(DayPlanning, Pass, ResFilter, FromDate, ToDate, '', '') then
                if DayPlanning.FindSet() then
                    repeat
                        JsonObject := CreateDayPlanningJsonObject(DayPlanning);
                        AddInFilterFlag(JsonObject, DayPlanning);
                        JsonArray.Add(JsonObject);
                    until DayPlanning.Next() = 0;

        JsonArray.WriteTo(JsonText);
    end;

    /// <summary>
    /// Returns the distinct resources assigned/requested (per row's Plan Status) across the given
    /// "JobNo|JobTaskNo" keys, filtered to FromDate..ToDate (these only decide which resource rows
    /// are listed - see GetDayPlanningsByJobTaskAsJson for the bars).
    /// </summary>
    procedure GetResourcesByJobTaskAsJson(JobTaskKeys: List of [Text]; FromDate: Date; ToDate: Date) JsonText: Text
    var
        Resource: Record Resource;
        JsonArray: JsonArray;
        JsonObject: JsonObject;
        ResourceNos: List of [Code[20]];
        ResNo: Code[20];
    begin
        if JobTaskKeys.Count() = 0 then
            exit;

        CollectResourceNosByJobTask(JobTaskKeys, FromDate, ToDate, ResourceNos);
        // If no Day Planning assignments found, return empty list (only the - NONE - placeholder).
        // "Show/Hide Resource Panel" button will reload all resources when user wants to see everything.
        if ResourceNos.Count() = 0 then begin
            GetEmptyResourceAsJson(JsonArray);
            JsonArray.WriteTo(JsonText);
            exit;
        end;

        GetEmptyResourceAsJson(JsonArray);
        foreach ResNo in ResourceNos do begin
            if Resource.Get(ResNo) then begin
                JsonObject.Add('key', 'RES-' + Resource."No.");
                JsonObject.Add('label', Resource.Name + ' (' + Resource."No." + ')');
                JsonArray.Add(JsonObject);
                Clear(JsonObject);
            end;
        end;

        JsonArray.WriteTo(JsonText);
    end;

    local procedure CollectResourceNosByJobTask(JobTaskKeys: List of [Text]; FromDate: Date; ToDate: Date; var ResourceNos: List of [Code[20]])
    var
        DayPlanningByJobTaskQry: Query "Day Planning By Job Task";
        JobNoFilterText: Text;
        JobTaskNoFilterText: Text;
        PairSet: List of [Text];
        RowResourceNo: Code[20];
    begin
        if JobTaskKeys.Count() = 0 then
            exit;
        BuildJobTaskKeyFilters(JobTaskKeys, JobNoFilterText, JobTaskNoFilterText, PairSet);
        if (JobNoFilterText = '') or (JobTaskNoFilterText = '') then
            exit;

        DayPlanningByJobTaskQry.SetFilter(JobNoFilter, JobNoFilterText);
        DayPlanningByJobTaskQry.SetFilter(JobTaskNoFilter, JobTaskNoFilterText);
        ApplyPlanDateFilter(DayPlanningByJobTaskQry, FromDate, ToDate);
        if DayPlanningByJobTaskQry.Open() then begin
            while DayPlanningByJobTaskQry.Read() do
                if PairSet.Contains(DayPlanningByJobTaskQry.JobNo + '|' + DayPlanningByJobTaskQry.JobTaskNo) then begin
                    RowResourceNo := DayPlanningByJobTaskQry.AssignedResourceNo;
                    if RowResourceNo = '' then
                        RowResourceNo := DayPlanningByJobTaskQry.RequestedResourceNo;
                    if (RowResourceNo <> '') and (not ResourceNos.Contains(RowResourceNo)) then
                        ResourceNos.Add(RowResourceNo);
                end;
            DayPlanningByJobTaskQry.Close();
        end;
    end;

    /// <summary>
    /// Parses "JobNo|JobTaskNo" key strings into the two AL '|' OR-lists used to filter the
    /// "Day Planning By Job Task" query, plus PairSet - the exact set of requested keys, used by
    /// callers to re-check each returned row (the two OR-lists are independent, so alone they can
    /// over-match a cross combination that was never actually requested).
    /// </summary>
    local procedure BuildJobTaskKeyFilters(JobTaskKeys: List of [Text]; var JobNoFilterText: Text; var JobTaskNoFilterText: Text; var PairSet: List of [Text])
    var
        DistinctJobNos: List of [Text];
        DistinctJobTaskNos: List of [Text];
        KeyText: Text;
        Parts: List of [Text];
        JobNoValue: Code[20];
        JobTaskNoValue: Code[20];
    begin
        foreach KeyText in JobTaskKeys do begin
            Parts := KeyText.Split('|');
            if Parts.Count() = 2 then begin
                JobNoValue := CopyStr(Parts.Get(1), 1, MaxStrLen(JobNoValue));
                JobTaskNoValue := CopyStr(Parts.Get(2), 1, MaxStrLen(JobTaskNoValue));
                if (JobNoValue <> '') and (JobTaskNoValue <> '') then begin
                    PairSet.Add(JobNoValue + '|' + JobTaskNoValue);
                    if not DistinctJobNos.Contains(JobNoValue) then
                        DistinctJobNos.Add(JobNoValue);
                    if not DistinctJobTaskNos.Contains(JobTaskNoValue) then
                        DistinctJobTaskNos.Add(JobTaskNoValue);
                end;
            end;
        end;
        foreach KeyText in DistinctJobNos do begin
            if JobNoFilterText <> '' then
                JobNoFilterText += '|';
            JobNoFilterText += KeyText;
        end;
        foreach KeyText in DistinctJobTaskNos do begin
            if JobTaskNoFilterText <> '' then
                JobTaskNoFilterText += '|';
            JobTaskNoFilterText += KeyText;
        end;
    end;

    local procedure ApplyPlanDateFilter(var DayPlanningByJobTaskQry: Query "Day Planning By Job Task"; FromDate: Date; ToDate: Date)
    begin
        if (FromDate <> 0D) and (ToDate <> 0D) then
            DayPlanningByJobTaskQry.SetRange(PlanDateFilter, FromDate, ToDate)
        else
            if FromDate <> 0D then
                DayPlanningByJobTaskQry.SetFilter(PlanDateFilter, '>=%1', FromDate)
            else
                if ToDate <> 0D then
                    DayPlanningByJobTaskQry.SetFilter(PlanDateFilter, '<=%1', ToDate);
    end;

    procedure GetVendorsAsJson() JsonText: Text
    var
        Vendor: Record Vendor;
        JsonArray: JsonArray;
        JsonObject: JsonObject;
    begin
        GetEmptyVendorAsJson(JsonArray);
        if Vendor.FindSet() then
            repeat
                JsonObject.Add('key', 'VEN-' + Vendor."No.");
                JsonObject.Add('label', Vendor.Name + ' (Vendor ' + Vendor."No." + ')');
                JsonArray.Add(JsonObject);
                Clear(JsonObject);
            until Vendor.Next() = 0;

        JsonArray.WriteTo(JsonText);
    end;

    procedure GetResourcesAndVendorsAsJson() JsonText: Text
    var
        Resource: Record Resource;
        Vendor: Record Vendor;
        JsonArray: JsonArray;
        JsonObject: JsonObject;
    begin
        GetEmptyResourceAsJson(JsonArray);
        // Add all resources
        if Resource.FindSet() then
            repeat
                JsonObject.Add('key', 'RES-' + Resource."No.");
                JsonObject.Add('label', Resource.Name + ' (' + Resource."No." + ')');
                JsonArray.Add(JsonObject);
                Clear(JsonObject);
            until Resource.Next() = 0;
        GetEmptyVendorAsJson(JsonArray);
        // Add all vendors
        if Vendor.FindSet() then
            repeat
                JsonObject.Add('key', 'VEN-' + Vendor."No.");
                JsonObject.Add('label', Vendor.Name + ' (Vendor ' + Vendor."No." + ')');
                JsonArray.Add(JsonObject);
                Clear(JsonObject);
            until Vendor.Next() = 0;

        JsonArray.WriteTo(JsonText);
    end;

    procedure GetEmptyResourceAsJson(var JsonArray: JsonArray)
    var
        Resource: Record Resource;
        Vendor: Record Vendor;
        JsonObject: JsonObject;
    begin
        // Add all resources
        JsonObject.Add('key', 'RES-' + '');
        JsonObject.Add('label', ' - NONE - ');
        JsonArray.Add(JsonObject);
    end;

    procedure GetEmptyVendorAsJson(var JsonArray: JsonArray)
    var
        Resource: Record Resource;
        Vendor: Record Vendor;
        JsonObject: JsonObject;
    begin
        // Add all vendors
        JsonObject.Add('key', 'VEN-' + '');
        JsonObject.Add('label', ' (Vendor - - ) ');
        JsonArray.Add(JsonObject);
    end;

    procedure GetDayPlanningsAsJson(StartData: date) JsonText: Text
    var
        DayPlanning: Record "Day Planning";
        JsonArray: JsonArray;
        JsonObject: JsonObject;
    begin
        exit(GetDayPlanningsAsJson(StartData, '', ''));
    end;

    procedure GetDayPlanningsAsJson(AnchorDate: date; JobNo: Text) JsonText: Text
    var
        DayPlanning: Record "Day Planning";
        JsonArray: JsonArray;
        JsonObject: JsonObject;
    begin
        exit(GetDayPlanningsAsJson(AnchorDate, JobNo, ''));
    end;

    procedure GetDayPlanningsAsJson(AnchorDate: date; JobNo: Text; JobTaskNo: Text) JsonText: Text
    var
        HasMore: Boolean;
        NextCursor: Text;
    begin
        exit(GetDayPlanningsAsJson(AnchorDate, JobNo, JobTaskNo, '', 2147483647, HasMore, NextCursor));
    end;

    /// <summary>
    /// Paged/chunked variant of the 3-arg GetDayPlanningsAsJson, used by
    /// codeunit 50713 "Gantt BG Resource Panel Data"'s 'Default' mode to break one large Day
    /// Planning transfer into many small ones (~1000 records each) delivered via repeated
    /// background tasks, so a slow/unstable connection degrades to "data arrives progressively"
    /// instead of "nothing shows until one giant round trip finally completes or times out".
    ///
    /// The Job/Job Task/Skill filters only decide which resource rows are listed; the bars are ALL
    /// Day Plannings of those resources in the period (passes 1..6 of SetDayPlanningPassFilters,
    /// treated as ONE continuous sequence for paging). The '- NONE -' row (no resource) stays
    /// Job/Job Task/Skill filtered. HasMore is true when a further candidate record exists beyond
    /// this page.
    ///
    /// Paging is keyset-based (Cursor/NextCursor = last emitted primary key + pass), so each chunk
    /// resumes where the previous one ended instead of re-scanning from the start.
    /// </summary>
    procedure GetDayPlanningsAsJson(AnchorDate: date; JobNo: Text; JobTaskNo: Text; Cursor: Text; PageSize: Integer; var HasMore: Boolean; var NextCursor: Text) JsonText: Text
    var
        GanttSetup: Record "Gantt Chart Setup";
        DayPlanning: Record "Day Planning";
        JobTask: Record "Job Task";
        UsedResources: Dictionary of [Code[20], Boolean];
        StartDate: Date;
        EndDate: Date;
        FromDate: Date;
        ToDate: Date;
        JsonArray: JsonArray;
        JsonObject: JsonObject;
        Parts: List of [Text];
        ResFilter: Text;
        Pass: Integer;
        StartPass: Integer;
        Found: Boolean;
        Include: Boolean;
        Emitted: Integer;
    begin
        // Keyset paging: Cursor = '<pass>|<Job No.>|<Job Task No.>|<Day Line No.>' of the last
        // record emitted by the previous chunk ('' = start). Each chunk resumes right after that
        // primary key (Find('>') honours the filters), so no rows are re-scanned per chunk.
        StartPass := 1;
        if Cursor <> '' then begin
            Parts := Cursor.Split('|');
            Evaluate(StartPass, Parts.Get(1));
        end;
        NextCursor := '';
        HasMore := false;
        InitInFilter(JobNo, JobTaskNo);
        GanttSetup.Get(UserId);
        GetDateRange(GanttSetup, AnchorDate, StartDate, EndDate);
        if AnchorDate <> 0D then begin
            FromDate := StartDate;
            ToDate := EndDate;
        end;
        CollectUsedResources(AnchorDate, JobNo, JobTaskNo, UsedResources);
        ResFilter := BuildResourceFilter(UsedResources);

        for Pass := StartPass to 6 do begin
            if SetDayPlanningPassFilters(DayPlanning, Pass, ResFilter, FromDate, ToDate, JobNo, JobTaskNo) then begin
                Found := PositionAfterCursor(DayPlanning, Cursor, Parts, Pass);
                while Found do begin
                    Include := true;
                    if Pass >= 4 then
                        // Request day plannings with blank Plan Date: shown at the Job Task's Placeholder Date when in range
                        Include := JobTask.Get(DayPlanning."Job No.", DayPlanning."Job Task No.") and
                                   (JobTask."Placeholder Date" >= StartDate) and (JobTask."Placeholder Date" <= EndDate);
                    if Include then begin
                        if Emitted >= PageSize then begin
                            HasMore := true;
                            JsonArray.WriteTo(JsonText);
                            exit;
                        end;
                        if Pass <= 3 then
                            JsonObject := CreateDayPlanningJsonObject(DayPlanning)
                        else
                            JsonObject := CreateDayPlanningJsonObjectRequest(DayPlanning, JobTask."Placeholder Date");
                        AddInFilterFlag(JsonObject, DayPlanning);
                        JsonArray.Add(JsonObject);
                        Emitted += 1;
                        NextCursor := Format(Pass) + '|' + DayPlanning."Job No." + '|' + DayPlanning."Job Task No." + '|' + Format(DayPlanning."Day Line No.");
                    end;
                    Found := DayPlanning.Next() <> 0;
                end;
            end;
            Cursor := ''; // pass exhausted - next pass starts from its beginning
        end;

        JsonArray.WriteTo(JsonText);
    end;

    /// <summary>
    /// Incremental counterpart of GetDayPlanningsAsJson for the unfiltered resource panel: returns
    /// only the Day Plannings in the same scope that were inserted/modified after Since, plus the
    /// Resource entries they reference. Returns false when the change can't be expressed as
    /// inserts/modifies only (a delete, or a record moved in/out of the period/scope - detected by
    /// the count not adding up: BeforeCount + created = AfterCount), so the caller reloads fully.
    /// </summary>
    procedure GetChangedDayPlanningsAsJson(AnchorDate: Date; JobNo: Text; JobTaskNo: Text; Since: DateTime; BeforeCount: Integer; AfterCount: Integer; var ChangedJson: Text; var ResourcesJson: Text; var CapacityJson: Text): Boolean
    var
        GanttSetup: Record "Gantt Chart Setup";
        DayPlanning: Record "Day Planning";
        JobTask: Record "Job Task";
        Resource: Record Resource;
        StartDate: Date;
        EndDate: Date;
        ChangedArray: JsonArray;
        ResourcesArray: JsonArray;
        JsonObject: JsonObject;
        ResourceNos: List of [Code[20]];
        ResourceNo: Code[20];
        UsedResources: Dictionary of [Code[20], Boolean];
        ResFilter: Text;
        FromDate: Date;
        ToDate: Date;
        Created: Integer;
        Pass: Integer;
        Include: Boolean;
    begin
        GanttSetup.Get(UserId);
        GetDateRange(GanttSetup, AnchorDate, StartDate, EndDate);
        if AnchorDate <> 0D then begin
            FromDate := StartDate;
            ToDate := EndDate;
        end;
        InitInFilter(JobNo, JobTaskNo);
        CollectUsedResources(AnchorDate, JobNo, JobTaskNo, UsedResources);
        ResFilter := BuildResourceFilter(UsedResources);
        for Pass := 1 to 6 do
            if SetDayPlanningPassFilters(DayPlanning, Pass, ResFilter, FromDate, ToDate, JobNo, JobTaskNo) then begin
                DayPlanning.SetFilter(SystemModifiedAt, '>%1', Since);
                if DayPlanning.FindSet() then
                    repeat
                        Include := true;
                        if Pass >= 4 then
                            Include := JobTask.Get(DayPlanning."Job No.", DayPlanning."Job Task No.") and
                                       (JobTask."Placeholder Date" >= StartDate) and (JobTask."Placeholder Date" <= EndDate);
                        if Include then begin
                            if DayPlanning.SystemCreatedAt > Since then
                                Created += 1;
                            if Pass <= 3 then
                                JsonObject := CreateDayPlanningJsonObject(DayPlanning)
                            else
                                JsonObject := CreateDayPlanningJsonObjectRequest(DayPlanning, JobTask."Placeholder Date");
                            AddInFilterFlag(JsonObject, DayPlanning);
                            ChangedArray.Add(JsonObject);
                            ResourceNo := DayPlanning."Assigned Resource No.";
                            if ResourceNo = '' then
                                ResourceNo := DayPlanning."Requested Resource No.";
                            if (ResourceNo <> '') and not ResourceNos.Contains(ResourceNo) then
                                ResourceNos.Add(ResourceNo);
                        end;
                    until DayPlanning.Next() = 0;
            end;
        if BeforeCount + Created <> AfterCount then
            exit(false);
        foreach ResourceNo in ResourceNos do
            if Resource.Get(ResourceNo) then begin
                Clear(JsonObject);
                JsonObject.Add('key', 'RES-' + Resource."No.");
                JsonObject.Add('label', Resource.Name + ' (' + Resource."No." + ')');
                ResourcesArray.Add(JsonObject);
            end;

        ResFilter := '';
        foreach ResourceNo in ResourceNos do begin
            if ResFilter <> '' then
                ResFilter += '|';
            ResFilter += ResourceNo;
        end;
        CapacityJson := BuildCapacityJson(ResFilter, FromDate, ToDate); // capacity of the (possibly new) resources in the changed rows
        ChangedArray.WriteTo(ChangedJson);
        ResourcesArray.WriteTo(ResourcesJson);
        exit(true);
    end;

    // Positions DayPlanning on the first record (under its current filters) after the cursor's key
    // when the cursor belongs to this pass, otherwise on the first record.
    local procedure PositionAfterCursor(var DayPlanning: Record "Day Planning"; Cursor: Text; Parts: List of [Text]; ForPass: Integer): Boolean
    var
        CursorPass: Integer;
        LineNo: Integer;
    begin
        if Cursor <> '' then begin
            Evaluate(CursorPass, Parts.Get(1));
            if CursorPass = ForPass then begin
                DayPlanning."Job No." := CopyStr(Parts.Get(2), 1, MaxStrLen(DayPlanning."Job No."));
                DayPlanning."Job Task No." := CopyStr(Parts.Get(3), 1, MaxStrLen(DayPlanning."Job Task No."));
                Evaluate(LineNo, Parts.Get(4));
                DayPlanning."Day Line No." := LineNo;
                exit(DayPlanning.Find('>'));
            end;
        end;
        exit(DayPlanning.Find('-'));
    end;

    local procedure CreateDayPlanningJsonObject(DayPlanning: Record "Day Planning") JsonObject: JsonObject
    begin
        exit(BuildDayPlanningJsonObject(
            DayPlanning.SystemId, DayPlanning."Job No.", DayPlanning."Job Task No.", DayPlanning."Plan Date",
            DayPlanning."Day Line No.", DayPlanning."Start Time Assigned", DayPlanning."End Time Assigned",
            DayPlanning."Start Time Requested", DayPlanning."End Time Requested", DayPlanning."Assigned Hours",
            DayPlanning."Requested Hours", DayPlanning."Idle Minutes Assigned", DayPlanning."Idle Minutes Requested",
            DayPlanning."Assigned Resource No.", DayPlanning."Requested Resource No.", DayPlanning."Vendor No.",
            DayPlanning."Plan Status", DayPlanning."Order Intake No.", DayPlanning."Skill", DayPlanning."Sequence No.",
            DayPlanning.Assigned));
    end;

    /// <summary>
    /// Shared JSON-shape builder behind CreateDayPlanningJsonObject (Record-based, used by the
    /// existing synchronous GetDayPlanningsAsJson) and GetDayPlanningsByJobTaskAsJson's Query-based
    /// path below - takes raw field values instead of a Record so it works identically whether the
    /// caller is iterating a "Day Planning" Record or a "Day Planning By Job Task" Query cursor.
    /// Field set/JSON keys are unchanged from the original Record-only implementation - this is a
    /// perf rewrite of how rows are fetched, not a change to the wire format wrapper.js depends on.
    /// </summary>
    local procedure BuildDayPlanningJsonObject(
        SystemIdValue: Guid;
        JobNoValue: Code[20];
        JobTaskNoValue: Code[20];
        PlanDateValue: Date;
        DayLineNoValue: Integer;
        StartTimeAssignedValue: Time;
        EndTimeAssignedValue: Time;
        StartTimeRequestedValue: Time;
        EndTimeRequestedValue: Time;
        AssignedHoursValue: Decimal;
        RequestedHoursValue: Decimal;
        NonWorkingMinutesAssignedValue: Integer;
        NonWorkingMinutesRequestedValue: Integer;
        AssignedResourceNoValue: Code[20];
        RequestedResourceNoValue: Code[20];
        VendorNoValue: Code[20];
        PlanStatusValue: Enum "Plan Status";
        WorkOrderNoValue: Code[20];
        SkillValue: Code[20];
        SequenceNoValue: Integer;
        AssignedValue: Boolean) JsonObject: JsonObject
    var
        WorkDateText: Text;
        ResourceId: Text;
        PlanStatusText: Text;
    begin
        // SystemId as unique ID
        JsonObject.Add('id', Format(SystemIdValue));
        JsonObject.Add('task', Format(JobNoValue) + '-' + Format(JobTaskNoValue));
        // Day Planning identifiers
        JsonObject.Add('dayNo', PlanDateValue);
        JsonObject.Add('dayLineNo', DayLineNoValue);
        JsonObject.Add('jobNo', JobNoValue);
        JsonObject.Add('jobTaskNo', JobTaskNoValue);

        // Date and time information
        if PlanDateValue <> 0D then
            WorkDateText := FormatDate(PlanDateValue)
        else
            WorkDateText := '';
        JsonObject.Add('work_date', WorkDateText);
        JsonObject.Add('placeholder_date', '');

        JsonObject.Add('start_time', FormatTime(StartTimeAssignedValue));
        JsonObject.Add('end_time', FormatTime(EndTimeAssignedValue));
        if AssignedHoursValue <> 0 then
            JsonObject.Add('hours', AssignedHoursValue)
        else
            JsonObject.Add('hours', RequestedHoursValue);

        // Requested vs Assigned detail, both sides, for the resource-marker hover tooltip's
        // "Requested"/"Assigned" column groups (see InstallResourceMarkerCustomTooltipsForDayPlannings
        // in wrapper.js) - unlike 'start_time'/'end_time'/'hours' above (Assigned-only, kept for
        // other existing JS callers), these always carry both sides regardless of Plan Status.
        JsonObject.Add('requested_start_time', FormatTime(StartTimeRequestedValue));
        JsonObject.Add('requested_end_time', FormatTime(EndTimeRequestedValue));
        JsonObject.Add('requested_idle_minutes', NonWorkingMinutesRequestedValue);
        JsonObject.Add('requested_hours', RequestedHoursValue);
        JsonObject.Add('assigned_start_time', FormatTime(StartTimeAssignedValue));
        JsonObject.Add('assigned_end_time', FormatTime(EndTimeAssignedValue));
        JsonObject.Add('assigned_idle_minutes', NonWorkingMinutesAssignedValue);
        JsonObject.Add('assigned_hours', AssignedHoursValue);
        JsonObject.Add('assigned', AssignedValue);
        JsonObject.Add('assigned_resource_no', AssignedResourceNoValue); // blank or not assigned = grey marker, whatever the Plan Status
        JsonObject.Add('requested_resource_name', GetResourceName(RequestedResourceNoValue));
        JsonObject.Add('assigned_resource_name', GetResourceName(AssignedResourceNoValue));

        // Resource/Vendor information
        ResourceId := GetResourceId(AssignedResourceNoValue, RequestedResourceNoValue);
        JsonObject.Add('resource_id', ResourceId);

        JsonObject.Add('type', 'Resource');
        if VendorNoValue <> '' then
            JsonObject.Add('vendorNo', VendorNoValue)
        else
            JsonObject.Add('vendorNo', 'null');

        // Plan status
        case PlanStatusValue of
            PlanStatusValue::"In Request":
                PlanStatusText := 'Request';
            PlanStatusValue::"In Progress":
                PlanStatusText := 'Assigned';
            PlanStatusValue::Rejected:
                PlanStatusText := 'Rejected';
            PlanStatusValue::Accepted:
                PlanStatusText := 'Accepted';
            else
                PlanStatusText := '';
        end;
        JsonObject.Add('plan_status', PlanStatusText);
        JsonObject.Add('work_order_no', WorkOrderNoValue);
        JsonObject.Add('skill', SkillValue);
        JsonObject.Add('sequence_no', SequenceNoValue);
    end;

    local procedure CreateDayPlanningJsonObjectRequest(DayPlanning: Record "Day Planning"; PlaceholderDate: Date) JsonObject: JsonObject
    var
        StartTimeText: Text;
        EndTimeText: Text;
        ResourceId: Text;
    begin
        // Use SystemId as ID (no Task Date so no collision with normal records)
        JsonObject.Add('id', Format(DayPlanning.SystemId));
        JsonObject.Add('task', Format(DayPlanning."Job No.") + '-' + Format(DayPlanning."Job Task No."));
        JsonObject.Add('dayNo', DayPlanning."Plan Date");
        JsonObject.Add('dayLineNo', DayPlanning."Day Line No.");
        JsonObject.Add('jobNo', DayPlanning."Job No.");
        JsonObject.Add('jobTaskNo', DayPlanning."Job Task No.");

        // Use Work Order Placeholder Date as display date
        JsonObject.Add('work_date', FormatDate(PlaceholderDate));
        JsonObject.Add('placeholder_date', FormatDate(PlaceholderDate));

        StartTimeText := FormatTime(DayPlanning."Start Time Assigned");
        JsonObject.Add('start_time', StartTimeText);

        EndTimeText := FormatTime(DayPlanning."End Time Assigned");
        JsonObject.Add('end_time', EndTimeText);
        if DayPlanning."Assigned Hours" <> 0 then
            JsonObject.Add('hours', DayPlanning."Assigned Hours")
        else
            JsonObject.Add('hours', DayPlanning."Requested Hours");

        JsonObject.Add('requested_start_time', FormatTime(DayPlanning."Start Time Requested"));
        JsonObject.Add('requested_end_time', FormatTime(DayPlanning."End Time Requested"));
        JsonObject.Add('requested_idle_minutes', DayPlanning."Idle Minutes Requested");
        JsonObject.Add('requested_hours', DayPlanning."Requested Hours");
        JsonObject.Add('assigned_start_time', FormatTime(DayPlanning."Start Time Assigned"));
        JsonObject.Add('assigned_end_time', FormatTime(DayPlanning."End Time Assigned"));
        JsonObject.Add('assigned_idle_minutes', DayPlanning."Idle Minutes Assigned");
        JsonObject.Add('assigned_hours', DayPlanning."Assigned Hours");
        JsonObject.Add('assigned', DayPlanning.Assigned);
        JsonObject.Add('assigned_resource_no', DayPlanning."Assigned Resource No.");
        JsonObject.Add('requested_resource_name', GetResourceName(DayPlanning."Requested Resource No."));
        JsonObject.Add('assigned_resource_name', GetResourceName(DayPlanning."Assigned Resource No."));

        ResourceId := GetResourceId(DayPlanning."Assigned Resource No.", DayPlanning."Requested Resource No.");
        JsonObject.Add('resource_id', ResourceId);

        JsonObject.Add('type', 'Resource');
        if DayPlanning."Vendor No." <> '' then
            JsonObject.Add('vendorNo', DayPlanning."Vendor No.")
        else
            JsonObject.Add('vendorNo', 'null');

        JsonObject.Add('plan_status', 'Request');
        JsonObject.Add('work_order_no', DayPlanning."Order Intake No.");
        JsonObject.Add('skill', DayPlanning."Skill");
        JsonObject.Add('sequence_no', DayPlanning."Sequence No.");
    end;

    local procedure FormatTime(InputTime: Time) FormattedTime: Text
    begin
        if InputTime = 0T then
            exit('');
        FormattedTime := DelChr(Format(InputTime, 0, '<Hours24,2>:<Minutes,2>:<Seconds,2>'), '<>', '');
    end;

    // Name for the marker tooltip (No. when the name is blank), read once per resource.
    local procedure GetResourceName(ResourceNo: Code[20]): Text
    var
        Resource: Record Resource;
    begin
        if ResourceNo = '' then
            exit('');
        if not ResourceNameCache.ContainsKey(ResourceNo) then begin
            Resource.SetLoadFields(Name);
            if Resource.Get(ResourceNo) and (Resource.Name <> '') then
                ResourceNameCache.Add(ResourceNo, Resource.Name)
            else
                ResourceNameCache.Add(ResourceNo, ResourceNo);
        end;
        exit(ResourceNameCache.Get(ResourceNo));
    end;

    local procedure GetResourceId(AssignedResourceNo: Code[20]; RequestedResourceNo: Code[20]) ResourceId: Text
    begin
        if AssignedResourceNo <> '' then
            ResourceId := 'RES-' + AssignedResourceNo
        else
            if RequestedResourceNo <> '' then
                ResourceId := 'RES-' + RequestedResourceNo
            else
                ResourceId := 'RES-'; //UNASSIGNED
    end;

    local procedure GetDayPlanningTypeText(DayPlanningType: Enum "Job Planning Line Type") TypeText: Text
    begin
        case DayPlanningType of
            DayPlanningType::Resource:
                TypeText := 'Resource';
            DayPlanningType::Item:
                TypeText := 'Item';
            DayPlanningType::"G/L Account":
                TypeText := 'G/L Account';
            DayPlanningType::Text:
                TypeText := 'Text';
            else
                TypeText := '';
        end;
    end;

    /// <summary>
    /// Returns non-working days from the Base Calendar configured in "Daily Optimizer Setup"
    /// as a JSON array: [{ "date": "YYYY-MM-DD", "description": "...", "type": "holiday" }, ...]
    /// Uses the standard Calendar Management codeunit which handles one-off, annual recurring,
    /// and weekly recurring entries automatically.
    /// Weekend days (Sat/Sun) are excluded — they are already shaded by the JS side.
    /// </summary>
    procedure GetHolidaysAsJson(StartDate: Date; EndDate: Date) JsonText: Text
    var
        DailyOptimizerSetup: Record "Daily Optimizer Setup";
        BaseCalendar: Record "Base Calendar";
        CalendarMgt: Codeunit "Calendar Management";
        CustomizedCalendarChange: Record "Customized Calendar Change";
        JsonArray: JsonArray;
        JsonObject: JsonObject;
        CurrentDate: Date;
    begin
        if not DailyOptimizerSetup.FindFirst() then begin
            JsonArray.WriteTo(JsonText);
            exit;
        end;
        if DailyOptimizerSetup."Base Calendar" = '' then begin
            JsonArray.WriteTo(JsonText);
            exit;
        end;
        if not BaseCalendar.Get(DailyOptimizerSetup."Base Calendar") then begin
            JsonArray.WriteTo(JsonText);
            exit;
        end;

        // SetSource loads all Base Calendar Change entries into the codeunit cache once.
        // IsNonworkingDay then reuses the cache for every date — no repeated DB reads.
        CalendarMgt.SetSource(BaseCalendar, CustomizedCalendarChange);

        CurrentDate := StartDate;
        while CurrentDate <= EndDate do begin
            if CalendarMgt.IsNonworkingDay(CurrentDate, CustomizedCalendarChange) then
                // Skip Sat (6) / Sun (7) — the Gantt JS already shades weekends.
                // Only emit Mon–Fri non-working days (public holidays, day-off entries).
                if not (Date2DWY(CurrentDate, 1) in [6, 7]) then begin
                    Clear(JsonObject);
                    JsonObject.Add('date', FormatDate(CurrentDate));
                    JsonObject.Add('description', CustomizedCalendarChange.Description);
                    JsonObject.Add('type', 'holiday');
                    JsonArray.Add(JsonObject);
                end;
            CurrentDate := CalcDate('<+1D>', CurrentDate);
        end;

        JsonArray.WriteTo(JsonText);
    end;

    procedure DownloadJsonTextData(pJsonText: Text; FileName: Text)
    var
        tempblob: Codeunit "Temp Blob";
        instream: InStream;
        outstream: OutStream;
        va: variant;
    begin
        if pJsonText <> '' then begin
            // Download the JSON to a file for inspection
            tempblob.CreateOutStream(outstream);
            outstream.WriteText(pJsonText);
            tempblob.CreateInStream(instream);
            va := FileName;
            DownloadFromStream(instream, FileName, '', 'application/json', va);
        end;
    end;

}


