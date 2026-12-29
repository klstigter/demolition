page 50710 "DHX Request Assignment Board"
{
    PageType = List; //userControlHost;
    ApplicationArea = All;
    UsageCategory = Tasks;
    Caption = 'Request and Assignment Board';

    layout
    {
        area(content)
        {
            usercontrol(DhxScheduler; DHXRequestAssignmentAddin)
            {
                ApplicationArea = All;

                trigger ControlReady()
                var
                    VisualDefaultSettings: Codeunit "Visual Default Settings";
                    DayPlanningSequenceMgt: Codeunit "Day Planning Sequence Mgt.";
                    GanttChartDataHandler: Codeunit GanttChartDataHandler;
                    ColorsJsonTxt: Text;
                begin
                    // Hover/tooltip popup background/font colour - codeunit 50609's
                    // GetTooltipBackgroundColor/GetTooltipFontColor.
                    // Also carries weekend/holiday tint colours + Base Calendar non-working days (same source as the Gantt)
                    ColorsJsonTxt := StrSubstNo('{"tooltipBg":"%1","tooltipFont":"%2","weekendColor":"%3","holidayColor":"%4","holidays":%5}',
                        VisualDefaultSettings.GetTooltipBackgroundColor(),
                        VisualDefaultSettings.GetTooltipFontColor(),
                        VisualDefaultSettings.GetWeekendColor(),
                        VisualDefaultSettings.GetHolidayColor(),
                        GanttChartDataHandler.GetHolidaysAsJson(Today() - 7, Today() + 400));
                    CurrPage.DhxScheduler.SetColors(ColorsJsonTxt);
                    CurrPage.DhxScheduler.SetTooltipDelay(VisualDefaultSettings.GetTooltipDelayMs());
                    // Work-Hour Templates for the "Modify sequence" panel - reuses codeunit 50695's
                    // BuildTemplatesJson as-is (same JSON page 50711 sends to its own add-in). A
                    // one-time load, not part of RefreshPlanningData, since the template list
                    // itself never changes across a Refresh/Reset reload.
                    CurrPage.DhxScheduler.SetTemplates(DayPlanningSequenceMgt.BuildTemplatesJson());
                    RefreshPlanningData();
                end;

                trigger OnAcceptSequence(PayloadJsonTxt: Text)
                var
                    DHXDataHandler: Codeunit "DHX Data Handler";
                    AppliedJson: Text;
                begin
                    // JS already applied its own optimistic update for the whole-sequence drop -
                    // this is the only point where that drop actually persists (confirmed product
                    // decision - see codeunit 50604's ReqAssign_AcceptSequence doc comment). The
                    // times BC actually saved (e.g. from the Work-Hour Template) are pushed back.
                    DHXDataHandler.ReqAssign_AcceptSequence(PayloadJsonTxt, AppliedJson);
                    if AppliedJson <> '' then
                        CurrPage.DhxScheduler.UpdateAssignedTimes(AppliedJson);
                end;

                trigger OnRejectSequence(PayloadJsonTxt: Text)
                var
                    DHXDataHandler: Codeunit "DHX Data Handler";
                begin
                    // JS already discards its provisional state on reject - nothing was ever
                    // persisted, so this is a no-op/optional-logging stub on the AL side too.
                    DHXDataHandler.ReqAssign_RejectSequence(PayloadJsonTxt);
                end;

                trigger OnAssignDayTaskLine(PayloadJsonTxt: Text)
                var
                    DHXDataHandler: Codeunit "DHX Data Handler";
                begin
                    DHXDataHandler.ReqAssign_AssignDayTaskLine(PayloadJsonTxt);
                end;

                trigger OnMoveAssignment(PayloadJsonTxt: Text)
                var
                    DHXDataHandler: Codeunit "DHX Data Handler";
                begin
                    DHXDataHandler.ReqAssign_MoveAssignment(PayloadJsonTxt);
                end;

                trigger OnResizeAssignment(PayloadJsonTxt: Text)
                var
                    DHXDataHandler: Codeunit "DHX Data Handler";
                begin
                    DHXDataHandler.ReqAssign_ResizeAssignment(PayloadJsonTxt);
                end;

                trigger OnUnassignDayTaskLine(PayloadJsonTxt: Text)
                var
                    DHXDataHandler: Codeunit "DHX Data Handler";
                begin
                    DHXDataHandler.ReqAssign_UnassignDayTaskLine(PayloadJsonTxt);
                end;

                trigger OnModifySequence(PayloadJsonTxt: Text)
                var
                    DHXDataHandler: Codeunit "DHX Data Handler";
                begin
                    DHXDataHandler.ReqAssign_ModifySequence(PayloadJsonTxt);
                    // RegenerateSequence deletes and reinserts every line in the thread, so a full
                    // reload (same one ControlReady/Refresh/OnRequestReset all use) is needed here -
                    // there's no in-place JS patch for "this whole sequence's row/bar set changed",
                    // matching this app's "regenerate, don't patch" convention already documented on
                    // page 50711's own OnModifySequence/OnCreateSequence triggers.
                    RefreshPlanningData();
                end;

                trigger OnOpenDayPlanningCard(LineId: Text)
                var
                    DHXDataHandler: Codeunit "DHX Data Handler";
                    LineJson: Text;
                begin
                    DHXDataHandler.ReqAssign_OpenDayPlanningCard(LineId);
                    // Refresh only the edited bar; full reload only if the record is gone.
                    LineJson := DHXDataHandler.ReqAssign_BuildSingleLineJson(LineId);
                    if LineJson = '' then
                        RefreshPlanningData()
                    else
                        CurrPage.DhxScheduler.UpdateDayTaskLine(LineJson);
                end;

                trigger OnDayPlanningBarAction(LineId: Text; Action: Text)
                var
                    DHXDataHandler: Codeunit "DHX Data Handler";
                begin
                    DHXDataHandler.DayPlanningBar_RunByLineId(LineId, Action);
                end;

                trigger OnClearRequestFilter()
                begin
                    JobNoFilter := '';
                    JobTaskNoFilter := '';
                    RefreshPlanningData();
                end;

                trigger OnOpenTaskCard(JobNo: Text; JobTaskNo: Text)
                var
                    JobTask: Record "Job Task";
                begin
                    if JobTask.Get(CopyStr(JobNo, 1, MaxStrLen(JobTask."Job No.")), CopyStr(JobTaskNo, 1, MaxStrLen(JobTask."Job Task No."))) then
                        Page.Run(Page::"Opti Job Task Card", JobTask);
                end;

                trigger OnOpenResourceCard(ResourceId: Text)
                var
                    Resource: Record Resource;
                begin
                    if Resource.Get(CopyStr(ResourceId, 1, MaxStrLen(Resource."No."))) then
                        Page.Run(Page::"Resource Card", Resource);
                end;

                trigger OnOpenCapacity(ResourceId: Text; StartDateTxt: Text; EndDateTxt: Text)
                var
                    DHXDataHandler: Codeunit "DHX Data Handler";
                begin
                    DHXDataHandler.ReqAssign_OpenCapacity(ResourceId, StartDateTxt, EndDateTxt);
                end;

                // Resource-list right-click (standard menu). Period = the board's displayed horizon.
                trigger OnResourceContextAction(ResourceId: Text; Action: Text; StartDateTxt: Text; EndDateTxt: Text)
                var
                    DHXDataHandler: Codeunit "DHX Data Handler";
                    StartDate: Date;
                    EndDate: Date;
                begin
                    if StartDateTxt <> '' then
                        Evaluate(StartDate, StartDateTxt, 9);
                    if EndDateTxt <> '' then
                        Evaluate(EndDate, EndDateTxt, 9);
                    DHXDataHandler.ResourceMenu_Run(ResourceId, Action, StartDate, EndDate);
                end;

                trigger OnRequestReset()
                begin
                    // In-canvas "Reset assignments" button - the ported wrapper.js discards all
                    // unsaved client-side state itself before raising this event; the AL side's
                    // only job is to hand back a completely fresh payload, same as Refresh.
                    RefreshPlanningData();
                end;

                trigger OnChangePeriod(StartDateTxt: Text; EndDateTxt: Text)
                var
                    NewStart: Date;
                    NewEnd: Date;
                begin
                    if (StartDateTxt = '') or (EndDateTxt = '') then
                        exit;
                    if not Evaluate(NewStart, StartDateTxt, 9) then
                        exit;
                    if not Evaluate(NewEnd, EndDateTxt, 9) then
                        exit;
                    PeriodStartOverride := NewStart;
                    PeriodEndOverride := NewEnd;
                    RefreshPlanningData();
                end;

                #region Background-loaded remaining Day Task Lines (Part B pagination)

                /// <summary>
                /// JS-initiated poll (wrapper.js's bounded interval, started by
                /// NotifyDayTaskLinesTaskPending) asking "is a background-task result ready yet?".
                /// This is a normal synchronous trigger call, unlike OnPageBackgroundTaskCompleted -
                /// so calling CurrPage.DhxScheduler.* from here is safe (confirmed live via codeunit
                /// 50713's/50720's identical pattern for the Task Scheduler add-ins: it is NOT
                /// safe from the background-task completion trigger itself).
                /// </summary>
                trigger OnPollDayTaskLinesResult()
                begin
                    if not PendingDayTaskLinesResultAvailable then
                        exit;

                    PendingDayTaskLinesResultAvailable := false;
                    if PendingDayTaskLinesJson <> '' then
                        CurrPage.DhxScheduler.AppendDayTaskLines(PendingDayTaskLinesJson);
                    Clear(PendingDayTaskLinesJson);
                    CurrPage.DhxScheduler.StopDayTaskLinesPolling();
                end;

                #endregion Background-loaded remaining Day Task Lines (Part B pagination)
            }
        }
    }

    // actions
    // {
    //     area(Processing)
    //     {
    //         action(Refresh)
    //         {
    //             Caption = 'Refresh';
    //             ApplicationArea = All;
    //             Image = Refresh;
    //             trigger OnAction()
    //             begin
    //                 RefreshPlanningData();
    //             end;
    //         }
    //     }

    //     area(Promoted)
    //     {
    //         group(Category_Process)
    //         {
    //             Caption = 'Process';
    //             actionref(Refresh_Promoted; Refresh) { }
    //         }
    //     }
    // }

    /// <summary>
    /// Default 30-workday window: StartDate is the Monday of the current week, and EndDate is
    /// the date of the 30th workday counted from that Monday inclusive.
    /// </summary>
    local procedure GetDefaultWindow(var StartDate: Date; var EndDate: Date)
    var
        DayPlanning: Record "Day Planning";
        CurDate: Date;
        WorkdaysCounted: Integer;
        EarliestDate: Date;
        LatestDate: Date;
    begin
        StartDate := Today() - (Date2DWY(Today(), 1) - 1);

        if JobNoFilter <> '' then begin
            DayPlanning.SetCurrentKey("Plan Date");
            DayPlanning.SetRange("Job No.", JobNoFilter);
            if JobTaskNoFilter <> '' then
                DayPlanning.SetRange("Job Task No.", JobTaskNoFilter);
            DayPlanning.SetFilter("Plan Date", '<>%1', 0D);
            if DayPlanning.FindFirst() then begin
                EarliestDate := DayPlanning."Plan Date";
                if EarliestDate < StartDate then
                    StartDate := EarliestDate - (Date2DWY(EarliestDate, 1) - 1);
            end;
            if DayPlanning.FindLast() then
                LatestDate := DayPlanning."Plan Date";
        end;

        CurDate := StartDate;
        WorkdaysCounted := 1;

        while WorkdaysCounted < 30 do begin
            CurDate += 1;
            if IsWorkday(CurDate) then
                WorkdaysCounted += 1;
        end;

        EndDate := CurDate;
        if LatestDate > EndDate then
            EndDate := LatestDate;

        if (PeriodStartOverride <> 0D) and (PeriodEndOverride >= PeriodStartOverride) then begin
            StartDate := PeriodStartOverride;
            EndDate := PeriodEndOverride;
        end;
    end;

    local procedure IsWorkday(D: Date): Boolean
    begin
        // Date2DWY(.., 1) returns the day number within the week, 1=Monday .. 7=Sunday.
        exit(Date2DWY(D, 1) < 6);
    end;

    /// <summary>
    /// Fires when a Page Background Task enqueued via EnqueueDayTaskLinesBackgroundTask finishes.
    /// TaskId is compared against DayTaskLinesTaskId (overwritten by every new enqueue) so a
    /// result from a superseded reload is discarded - same TaskId-based staleness check as
    /// codeunit 50713's resource-panel flow and page 50621's Task Scheduler sections flow.
    /// Unlike those two, this page has no Next/Prev/filter navigation yet (RefreshPlanningData
    /// always rebuilds the same current-week-plus-30-workday window) - so the TaskId check alone
    /// is a sufficient staleness guard here; there is no separate "did the displayed period/filter
    /// move on" re-check to duplicate.
    /// </summary>
    trigger OnPageBackgroundTaskCompleted(TaskId: Integer; Results: Dictionary of [Text, Text])
    begin
        if TaskId <> DayTaskLinesTaskId then
            exit;

        // NOTE: does NOT call CurrPage.DhxScheduler.* here - confirmed live that BC Server rejects
        // any control add-in callback issued directly from this trigger (see codeunit 50713's/
        // codeunit 50720's identical comment for the Task Scheduler add-ins). Stash into a
        // plain AL var instead; OnPollDayTaskLinesResult (JS-initiated, via wrapper.js's bounded
        // poll loop kicked off by NotifyDayTaskLinesTaskPending) is what actually pushes this into
        // the control add-in, from a normal synchronous call stack.
        if Results.ContainsKey('dayTaskLinesJson') then
            PendingDayTaskLinesJson := Results.Get('dayTaskLinesJson');
        PendingDayTaskLinesResultAvailable := (PendingDayTaskLinesJson <> '') and (PendingDayTaskLinesJson <> '[]');
    end;

    trigger OnPageBackgroundTaskError(TaskId: Integer; ErrorCode: Text; ErrorText: Text; ErrorCallStack: Text; var IsHandled: Boolean)
    var
        DayTaskLinesLoadErrorNotification: Notification;
    begin
        if TaskId <> DayTaskLinesTaskId then
            exit;

        IsHandled := true;
        // A notification is allowed here (unlike a raw Message/UI render) - surface the failure
        // without blocking the board; the first page already rendered successfully.
        DayTaskLinesLoadErrorNotification.Message := StrSubstNo('Loading the remaining Request/Assignment Board data failed: %1', ErrorText);
        DayTaskLinesLoadErrorNotification.Send();
    end;

    procedure SetJobFilter(NewJobNo: Code[20])
    begin
        JobNoFilter := NewJobNo;
    end;

    procedure SetJobTaskFilter(NewJobNo: Code[20]; NewJobTaskNo: Code[20])
    begin
        JobNoFilter := NewJobNo;
        JobTaskNoFilter := NewJobTaskNo;
    end;

    var
        JobNoFilter: Code[20];
        JobTaskNoFilter: Code[20];
        PeriodStartOverride: Date;
        PeriodEndOverride: Date;
        DayTaskLinesTaskId: Integer; // TaskId of the most recently enqueued day-task-lines background task; OnPageBackgroundTaskCompleted/Error discard any result whose TaskId doesn't match (superseded by a later reload)
        PendingDayTaskLinesJson: Text; // set by OnPageBackgroundTaskCompleted, delivered into the control add-in by OnPollDayTaskLinesResult (see that trigger's comment for why the split is necessary)
        PendingDayTaskLinesResultAvailable: Boolean;

    /// <summary>
    /// Shared rebuild-and-push routine - the single place that calls
    /// ReqAssign_BuildPlanningDataJson_Paged and SetPlanningData. Called by ControlReady, the
    /// Refresh action, and the OnRequestReset trigger (the in-canvas "Reset assignments" button) -
    /// all three want the exact same fresh current-week-plus-30-workday payload, so none of them
    /// duplicate this logic themselves.
    ///
    /// Only the first DayTaskLinesPageSize-worth of whole sequenceKey groups is built and rendered
    /// synchronously here (Part B.2) - cuts the client-side JSON.parse/model-build/DHTMLX-ingest
    /// cost for first paint on the ~7,000-row real dataset this board can carry; whatever whole
    /// sequenceKey groups didn't fit are fetched off the interactive request path by
    /// EnqueueDayTaskLinesBackgroundTask and appended once ready (OnPollDayTaskLinesResult ->
    /// AppendDayTaskLines) - a no-op enqueue when everything already fit on the first page.
    /// </summary>
    local procedure RefreshPlanningData()
    var
        DHXDataHandler: Codeunit "DHX Data Handler";
        StartDate: Date;
        EndDate: Date;
        Window: Dialog;
        LoadingLbl: Label 'Loading Scheduler data...\n#1######################';
        PlanningDataJson: Text;
        RemainingSequenceKeys: Text;
        DayTaskLinesPageSize: Integer;
    begin
        GetDefaultWindow(StartDate, EndDate);

        if GuiAllowed() then
            Window.Open(LoadingLbl);

        // Originally set to 1,200 (~17% of the measured 7,004-row real dataset) per docs/
        // RequestAssignmentBoard-Performance-PageBackgroundTask-Enhancement.pdf's Verification
        // section. Reduced to 400 because boards whose total dayTaskLines only slightly exceed
        // 1,200 (observed case: 1,209 total lines) were still pushing nearly the whole dataset
        // through this single synchronous call, leaving almost nothing for the background/poll
        // path (EnqueueDayTaskLinesBackgroundTask / "ReqAssign BG Day Task Lines" /
        // OnPollDayTaskLinesResult) to pick up. That large a synchronous JSON build/transfer/parse
        // is exactly the slow single control-add-in call pattern Microsoft's control add-in
        // performance guidance warns triggers BC's "reduced functionality" / unhealthy add-in
        // warning. 400 keeps a meaningful synchronous-payload reduction for boards just above the
        // old threshold, routing the rest through the background/poll path instead.
        DayTaskLinesPageSize := 400;
        DHXDataHandler.ReqAssign_SetJobTaskFilter(JobNoFilter, JobTaskNoFilter);
        PlanningDataJson := DHXDataHandler.ReqAssign_BuildPlanningDataJson_Paged(StartDate, EndDate, DayTaskLinesPageSize, RemainingSequenceKeys);

        if GuiAllowed() then
            Window.Update(1, 'Rendering...');
        CurrPage.DhxScheduler.SetPlanningData(PlanningDataJson);

        EnqueueDayTaskLinesBackgroundTask(StartDate, EndDate, RemainingSequenceKeys);

        if GuiAllowed() then
            Window.Close();
    end;

    /// <summary>
    /// Enqueues codeunit "ReqAssign BG Day Task Lines" to build whatever whole sequenceKey groups
    /// didn't fit on the first paginated page (RemainingSequenceKeys) - a no-op when
    /// RemainingSequenceKeys is blank (the whole window already fit). Returns immediately;
    /// OnPageBackgroundTaskCompleted applies the result once ready, via OnPollDayTaskLinesResult's
    /// poll delivery.
    /// </summary>
    local procedure EnqueueDayTaskLinesBackgroundTask(pStartDate: Date; pEndDate: Date; RemainingSequenceKeys: Text)
    var
        TaskParameters: Dictionary of [Text, Text];
        NewTaskId: Integer;
    begin
        if RemainingSequenceKeys = '' then
            exit; // everything already fit on the first page - nothing to background-load

        TaskParameters.Add('StartDate', Format(pStartDate, 0, '<Year4>-<Month,2>-<Day,2>'));
        TaskParameters.Add('EndDate', Format(pEndDate, 0, '<Year4>-<Month,2>-<Day,2>'));
        TaskParameters.Add('RemainingSequenceKeys', RemainingSequenceKeys);

        CurrPage.EnqueueBackgroundTask(NewTaskId, Codeunit::"ReqAssign BG Day Task Lines", TaskParameters, 30000, PageBackgroundTaskErrorLevel::Warning);
        DayTaskLinesTaskId := NewTaskId;
        PendingDayTaskLinesResultAvailable := false; // any earlier not-yet-delivered result is now stale
        CurrPage.DhxScheduler.NotifyDayTaskLinesTaskPending(); // (re)start wrapper.js's bounded poll loop - normal synchronous call, safe here
    end;
}
