page 50706 "Resource Scheduler - TimeLine"
{
    PageType = List;
    ApplicationArea = All;
    UsageCategory = Tasks;
    Caption = 'Resource Scheduler';

    layout
    {
        area(content)
        {
            usercontrol(DhxScheduler; DHXResourceCapacityScheduleAddin)
            {
                ApplicationArea = All;

                #region Init and Load Data on Control Ready

                trigger ControlReady()
                var
                    ResSchedSetup: Record "Resource Scheduler Setup";
                    DailyOptimizerSetup: Record "Daily Optimizer Setup";
                    SkillCapacityAnalysisMgt: Codeunit "Skill Capacity Analysis Mgt.";
                    VisualDefaultSettings: Codeunit "Visual Default Settings";
                    TreeJsonTxt: Text;
                    ColorsJsonTxt: Text;
                    AssignedColorHex: Text;
                    CapacityColorHex: Text;
                    ExternalBorderColorHex: Text;
                    CapacityBorderColorHex: Text;
                    BarFontColorHex: Text;
                    HasSetup: Boolean;
                    Window: Dialog;
                    LoadingLbl: Label 'Loading Capacity data...\n#1######################';
                begin
                    if GuiAllowed() then
                        Window.Open(LoadingLbl);

                    if AnchorDate = 0D then
                        AnchorDate := Today(); // SetAnchorDate may preset it
                    DHXDataHandler.GetWeekPeriodDates(AnchorDate, AnchorDate, DummyEndDate);
                    if IsResourceGroupMode() then
                        TreeJsonTxt := DHXDataHandler.ResGroupResScheduler_BuildTreeJson(GetDataResourceFilter(), SkillFilter)
                    else
                        TreeJsonTxt := DHXDataHandler.SkillResScheduler_BuildTreeJson(GetDataResourceFilter(), SkillFilter, AnchorDate, DummyEndDate);

                    HasSetup := ResSchedSetup.Get(UserId);
                    if HasSetup and (ResSchedSetup."Timeline Hour Step" > 0) then
                        CurrPage.DhxScheduler.SetTimelineHourStep(ResSchedSetup."Timeline Hour Step");
                    if HasSetup and (ResSchedSetup."Timeline End Hour" > 0) then
                        CurrPage.DhxScheduler.SetTimelineHourRange(ResSchedSetup."Timeline Start Hour", ResSchedSetup."Timeline End Hour");

                    if GuiAllowed() then
                        Window.Update(1, 'Rendering...');
                    CurrPage.DhxScheduler.Init(TreeJsonTxt, AnchorDate);
                    // Envelope/Assigned/Height/Capacity colors now come from the company-wide
                    // "Daily Optimizer Setup" singleton (table 50605), not the per-user "Resource
                    // Scheduler Setup" - the old flat "Requested Color" field is gone entirely
                    // (requested segments are now colored per-skill - see codeunit "DHX Data
                    // Handler"'s ResolveRequestedColor, wired into each event's own
                    // "requested_color" JSON field, CSS "--dp-color-requested" is the fallback
                    // default). "Capacity Border Color" is back as a real setup field (table
                    // 50605 field 67) and is now sent as "capacityBorder" below - wrapper.js
                    // already supported this key (it just had nothing feeding it before), applying
                    // it to the "--cap-color-border" CSS variable that the Capacity event's border
                    // already reads.
                    // Boolean-context Get() - a bare "DailyOptimizerSetup.Get();" statement
                    // throws a runtime error if the singleton row doesn't exist yet (it's only
                    // ever created lazily, the first time someone opens page 50654's OnOpenPage -
                    // there's no install-time seeding), unlike this same call used in an "if"
                    // condition, which just leaves DailyOptimizerSetup blank/Init()'d on a miss -
                    // exactly what's wanted here since every field read below already tolerates
                    // blank (SetBarColors' per-key guards, GetCapacitySegmentColors' own fallback).
                    if DailyOptimizerSetup.Get() then;
                    // Assigned/Capacity colors are resolved via GetCapacitySegmentColors (one
                    // call resolves both) so this page always matches the Daily/Weekly bar-chart
                    // tiles' defaults (#548235/#2E75B6), instead of silently falling back to
                    // wrapper.js's own (previously mismatched) CSS defaults whenever "Daily
                    // Optimizer Setup" is entirely blank. SetBarColors is now always called
                    // unconditionally - every property write inside it is individually guarded
                    // against blank values, so sending blanks for Envelope/EnvelopeBorder/Heights
                    // when the setup record doesn't exist is a safe no-op per key.
                    SkillCapacityAnalysisMgt.GetCapacitySegmentColors(AssignedColorHex, CapacityColorHex, ExternalBorderColorHex);
                    CapacityBorderColorHex := SkillCapacityAnalysisMgt.GetCapacityBorderColor();
                    // "fontColor"/BarFontColorHex below feeds ONLY the Capacity event's own
                    // ".event-capacity" colour rule (wrapper.js's "--bar-font-color") - it is
                    // this page's one genuinely skill-less bar. Day Planning bars are always
                    // skill-bearing here and get their own per-skill text/border colour via
                    // SetSkillFontBorderColors below instead (wrapper.js's "--dp-bar-font-color"/
                    // "pts-skill-<token>" rules), never via GetBarFontColor().
                    BarFontColorHex := SkillCapacityAnalysisMgt.GetBarFontColor();
                    // Hover/tooltip popup colours (dhtmlXTooltip + the filter-icon hover popup) -
                    // from codeunit 50609 directly (not via SkillCapacityAnalysisMgt/50662's
                    // forwarding wrappers, which don't cover these two getters) - see wrapper.js's
                    // SetBarColors for how these are applied.
                    ColorsJsonTxt := StrSubstNo('{"envelope":"%1","envelopeBorder":"%2","assigned":"%3","assignedHeight":%4,"requestedHeight":%5,"capacity":"%6","capacityBorder":"%7","fontColor":"%8","tooltipBg":"%9","tooltipFont":"%10","capacityFontColor":"%11"}',
                        DailyOptimizerSetup."Envelope Color",
                        DailyOptimizerSetup."Envelope Border Color",
                        AssignedColorHex,
                        DailyOptimizerSetup."Assigned High (%)",
                        DailyOptimizerSetup."Requested High (%)",
                        CapacityColorHex,
                        CapacityBorderColorHex,
                        BarFontColorHex,
                        VisualDefaultSettings.GetTooltipBackgroundColor(),
                        VisualDefaultSettings.GetTooltipFontColor(),
                        VisualDefaultSettings.GetCapacityFontColor());
                    CurrPage.DhxScheduler.SetBarColors(ColorsJsonTxt);
                    CurrPage.DhxScheduler.SetTooltipDelay(VisualDefaultSettings.GetTooltipDelayMs());
                    CurrPage.DhxScheduler.SetSkillFontBorderColors(DHXDataHandler.BuildSkillFontBorderColorsJson());
                    PushResourceFilterInfo();
                    PushDayOffInfo();
                    CurrPage.Update(false);

                    if GuiAllowed() then
                        Window.Close();
                end;

                trigger OnAfterInit()
                var
                    startDate: Date;
                    endDate: Date;
                    CapacityJsonTxt: Text;
                    EventsJsonTxt: Text;
                begin
                    DHXDataHandler.GetWeekPeriodDates(AnchorDate, startDate, endDate);
                    if IsResourceGroupMode() then begin
                        CapacityJsonTxt := DHXDataHandler.ResGroupResScheduler_BuildCapacityJson(GetDataResourceFilter(), SkillFilter, startDate, endDate);
                        EventsJsonTxt := DHXDataHandler.ResGroupResScheduler_BuildDayPlanningJson(GetDataResourceFilter(), SkillFilter, JobFilter, JobTaskFilter, startDate, endDate);
                    end else begin
                        CapacityJsonTxt := DHXDataHandler.SkillResScheduler_BuildCapacityJson(GetDataResourceFilter(), SkillFilter, startDate, endDate);
                        EventsJsonTxt := DHXDataHandler.SkillResScheduler_BuildDayPlanningJson(GetDataResourceFilter(), SkillFilter, JobFilter, JobTaskFilter, startDate, endDate);
                    end;
                    CurrPage.DhxScheduler.LoadCapacity(CapacityJsonTxt);
                    CurrPage.DhxScheduler.LoadData(EventsJsonTxt);
                    // After the events are loaded: the add-in decides "empty" from them
                    if HideNoEventResourcesFlag then
                        CurrPage.DhxScheduler.SetHideNoEventResources(true);
                end;

                #endregion Init and Load Data on Control Ready

                #region Section double click / Event double click

                trigger OnSectionDblClick(sectionId: Text; label: Text; viewdate: Text)
                begin
                    // Skill (folder) rows have key "SKILL|..." and Resource Group (folder) rows
                    // have key "GROUP|..." - only Resource leaf rows (composite "<Resource No.>|
                    // <Skill Code>" or "<Resource No.>|<Resource Group No.>") open the Resource
                    // Card; a folder row double-click is a no-op. Extract the plain Resource No.
                    // before lookup.
                    if not (sectionId.StartsWith('SKILL|') or sectionId.StartsWith('GROUP|')) then
                        DHXDataHandler.SkillResScheduler_OpenResourceCard(DHXDataHandler.SkillResScheduler_ExtractResourceNo(sectionId));
                end;

                trigger OnEventDblClick(eventId: Text; eventData: Text)
                begin
                    if eventId.StartsWith('CAP|') then
                        DHXDataHandler.SkillResScheduler_OpenCapacityByEventId(eventId)
                    else
                        DHXDataHandler.SkillResScheduler_OpenDayPlanningByEventId(eventId);
                end;

                trigger OnSectionHover(sectionId: Text)
                var
                    startDate: Date;
                    endDate: Date;
                begin
                    // Resource leaf rows only (wrapper.js already skips SKILL|/GROUP| folder rows).
                    DHXDataHandler.GetWeekPeriodDates(AnchorDate, startDate, endDate);
                    CurrPage.DhxScheduler.SetSectionStats(sectionId,
                        DHXDataHandler.ResScheduler_BuildSectionStatsJson(sectionId, IsResourceGroupMode(), JobFilter, JobTaskFilter, startDate, endDate));
                end;

                #endregion Section double click / Event double click

                #region Timeline Navigate

                trigger OnTimelineNavigate(NavigateJson: Text)
                var
                    TreeJsonTxt: Text;
                    CapacityJsonTxt: Text;
                    EventsJsonTxt: Text;
                    startDate: Date;
                    endDate: Date;
                    Window: Dialog;
                    LoadingLbl: Label 'Loading Capacity data...\n#1######################';
                begin
                    if GuiAllowed() then
                        Window.Open(LoadingLbl);

                    DHXDataHandler.GetStartEndDatesFromTimeLineJSon(NavigateJson, startDate, endDate);
                    if startDate <> 0D then begin
                        AnchorDate := startDate;
                        if IsResourceGroupMode() then begin
                            TreeJsonTxt := DHXDataHandler.ResGroupResScheduler_BuildTreeJson(GetDataResourceFilter(), SkillFilter);
                            CapacityJsonTxt := DHXDataHandler.ResGroupResScheduler_BuildCapacityJson(GetDataResourceFilter(), SkillFilter, startDate, endDate);
                            EventsJsonTxt := DHXDataHandler.ResGroupResScheduler_BuildDayPlanningJson(GetDataResourceFilter(), SkillFilter, JobFilter, JobTaskFilter, startDate, endDate);
                        end else begin
                            TreeJsonTxt := DHXDataHandler.SkillResScheduler_BuildTreeJson(GetDataResourceFilter(), SkillFilter, startDate, endDate);
                            CapacityJsonTxt := DHXDataHandler.SkillResScheduler_BuildCapacityJson(GetDataResourceFilter(), SkillFilter, startDate, endDate);
                            EventsJsonTxt := DHXDataHandler.SkillResScheduler_BuildDayPlanningJson(GetDataResourceFilter(), SkillFilter, JobFilter, JobTaskFilter, startDate, endDate);
                        end;

                        if GuiAllowed() then
                            Window.Update(1, 'Rendering...');
                        CurrPage.DhxScheduler.RefreshTimeline(TreeJsonTxt, EventsJsonTxt, CapacityJsonTxt, startDate);
                        PushResourceFilterInfo();
                        PushDayOffInfo();
                    end;

                    if GuiAllowed() then
                        Window.Close();
                end;

                #endregion Timeline Navigate

                #region Diagnostics

                trigger OnEventsNotMatch(EventIdsJsonTxt: Text)
                begin
                    Message(EventIdsJsonTxt);
                end;

                trigger OnGetAllEvents(EventIdsJsonTxt: Text)
                begin
                    Message('All Events: %1', EventIdsJsonTxt);
                end;

                trigger OnGetAllSections(SectionIdsJsonTxt: Text)
                begin
                    Message('All Sections: %1', SectionIdsJsonTxt);
                end;

                #endregion Diagnostics

                #region Context Menu

                trigger OnEventContextMenu(eventId: Text; action: Text; payloadJson: Text)
                begin
                    if action = 'OpenCapacitySchedulerVisual' then begin
                        DHXDataHandler.SkillResScheduler_OpenCapacitySchedulerByEventId(eventId);
                        exit;
                    end;
                    if eventId.StartsWith('CAP|') then begin
                        if action = 'OpenCapacity' then
                            DHXDataHandler.SkillResScheduler_OpenCapacityByEventId(eventId);
                    end else
                        DHXDataHandler.DayPlanningBar_RunByRecordId(eventId, action);
                end;

                trigger OnSectionContextMenu(sectionId: Text; action: Text; payloadJson: Text)
                var
                    ResNo: Code[20];
                    startDate: Date;
                    endDate: Date;
                begin
                    if sectionId.StartsWith('SKILL|') or sectionId.StartsWith('GROUP|') then
                        exit; // no per-skill/per-group actions yet
                    // Resource leaf rows are the composite "<Resource No.>|<Skill Code>" (or
                    // "<Resource No.>|<Resource Group No.>") key; the actions operate on the plain Resource No.
                    ResNo := DHXDataHandler.SkillResScheduler_ExtractResourceNo(sectionId);
                    DHXDataHandler.GetWeekPeriodDates(AnchorDate, startDate, endDate);
                    DHXDataHandler.ResourceMenu_Run(ResNo, action, startDate, endDate, JobFilter, JobTaskFilter);
                end;

                #endregion Context Menu

                #region Resource/Skill Filter Toolbar

                trigger OnFilterIconClick()
                var
                    FilterDlg: Report "Resource Scheduler Filter";
                    NewResNoFilter: Text;
                    NewResNameFilter: Text;
                    NewSkillFilter: Text;
                    NewJobFilter: Text;
                    NewJobTaskFilter: Text;
                begin
                    FilterDlg.EnableResourceGroupFilter();
                    FilterDlg.SetResourceGroupFilter(ResourceGroupFilter);
                    FilterDlg.SetFilter(ResourceFilter, ResourceNameFilter, SkillFilter);
                    FilterDlg.EnableJobFilter();
                    FilterDlg.SetJobFilter(JobFilter, JobTaskFilter);
                    FilterDlg.EnableOnlyWithCapacityFilter();
                    FilterDlg.SetOnlyWithCapacity(OnlyWithCapacity);
                    FilterDlg.EnableResourceTypeFilters();
                    FilterDlg.SetResourceTypeFilters(PoolResourceNoFilter, MandatorySchedulingFilter, IsPoolFilter, IsPoolMemberFilter, IsExternalFilter, IsForemanFilter);
                    FilterDlg.RunModal();
                    if FilterDlg.IsConfirmed() then begin
                        FilterDlg.GetFilter(NewResNoFilter, NewResNameFilter, NewSkillFilter);
                        ResourceGroupFilter := FilterDlg.GetResourceGroupFilter();
                        // "Resource Scheduler Filter" collects a Resource No./Name/Skill triple; only
                        // Resource No. and Skill feed this add-in's tree/event filtering today (see
                        // SkillResScheduler_* procedures) - ResourceNameFilter is kept for the toolbar
                        // tooltip text only, matching pool's own ResourceNameFilter usage.
                        ResourceFilter := NewResNoFilter;
                        ResourceNameFilter := NewResNameFilter;
                        SkillFilter := NewSkillFilter;
                        FilterDlg.GetJobFilter(NewJobFilter, NewJobTaskFilter);
                        JobFilter := NewJobFilter;
                        JobTaskFilter := NewJobTaskFilter;
                        OnlyWithCapacity := FilterDlg.GetOnlyWithCapacity();
                        HideEmptyByCapacity := OnlyWithCapacity;
                        FilterDlg.GetResourceTypeFilters(PoolResourceNoFilter, MandatorySchedulingFilter, IsPoolFilter, IsPoolMemberFilter, IsExternalFilter, IsForemanFilter);
                        // Narrowing by Job typically leaves most resources with zero matching Day
                        // Planning bars - force "Hide no event resources" on so the tree isn't mostly
                        // empty rows. Only forced ON when a job filter becomes active; clearing the
                        // job filter (here or via OnClearResourceFilter) does NOT force it back off -
                        // that stays a manual user toggle via the existing Hide/Show actions.
                        // "Only with capacity" hides empty resources too, so the button must say "Show empty".
                        if (JobFilter <> '') or (JobTaskFilter <> '') or OnlyWithCapacity then begin
                            HideNoEventResourcesFlag := true;
                            CurrPage.DhxScheduler.SetHideNoEventResources(true);
                        end;
                        RefreshSchedule();
                    end;
                end;

                trigger OnClearResourceFilter()
                begin
                    ResourceFilter := '';
                    ResourceNameFilter := '';
                    ResourceGroupFilter := '';
                    OnlyWithCapacity := false;
                    HideEmptyByCapacity := false;
                    PoolResourceNoFilter := '';
                    MandatorySchedulingFilter := MandatorySchedulingFilter::" ";
                    IsPoolFilter := IsPoolFilter::" ";
                    IsPoolMemberFilter := IsPoolMemberFilter::" ";
                    IsExternalFilter := IsExternalFilter::" ";
                    IsForemanFilter := IsForemanFilter::" ";
                    SkillFilter := '';
                    JobFilter := '';
                    JobTaskFilter := '';
                    RefreshSchedule();
                end;

                #endregion Resource/Skill Filter Toolbar
            }
        }
    }

    actions
    {
        area(Processing)
        {
            action(TodayAct)
            {
                Caption = 'Today';
                ApplicationArea = All;
                Image = Position;
                trigger OnAction()
                begin
                    AnchorDate := Today();
                    RefreshSchedule();
                end;
            }
            action(PreviousAct)
            {
                Caption = 'Previous';
                ApplicationArea = All;
                Image = PreviousSet;
                trigger OnAction()
                begin
                    AnchorDate := CalcDate('<-1W>', AnchorDate);
                    RefreshSchedule();
                end;
            }
            action(NextAct)
            {
                Caption = 'Next';
                ApplicationArea = All;
                Image = NextSet;
                trigger OnAction()
                begin
                    AnchorDate := CalcDate('<1W>', AnchorDate);
                    RefreshSchedule();
                end;
            }
            action(Refresh)
            {
                Caption = 'Refresh';
                ApplicationArea = All;
                Image = Refresh;
                trigger OnAction()
                begin
                    RefreshSchedule();
                end;
            }
            action(DateLookup)
            {
                Caption = 'Go to Date';
                ApplicationArea = All;
                Image = GoTo;
                trigger OnAction()
                var
                    DateRec: Record Date;
                    DateSelectorPage: Page "Date Lookup";
                    SelectedDate: Date;
                begin
                    DateSelectorPage.LookupMode := true;
                    if DateSelectorPage.RunModal() = Action::LookupOK then begin
                        DateSelectorPage.GetRecord(DateRec);
                        SelectedDate := DateRec."Period Start";
                        AnchorDate := SelectedDate;
                        RefreshSchedule();
                    end;
                end;
            }

            action(ExecEventsNotMatch)
            {
                Caption = 'Get Events Not Matching Sections';
                ApplicationArea = All;
                Image = "Event";
                trigger OnAction()
                begin
                    CurrPage.DhxScheduler.get_events_not_match_with_section();
                end;
            }
            action(ExecGetAllEvents)
            {
                Caption = 'Get All Events';
                ApplicationArea = All;
                Image = Task;
                trigger OnAction()
                begin
                    CurrPage.DhxScheduler.getAllEvents();
                end;
            }
            action(ExecGetAllSections)
            {
                Caption = 'Get All Sections';
                ApplicationArea = All;
                Image = Resource;
                trigger OnAction()
                begin
                    CurrPage.DhxScheduler.getAllSections();
                end;
            }

            group(CapacityGroup)
            {
                Caption = 'Capacity';
                action(ShowCapacityAct)
                {
                    ApplicationArea = All;
                    Caption = 'Show Capacity';
                    Image = AddWatch;
                    Visible = not ShowCapacityFlag;
                    trigger OnAction()
                    begin
                        ShowCapacityFlag := true;
                        CurrPage.DhxScheduler.SetShowCapacity(true);
                    end;
                }
                action(HideCapacityAct)
                {
                    ApplicationArea = All;
                    Caption = 'Hide Capacity';
                    Image = RemoveContacts;
                    Visible = ShowCapacityFlag;
                    trigger OnAction()
                    begin
                        ShowCapacityFlag := false;
                        CurrPage.DhxScheduler.SetShowCapacity(false);
                    end;
                }
            }
            group(DayPlanningGroup)
            {
                Caption = 'Day Plannings';
                action(ShowDayPlanningAct)
                {
                    ApplicationArea = All;
                    Caption = 'Show Day Planning';
                    Image = AddWatch;
                    Visible = not ShowDayPlanningFlag;
                    trigger OnAction()
                    begin
                        ShowDayPlanningFlag := true;
                        CurrPage.DhxScheduler.SetShowDayPlanning(true);
                    end;
                }
                action(HideDayPlanningAct)
                {
                    ApplicationArea = All;
                    Caption = 'Hide Day Planning';
                    Image = RemoveContacts;
                    Visible = ShowDayPlanningFlag;
                    trigger OnAction()
                    begin
                        ShowDayPlanningFlag := false;
                        CurrPage.DhxScheduler.SetShowDayPlanning(false);
                    end;
                }
            }
            group(NoEventResourcesGroup)
            {
                Caption = 'Show/Hide empty';

                action(HideNoEventResourcesAct)
                {
                    ApplicationArea = All;
                    Caption = 'Hide empty';
                    Image = FilterLines;
                    Visible = not HideNoEventResourcesFlag;
                    trigger OnAction()
                    begin
                        HideNoEventResourcesFlag := true;
                        CurrPage.DhxScheduler.SetHideNoEventResources(true);
                        if HideEmptyByCapacity then begin
                            OnlyWithCapacity := true;
                            RefreshSchedule();
                        end;
                    end;
                }
                action(ShowNoEventResourcesAct)
                {
                    ApplicationArea = All;
                    Caption = 'Show empty';
                    Image = ClearFilter;
                    Visible = HideNoEventResourcesFlag;
                    trigger OnAction()
                    begin
                        HideNoEventResourcesFlag := false;
                        CurrPage.DhxScheduler.SetHideNoEventResources(false);
                        // Resources without capacity were never loaded - reload to show them
                        if OnlyWithCapacity then begin
                            OnlyWithCapacity := false;
                            RefreshSchedule();
                        end;
                    end;
                }
            }
        }

        area(Promoted)
        {
            actionref("Prev_promoted"; PreviousAct) { }
            actionref("Today_promoted"; TodayAct) { }
            actionref("Next_promoted"; NextAct) { }
            actionref("Refresh_promoted"; Refresh) { }
            actionref("DateLookup_promoted"; DateLookup) { }
            actionref("ShowCapacity_promoted"; ShowCapacityAct) { }
            actionref("HideCapacity_promoted"; HideCapacityAct) { }
            actionref("ShowDayPlanning_promoted"; ShowDayPlanningAct) { }
            actionref("HideDayPlanning_promoted"; HideDayPlanningAct) { }
            actionref("HideNoEventResources_promoted"; HideNoEventResourcesAct) { }
            actionref("ShowNoEventResources_promoted"; ShowNoEventResourcesAct) { }
        }
    }

    trigger OnOpenPage()
    begin
        ShowCapacityFlag := true;
        ShowDayPlanningFlag := true;
    end;

    var
        DHXDataHandler: Codeunit "DHX Data Handler";
        PlanningUtils: Codeunit "General Planning Utilities";
        AnchorDate: Date;
        DummyEndDate: Date;
        ResourceFilter: Text;
        ResourceNameFilter: Text;
        ResourceGroupFilter: Text;
        OnlyWithCapacity: Boolean;
        PoolResourceNoFilter: Text;
        MandatorySchedulingFilter: Option " ",Yes,No;
        IsPoolFilter: Option " ",Yes,No;
        IsPoolMemberFilter: Option " ",Yes,No;
        IsExternalFilter: Option " ",Yes,No;
        IsForemanFilter: Option " ",Yes,No;
        SkillFilter: Text;
        JobFilter: Text;
        JobTaskFilter: Text;
        ShowCapacityFlag: Boolean;
        ShowDayPlanningFlag: Boolean;
        HideNoEventResourcesFlag: Boolean;
        HideEmptyByCapacity: Boolean; // "Hide empty" re-applies OnlyWithCapacity

    /// <summary>
    /// External entry point for opening this page pre-filtered by Skill (left resource panel
    /// filtered to resources carrying the given Skill Code, rather than to a specific resource).
    /// Used by the Task Scheduler's right-click context menu action "Open Res. Scheduler
    /// (Assigned) - Timeline" (see codeunit "DHX Data Handler".OpenResSchedulerTimeline).
    /// Respects whichever grouping mode "Daily Optimizer Setup"."Resource Scheduler - List Type"
    /// currently selects - both the SkillResScheduler_ (By Skill) and ResGroupResScheduler_ (By
    /// Resource Group) builder families accept a SkillFilter parameter, so the Skill restriction
    /// applies either way; only the grouping (by Skill branch vs. by Resource Group branch)
    /// differs.
    /// </summary>
    procedure OpenSkillFiltered(SkillCodeVal: Text)
    begin
        SkillFilter := SkillCodeVal;
        ResourceFilter := '';
    end;

    /// <summary>
    /// Resource filter handed to the data builders: ResourceFilter as-is, or - when a Resource
    /// Group, "only with capacity", Pool Resource No. or resource type (Mandatory Scheduling, Is
    /// Pool, Is Pool Member, Is External, Is Foreman) filter is set - the matching resources
    /// (within ResourceFilter) as an OR-list. "Only with capacity" means total capacity > 0 in the shown week.
    /// </summary>
    local procedure GetDataResourceFilter(): Text
    var
        Resource: Record Resource;
        NewFilter: Text;
        StartDate: Date;
        EndDate: Date;
    begin
        if (ResourceGroupFilter = '') and not OnlyWithCapacity and not HasResourceTypeFilter() then
            exit(ResourceFilter);
        Resource.SetLoadFields("No.");
        if ResourceFilter <> '' then
            Resource.SetFilter("No.", ResourceFilter);
        if ResourceGroupFilter <> '' then
            Resource.SetFilter("Resource Group No.", ResourceGroupFilter);
        if PoolResourceNoFilter <> '' then
            Resource.SetFilter("Pool Resource No.", PoolResourceNoFilter);
        if MandatorySchedulingFilter <> MandatorySchedulingFilter::" " then
            Resource.SetRange("Mandatory Schedulling", MandatorySchedulingFilter = MandatorySchedulingFilter::Yes);
        if IsPoolFilter <> IsPoolFilter::" " then
            Resource.SetRange("Is Pool", IsPoolFilter = IsPoolFilter::Yes);
        if IsPoolMemberFilter <> IsPoolMemberFilter::" " then
            Resource.SetRange("Is Pool Member", IsPoolMemberFilter = IsPoolMemberFilter::Yes);
        if IsExternalFilter <> IsExternalFilter::" " then
            Resource.SetRange("Is External", IsExternalFilter = IsExternalFilter::Yes);
        if IsForemanFilter <> IsForemanFilter::" " then
            Resource.SetRange("Is Foreman", IsForemanFilter = IsForemanFilter::Yes);
        if OnlyWithCapacity then begin
            DHXDataHandler.GetWeekPeriodDates(AnchorDate, StartDate, EndDate);
            Resource.SetRange("Date Filter", StartDate, EndDate);
            Resource.SetFilter(Capacity, '>0');
        end;
        if Resource.FindSet() then
            repeat
                if NewFilter <> '' then
                    NewFilter += '|';
                NewFilter += '''' + Resource."No." + '''';
            until Resource.Next() = 0;
        if NewFilter = '' then
            exit('''''');
        exit(NewFilter);
    end;

    local procedure HasResourceTypeFilter(): Boolean
    begin
        exit((PoolResourceNoFilter <> '') or
            (MandatorySchedulingFilter <> MandatorySchedulingFilter::" ") or
            (IsPoolFilter <> IsPoolFilter::" ") or
            (IsPoolMemberFilter <> IsPoolMemberFilter::" ") or
            (IsExternalFilter <> IsExternalFilter::" ") or
            (IsForemanFilter <> IsForemanFilter::" "));
    end;

    /// <summary>Filters the scheduler to a single Resource No. only (no Skill filter).</summary>
    procedure SetResourceNoFilter(ResNo: Code[20])
    begin
        ResourceFilter := ResNo;
        ResourceNameFilter := '';
        SkillFilter := '';
    end;

    /// <summary>Filters the scheduler to the marked resources of the passed record (no length limit).</summary>
    procedure SetResourceNoFilter(var SourceResource: Record Resource)
    var
        MarkedResource: Record Resource;
        NewFilter: Text;
    begin
        MarkedResource.Copy(SourceResource);
        MarkedResource.MarkedOnly(true);
        if MarkedResource.FindSet() then
            repeat
                if NewFilter <> '' then
                    NewFilter += '|';
                NewFilter += MarkedResource."No.";
            until MarkedResource.Next() = 0
        else
            NewFilter := '''''';
        ResourceFilter := NewFilter;
        ResourceNameFilter := '';
        SkillFilter := '';
    end;

    /// <summary>Sets Resource No., Skill, Job No. and Job Task No. filters together (blank = no filter).</summary>
    procedure SetContextFilters(ResNo: Code[20]; SkillCodeVal: Text; JobNoVal: Text; JobTaskNoVal: Text)
    begin
        ResourceFilter := ResNo;
        ResourceNameFilter := '';
        // By Resource Group mode: the skill filter only matches registered Resource Skills, so a
        // resource planned on this skill without a registration would vanish - skip it there.
        if not IsResourceGroupMode() then
            SkillFilter := SkillCodeVal;
        JobFilter := JobNoVal;
        JobTaskFilter := JobTaskNoVal;
    end;

    /// <summary>
    /// Limits the listed resources to those with capacity in the shown week. The page then opens
    /// with "Show empty" available, which lists the resources without capacity as well.
    /// </summary>
    procedure SetOnlyWithCapacity(NewOnlyWithCapacity: Boolean)
    begin
        OnlyWithCapacity := NewOnlyWithCapacity;
        HideEmptyByCapacity := NewOnlyWithCapacity;
        HideNoEventResourcesFlag := NewOnlyWithCapacity;
    end;

    procedure SetAnchorDate(NewAnchorDate: Date)
    begin
        AnchorDate := NewAnchorDate;
    end;

    local procedure RefreshSchedule()
    var
        TreeJsonTxt: Text;
        CapacityJsonTxt: Text;
        EventsJsonTxt: Text;
        startDate: Date;
        endDate: Date;
        Window: Dialog;
        LoadingLbl: Label 'Loading Capacity data...\n#1######################';
    begin
        if GuiAllowed() then
            Window.Open(LoadingLbl);

        DHXDataHandler.GetWeekPeriodDates(AnchorDate, startDate, endDate);
        if IsResourceGroupMode() then begin
            TreeJsonTxt := DHXDataHandler.ResGroupResScheduler_BuildTreeJson(GetDataResourceFilter(), SkillFilter);
            CapacityJsonTxt := DHXDataHandler.ResGroupResScheduler_BuildCapacityJson(GetDataResourceFilter(), SkillFilter, startDate, endDate);
            EventsJsonTxt := DHXDataHandler.ResGroupResScheduler_BuildDayPlanningJson(GetDataResourceFilter(), SkillFilter, JobFilter, JobTaskFilter, startDate, endDate);
        end else begin
            TreeJsonTxt := DHXDataHandler.SkillResScheduler_BuildTreeJson(GetDataResourceFilter(), SkillFilter, startDate, endDate);
            CapacityJsonTxt := DHXDataHandler.SkillResScheduler_BuildCapacityJson(GetDataResourceFilter(), SkillFilter, startDate, endDate);
            EventsJsonTxt := DHXDataHandler.SkillResScheduler_BuildDayPlanningJson(GetDataResourceFilter(), SkillFilter, JobFilter, JobTaskFilter, startDate, endDate);
        end;

        if GuiAllowed() then
            Window.Update(1, 'Rendering...');
        CurrPage.DhxScheduler.RefreshTimeline(TreeJsonTxt, EventsJsonTxt, CapacityJsonTxt, startDate);
        PushResourceFilterInfo();
        PushDayOffInfo();
        CurrPage.Update(false);

        if GuiAllowed() then
            Window.Close();
    end;

    // Weekend / holiday (Base Calendar non-working day) shading - same data + colours as the Gantt
    local procedure PushDayOffInfo()
    var
        GanttChartDataHandler: Codeunit GanttChartDataHandler;
        VisualSettings: Codeunit "Visual Default Settings";
        FromDate: Date;
    begin
        FromDate := AnchorDate;
        if FromDate = 0D then
            FromDate := Today();
        CurrPage.DhxScheduler.SetDayOffInfo(VisualSettings.GetWeekendColor(), VisualSettings.GetHolidayColor(),
            GanttChartDataHandler.GetHolidaysAsJson(FromDate - 7, FromDate + 21));
    end;

    local procedure PushResourceFilterInfo()
    var
        startDate: Date;
        endDate: Date;
        ResNameLbl: Text;
    begin
        DHXDataHandler.GetWeekPeriodDates(AnchorDate, startDate, endDate);
        ResNameLbl := GetResourceName(ResourceFilter);
        if ResourceGroupFilter <> '' then
            ResNameLbl += StrSubstNo(' (group filter: %1)', ResourceGroupFilter);
        if ResourceNameFilter <> '' then
            ResNameLbl += StrSubstNo(' (name filter: %1)', ResourceNameFilter);
        if SkillFilter <> '' then
            ResNameLbl += StrSubstNo(' (skill filter: %1)', SkillFilter);
        if OnlyWithCapacity then
            ResNameLbl += ' (only with capacity)';
        if PoolResourceNoFilter <> '' then
            ResNameLbl += StrSubstNo(' (pool resource filter: %1)', PoolResourceNoFilter);
        AppendOptionFilterInfo(ResNameLbl, 'mandatory scheduling', MandatorySchedulingFilter);
        AppendOptionFilterInfo(ResNameLbl, 'is pool', IsPoolFilter);
        AppendOptionFilterInfo(ResNameLbl, 'is pool member', IsPoolMemberFilter);
        AppendOptionFilterInfo(ResNameLbl, 'is external', IsExternalFilter);
        AppendOptionFilterInfo(ResNameLbl, 'is foreman', IsForemanFilter);
        if (JobFilter <> '') or (JobTaskFilter <> '') then
            ResNameLbl += StrSubstNo(' (job filter: %1 %2)', PlanningUtils.GetJobFilterCaption(JobFilter), PlanningUtils.GetJobTaskFilterCaption(JobFilter, JobTaskFilter));
        CurrPage.DhxScheduler.SetResourceFilterInfo(
            ResourceFilter,
            ResNameLbl,
            Format(startDate, 0, '<Year4>-<Month,2>-<Day,2>'),
            Format(endDate, 0, '<Year4>-<Month,2>-<Day,2>'),
            SkillFilter);
    end;

    local procedure AppendOptionFilterInfo(var Info: Text; FilterName: Text; FilterValue: Option " ",Yes,No)
    begin
        if FilterValue <> FilterValue::" " then
            Info += StrSubstNo(' (%1: %2)', FilterName, Format(FilterValue));
    end;

    /// <summary>
    /// True when "Daily Optimizer Setup"."Resource Scheduler - List Type" = "By Resource Group",
    /// the switch that makes the left-panel tree group by "Resource Group" (table 72, via each
    /// Resource's own "Resource Group No." field - see codeunit "DHX Data Handler"'s
    /// "ResGroupResScheduler_" procedure family) instead of the default Skill grouping
    /// ("SkillResScheduler_" family). Rec.Get() with no key value reads the setup singleton
    /// (blank "Primary Key"), same pattern used elsewhere in this app (e.g. table "Day Planning"
    /// OnInsert, codeunit "Day Planning Mgt."); false (Skill grouping) when the setup record
    /// does not exist yet.
    /// </summary>
    local procedure IsResourceGroupMode(): Boolean
    var
        DailyOptimizerSetup: Record "Daily Optimizer Setup";
    begin
        if not DailyOptimizerSetup.Get() then
            exit(false);
        exit(DailyOptimizerSetup."Resource Scheduler - List Type" = DailyOptimizerSetup."Resource Scheduler - List Type"::"By Resource Group");
    end;

    local procedure GetResourceName(pResourceNo: Text): Text
    var
        ResRec: Record Resource;
    begin
        if pResourceNo = '' then
            exit('');
        if StrLen(pResourceNo) > MaxStrLen(ResRec."No.") then
            exit('');
        if ResRec.Get(CopyStr(pResourceNo, 1, MaxStrLen(ResRec."No."))) then
            exit(ResRec.Name);
        exit('');
    end;
}
