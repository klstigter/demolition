page 50600 "DHX Scheduler (Pool Resource)"
{
    PageType = List; //userControlHost;
    ApplicationArea = All;
    UsageCategory = Tasks;
    Caption = 'Capacity Scheduler';

    layout
    {
        area(content)
        {
            usercontrol(DhxScheduler; DHXPoolResourceScheduleAddin)
            {
                ApplicationArea = All;

                #region Init and Load Data on Control Ready

                trigger ControlReady()
                var
                    SkillCapacityAnalysisMgt: Codeunit "Skill Capacity Analysis Mgt.";
                    VisualDefaultSettings: Codeunit "Visual Default Settings";
                    startDate: Date;
                    endDate: Date;
                    EarliestPlanningDate: Date;
                    AnchorPreset: Boolean;
                    PlanninJsonTxt: Text;
                    ResourceJSONTxt: Text;
                    ColorsJsonTxt: Text;
                    AssignedColorHex: Text;
                    CapacityColorHex: Text;
                    ExternalBorderColorHex: Text;
                    CapacityBorderColorHex: Text;
                    BarFontColorHex: Text;
                    Window: Dialog;
                    LoadingLbl: Label 'Loading Capacity data...\n#1######################';
                begin
                    if GuiAllowed() then
                        Window.Open(LoadingLbl);

                    //DHXDataHandler.GetOneYearPeriodDates(Today(), startDate, endDate);
                    AnchorPreset := AnchorDate <> 0D;
                    if AnchorDate = 0D then
                        AnchorDate := Today(); // SetAnchorDate may preset it
                    DHXDataHandler.GetWeekPeriodDates(AnchorDate, startDate, endDate);
                    ResourceJSONTxt := DHXDataHandler.GetYUnitElementsJSON_Pool(Today(), startDate, endDate, false, PlanninJsonTxt, EarliestPlanningDate, GetDataResourceFilter(), ResourceNameFilter, SkillFilter);
                    if AnchorPreset then
                        EarliestPlanningDate := startDate; // open the timeline on the week the caller asked for

                    if GuiAllowed() then
                        Window.Update(1, 'Rendering...');
                    CurrPage.DhxScheduler.Init(ResourceJSONTxt, EarliestPlanningDate);
                    CurrPage.DhxScheduler.LoadData(PlanninJsonTxt);
                    // This page is Capacity-only (see the "Capacity-only mode for now" comment
                    // on the DayPlanning action group below) - no Envelope/Assigned/Requested
                    // JSON keys are sent since nothing here renders those bar types. Capacity
                    // color is resolved via GetCapacitySegmentColors (same call used by page
                    // 50706 and the Daily/Weekly bar-chart tiles) so this page always matches
                    // their default (#2E75B6), instead of the wrapper.js CSS default. Called
                    // unconditionally - SetBarColors' per-key guard makes a blank value a no-op.
                    // capacityBorder mirrors page 50706's own wiring - wrapper.js already
                    // supported this key, it just had nothing feeding it before.
                    SkillCapacityAnalysisMgt.GetCapacitySegmentColors(AssignedColorHex, CapacityColorHex, ExternalBorderColorHex);
                    CapacityBorderColorHex := SkillCapacityAnalysisMgt.GetCapacityBorderColor();
                    BarFontColorHex := SkillCapacityAnalysisMgt.GetBarFontColor();
                    // Hover/tooltip popup colours - codeunit 50609's GetTooltipBackgroundColor/
                    // GetTooltipFontColor directly (not via SkillCapacityAnalysisMgt/50662's
                    // forwarding wrappers, which don't cover these two getters).
                    ColorsJsonTxt := StrSubstNo('{"capacity":"%1","capacityBorder":"%2","fontColor":"%3","tooltipBg":"%4","tooltipFont":"%5","capacityFontColor":"%6","absence":"%7"}',
                        CapacityColorHex, CapacityBorderColorHex, BarFontColorHex,
                        VisualDefaultSettings.GetTooltipBackgroundColor(), VisualDefaultSettings.GetTooltipFontColor(),
                        VisualDefaultSettings.GetCapacityFontColor(), VisualDefaultSettings.GetAbsenceColor());
                    CurrPage.DhxScheduler.SetBarColors(ColorsJsonTxt);
                    AnchorDate := startDate;
                    PushResourceFilterInfo(startDate, endDate);
                    PushDayOffInfo(startDate, endDate);
                    CurrPage.Update(false);

                    if GuiAllowed() then
                        Window.Close();
                end;

                #endregion Init and Load Data on Control Ready

                #region Section doubleclick

                trigger OnSectionDblClick(sectionId: Text; sectionData: Text; viewdate: Text)
                var
                    DHXDataHandler: Codeunit "DHX Data Handler";
                    PossibleChanges: Boolean;
                    newEventData: Text;
                    _DateTime: Datetime;
                    _DateTimeUserZone: Datetime;
                    StartDate: Date;
                begin
                    //View Date: 2025-12-21T17:00:00.000Z
                    DHXDataHandler.OpenResourceCard(sectionId);
                    // Refresh the schedule after possible changes
                    Evaluate(_DateTime, viewdate);
                    _DateTimeUserZone := DHXDataHandler.ConvertToUserTimeZone(_DateTime);
                    StartDate := DT2Date(_DateTimeUserZone);
                    AnchorDate := StartDate;
                    RefreshSchedule();
                end;

                // Resource-row right-click (same menu as every resource list). Section id = "Group|ResourceNo|VanOrPool".
                trigger OnSectionContextMenu(sectionId: Text; action: Text)
                var
                    DHXDataHandler: Codeunit "DHX Data Handler";
                    ResNo: Code[20];
                    startDate: Date;
                    endDate: Date;
                begin
                    ResNo := CopyStr(sectionId.Split('|').Get(2), 1, MaxStrLen(ResNo));
                    DHXDataHandler.GetWeekPeriodDates(AnchorDate, startDate, endDate);
                    DHXDataHandler.ResourceMenu_Run(ResNo, action, startDate, endDate);
                end;

                #endregion Section doubleclick

                #region Event Double Click

                trigger OnEventDblClick(eventId: Text; eventData: Text)
                var
                    DateRef: Date;
                    evId, StartDateTxt, EndDateTxt, SectionId, pText, Type : Text;
                    _DateTime, _DateTimeUserZone : Datetime;
                begin
                    //Message('Event double clicked with eventData: %1 , eventId = %2', eventData, eventId);
                    DHXDataHandler.GetEventData(eventData, evId, StartDateTxt, EndDateTxt, SectionId, pText, Type);
                    case Type of
                        'capacity':
                            begin
                                Evaluate(_DateTime, StartDateTxt);
                                _DateTimeUserZone := DHXDataHandler.ConvertToUserTimeZone(_DateTime);
                                DateRef := DT2Date(_DateTimeUserZone);
                                DHXDataHandler.OpenCapacity(eventId, DateRef); //DHXDataHandler.OpenDayPlanning(eventId);
                                if DateRef <> 0D then begin
                                    AnchorDate := DateRef;
                                    RefreshSchedule();
                                end;
                            end;
                        'DayPlanning_0', 'DayPlanning_1', 'vacancy':
                            begin
                                DateRef := DHXDataHandler.OpenDayPlanning(eventId);
                                if DateRef <> 0D then begin
                                    AnchorDate := DateRef;
                                    RefreshSchedule();
                                end;
                            end;
                    end;
                end;

                #endregion Event Double Click

                #region new event added

                trigger onEventAdded(eventId: Text; eventData: Text)
                var
                    DHXDataHandler: Codeunit "DHX Data Handler";
                    UpdateEventIdJsonTxt: Text;
                    DateRef: Date;
                begin
                    // Capacity bar drawn in a vacant cell: insert a Res. Capacity Entry and reload
                    if DHXDataHandler.OnCapacityAdded(eventData, DateRef) then begin
                        AnchorDate := DateRef;
                        RefreshSchedule();
                        exit;
                    end;
                    if DHXDataHandler.onEventAdded(eventData, UpdateEventIdJsonTxt) then
                        CurrPage.DhxScheduler.UpdateEventId(UpdateEventIdJsonTxt); //update event ID
                end;

                trigger OnOpenResourcePage(lightboxId: Text; eventData: Text)
                var
                    Res: record Resource;
                begin
                    if page.RunModal(0, Res) = Action::LookupOK then begin
                        //Update the lightbox event's section_id to the selected Resource's ID
                        CurrPage.DhxScheduler.SetLightboxEventValues(lightboxId, Res."No.", Res.Name);
                    end;
                end;

                #endregion new event added

                #region Resource Filter

                trigger OnResourceFilterIconClick()
                var
                    FilterDlg: Report "Resource Scheduler Filter";
                    NewResNoFilter: Text;
                    NewResNameFilter: Text;
                    NewSkillFilter: Text;
                begin
                    FilterDlg.EnableResourceGroupFilter();
                    FilterDlg.SetResourceGroupFilter(ResourceGroupFilter);
                    FilterDlg.SetFilter(ResourceFilter, ResourceNameFilter, SkillFilter);
                    FilterDlg.RunModal();
                    if FilterDlg.IsConfirmed() then begin
                        FilterDlg.GetFilter(NewResNoFilter, NewResNameFilter, NewSkillFilter);
                        ResourceGroupFilter := FilterDlg.GetResourceGroupFilter();
                        ResourceFilter := NewResNoFilter;
                        ResourceNameFilter := NewResNameFilter;
                        SkillFilter := NewSkillFilter;
                        RefreshSchedule();
                    end;
                end;

                trigger OnClearResourceFilter()
                begin
                    ResourceFilter := '';
                    ResourceNameFilter := '';
                    ResourceGroupFilter := '';
                    SkillFilter := '';
                    RefreshSchedule();
                end;

                #endregion Resource Filter

                #region Event Changes
                trigger OnEventChanged(eventId: Text; eventData: Text)
                var
                    DHXDataHandler: Codeunit "DHX Data Handler";
                    DateRef: Date;
                begin
                    DHXDataHandler.OnEventChanged_Resource(eventId,
                                                  eventData,
                                                  DateRef);
                    AnchorDate := DateRef;
                    RefreshSchedule();
                end;

                trigger OnAfterEventIdUpdated(oldid: Text; newid: Text)
                begin
                    Message('Event ID updated from %1 to %2', oldid, newid);
                end;
                #endregion

                #region Button Planning Line Click

                trigger OnPlanningLineClick(Id: Text; EventJson: Text)
                var
                    JobPlanningLinesPage: page "Job Planning Lines";
                    JobPlanningLines: record "Job Task";
                    EventIDList: List of [Text];
                    JObNo: Code[20];
                    TaskNo: Code[20];
                    PlanningLineNo: Integer;
                begin
                    EventIDList := id.Split('|');
                    JObNo := EventIDList.Get(1);
                    TaskNo := EventIDList.Get(2);
                    Evaluate(PlanningLineNo, EventIDList.Get(3));
                    JobPlanningLines.Setrange("Job No.", JobNo);
                    JobPlanningLines.Setrange("Job Task No.", TaskNo);
                    if JobPlanningLines.findset then;
                    page.RunModal(0, JobPlanningLines);

                    //Message('Planning line clicked with ID: %1, Job No: %2, Task No: %3, Planning Line No: %4', Id, JObNo, TaskNo, PlanningLineNo);
                end;

                #endregion Button Planning Line Click

                #region Timeline Navigate
                trigger OnTimelineNavigate(NavigateJson: Text)
                var
                    DHXDataHandler: Codeunit "DHX Data Handler";
                    ResourceJSONTxt: Text;
                    EventsJsonTxt: Text;
                    StartDate: Date;
                    EndDate: Date;
                    Window: Dialog;
                    LoadingLbl: Label 'Loading Capacity data...\n#1######################';
                begin
                    if GuiAllowed() then
                        Window.Open(LoadingLbl);
                    if DHXDataHandler.GetDayPlanningAsResourcesAndEventsJSon_Resource(NavigateJson, False, ResourceJSONTxt, EventsJsonTxt) then begin
                        DHXDataHandler.GetStartEndDatesFromTimeLineJSon(NavigateJson, startDate, endDate);
                        if GuiAllowed() then
                            Window.Update(1, 'Rendering...');
                        CurrPage.DhxScheduler.RefreshTimeline(ResourceJSONTxt, EventsJsonTxt, startDate); //TODO: pass resourcesJson and eventsJson
                        AnchorDate := startDate;
                        PushDayOffInfo(startDate, endDate);
                    end;
                    if GuiAllowed() then
                        Window.Close();
                end;
                #endregion Timeline Navigate

                #region Cek Data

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

                #endregion Cek Data
            }
        }
    }

    actions
    {
        area(Processing)
        {
            // action(ShowDefaultTabs)
            // {
            //     Caption = 'Show/Hide DHTMLX buttons';
            //     ApplicationArea = All;
            //     trigger OnAction()
            //     begin
            //         ShowDefaultTabs := not ShowDefaultTabs;
            //         CurrPage.DhxScheduler.SetDefaultTabsVisible(ShowDefaultTabs);
            //     end;
            // }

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
                    DateRec: record Date;
                    DateSelectorPage: page "Date Lookup";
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


            group(DayPlanning)
            {
                Caption = 'Day Plannings';
                Visible = false; // Capacity-only mode for now: hidden to avoid the expensive Day Planning lookup path
                action(ShowDayPlanning)
                {
                    ApplicationArea = All;
                    Caption = 'Show Day Plannings';
                    Image = AddWatch;
                    Visible = false;
                    trigger OnAction()
                    begin
                        RefreshSchedule();
                    end;
                }
                action(HideDayPlanning)
                {
                    ApplicationArea = All;
                    Caption = 'Hide Day Plannings';
                    Image = RemoveContacts;
                    Visible = false;
                    trigger OnAction()
                    begin
                        RefreshSchedule();
                    end;
                }
            }
        }

        area(Promoted)
        {
            actionref("Prev_filter"; PreviousAct) { }
            actionref("Today_filter"; Todayact) { }
            actionref("Next_filter"; Nextact) { }
            actionref("Refresh_filter"; Refresh) { }
            actionref("Show_DayPlanning"; ShowDayPlanning) { Visible = false; }
            actionref("Hide_DayPlanning"; HideDayPlanning) { Visible = false; }
        }
    }

    var
        DHXDataHandler: Codeunit "DHX Data Handler";
        ShowDefaultTabs: Boolean;
        AnchorDate: Date;
        ResourceFilter: Text;
        ResourceNameFilter: Text;
        ResourceGroupFilter: Text;
        SkillFilter: Text;

    procedure SetResourceFilter(NewResourceFilter: Text)
    begin
        ResourceFilter := NewResourceFilter;
    end;

    /// <summary>Filters to the marked resources of the passed record (no length limit).</summary>
    procedure SetResourceFilter(var SourceResource: Record Resource)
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
    end;

    procedure SetSkillFilter(NewSkillFilter: Text)
    begin
        SkillFilter := NewSkillFilter;
    end;

    procedure SetAnchorDate(NewAnchorDate: Date)
    begin
        AnchorDate := NewAnchorDate;
    end;

    local procedure RefreshSchedule()
    var
        DHXDataHandler: Codeunit "DHX Data Handler";
        startDate: Date;
        endDate: Date;
        ResourceJSONTxt: Text;
        EventsJsonTxt: Text;
        EarliestPlanningDate: Date;
        Window: Dialog;
        LoadingLbl: Label 'Loading Capacity data...\n#1######################';
    begin
        if GuiAllowed() then
            Window.Open(LoadingLbl);

        DHXDataHandler.GetWeekPeriodDates(AnchorDate, startDate, endDate);
        DHXDataHandler.GetDayPlanningAsResourcesAndEventsJSon_Pool_StartEnd(startDate,
                                                                      endDate,
                                                                      false,
                                                                      ResourceJSONTxt,
                                                                      EventsJsonTxt,
                                                                      EarliestPlanningDate,
                                                                      GetDataResourceFilter(),
                                                                      ResourceNameFilter,
                                                                      SkillFilter);

        if GuiAllowed() then
            Window.Update(1, 'Rendering...');
        CurrPage.DhxScheduler.RefreshTimeline(ResourceJSONTxt, EventsJsonTxt, startDate);
        PushResourceFilterInfo(startDate, endDate);
        PushDayOffInfo(startDate, endDate);
        CurrPage.Update(false);

        if GuiAllowed() then
            Window.Close();
    end;

    // Weekend / holiday (Base Calendar non-working day) shading - same data + colours as the Gantt
    local procedure PushDayOffInfo(pStartDate: Date; pEndDate: Date)
    var
        GanttChartDataHandler: Codeunit GanttChartDataHandler;
        VisualSettings: Codeunit "Visual Default Settings";
    begin
        CurrPage.DhxScheduler.SetDayOffInfo(VisualSettings.GetWeekendColor(), VisualSettings.GetHolidayColor(),
            GanttChartDataHandler.GetHolidaysAsJson(pStartDate, pEndDate));
    end;

    /// <summary>
    /// Resource filter handed to the data builders: ResourceFilter as-is, or - when a Resource
    /// Group filter is set - the resources in that group (and in ResourceFilter) as an OR-list.
    /// </summary>
    local procedure GetDataResourceFilter(): Text
    var
        Resource: Record Resource;
        NewFilter: Text;
    begin
        if ResourceGroupFilter = '' then
            exit(ResourceFilter);
        Resource.SetLoadFields("No.");
        if ResourceFilter <> '' then
            Resource.SetFilter("No.", ResourceFilter);
        Resource.SetFilter("Resource Group No.", ResourceGroupFilter);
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

    local procedure PushResourceFilterInfo(pStartDate: Date; pEndDate: Date)
    var
        ResNameLbl: Text;
    begin
        ResNameLbl := GetResourceName(ResourceFilter);
        if ResourceGroupFilter <> '' then
            ResNameLbl += StrSubstNo(' (group filter: %1)', ResourceGroupFilter);
        if ResourceNameFilter <> '' then
            ResNameLbl += StrSubstNo(' (name filter: %1)', ResourceNameFilter);
        if SkillFilter <> '' then
            ResNameLbl += StrSubstNo(' (skill filter: %1)', SkillFilter);
        CurrPage.DhxScheduler.SetResourceFilterInfo(
            ResourceFilter,
            ResNameLbl,
            Format(pStartDate, 0, '<Year4>-<Month,2>-<Day,2>'),
            Format(pEndDate, 0, '<Year4>-<Month,2>-<Day,2>'),
            SkillFilter);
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