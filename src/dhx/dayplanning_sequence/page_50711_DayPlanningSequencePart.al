/// <summary>
/// FastTab part hosting the "Day Planning Sequence" DHTMLX timeline add-in - one row per
/// (Job No., Job Task No., Skill, Sequence No.) "sequence" thread of table 50610 "Day Planning"
/// lines. No SourceTable (matches page 50707/50708's CardPart-hosting-a-usercontrol-directly
/// convention in this repo - see those pages' own doc comments for why PageType = Card is not
/// usable inside a part()). Context (Job No./Job Task No.) is pushed in via SetContext, the same
/// pattern page 50638 "Resource Week View Part" already uses, called from the host card's own
/// OnAfterGetCurrRecord.
/// </summary>
page 50711 "Day Planning Sequence Part"
{
    PageType = CardPart;
    ApplicationArea = All;
    Caption = 'Day Planning Sequence';

    layout
    {
        area(Content)
        {
            usercontrol(DhxSequence; DHXDayPlanningSequenceAddin)
            {
                ApplicationArea = All;

                trigger ControlReady()
                var
                    SectionsJsonTxt: Text;
                    EventsJsonTxt: Text;
                    SkillsJsonTxt: Text;
                    TemplatesJsonTxt: Text;
                    EarliestDate: Date;
                    LatestDate: Date;
                begin
                    ControlIsReady := true;
                    if (JobNo = '') or (JobTaskNo = '') then
                        exit;

                    DayPlanningSequenceMgt.BuildSectionsAndEventsJson(JobNo, JobTaskNo, SectionsJsonTxt, EventsJsonTxt, EarliestDate, LatestDate);
                    SkillsJsonTxt := DayPlanningSequenceMgt.BuildSkillsJson();
                    TemplatesJsonTxt := DayPlanningSequenceMgt.BuildTemplatesJson();

                    CurrPage.DhxSequence.Init(SectionsJsonTxt, SkillsJsonTxt, TemplatesJsonTxt, EarliestDate, LatestDate);
                    PushNewSequenceDefaults();
                    CurrPage.DhxSequence.LoadData(EventsJsonTxt);
                    CurrPage.DhxSequence.SetFloatingSequences(DayPlanningSequenceMgt.BuildFloatingSequencesJson(JobNo, JobTaskNo, ''));
                    PushHolidaysData(EarliestDate, LatestDate);
                    CurrPage.DhxSequence.SetDayOffColors(VisualDefaultSettings.GetWeekendColor(), VisualDefaultSettings.GetHolidayColor());
                    // Hover/tooltip popup background/font colour - codeunit 50609's
                    // GetTooltipBackgroundColor/GetTooltipFontColor.
                    CurrPage.DhxSequence.SetTooltipColors(VisualDefaultSettings.GetTooltipBackgroundColor(), VisualDefaultSettings.GetTooltipFontColor());
                    CurrPage.DhxSequence.SetTooltipDelay(VisualDefaultSettings.GetTooltipDelayMs());
                end;

                /// <summary>
                /// "New sequence" - payloadJson: {skill, template, excludedWeekdays (CSV "1,6,7"),
                /// startDate ("yyyy-MM-dd"), endDate}. Always a full RefreshTimeline afterward, per
                /// this app's "regenerate, don't patch" convention for anything that changes row
                /// structure (matches src/dhx/projectschedule's OnDragCreateDayPlanning/OnFilterIconClick).
                /// </summary>
                trigger OnCreateSequence(payloadJson: Text)
                var
                    PayloadJObj: JsonObject;
                    JToken: JsonToken;
                    SkillCode: Code[10];
                    TemplateCode: Code[20];
                    ExcludedWeekdaysCsv: Text;
                    StartDate: Date;
                    EndDate: Date;
                begin
                    PayloadJObj.ReadFrom(payloadJson);
                    if PayloadJObj.Get('skill', JToken) then
                        SkillCode := CopyStr(JToken.AsValue().AsText(), 1, MaxStrLen(SkillCode));
                    if PayloadJObj.Get('template', JToken) then
                        TemplateCode := CopyStr(JToken.AsValue().AsText(), 1, MaxStrLen(TemplateCode));
                    if PayloadJObj.Get('excludedWeekdays', JToken) then
                        ExcludedWeekdaysCsv := JToken.AsValue().AsText();
                    if PayloadJObj.Get('startDate', JToken) then
                        StartDate := ParseIsoDate(JToken.AsValue().AsText());
                    if PayloadJObj.Get('endDate', JToken) then
                        EndDate := ParseIsoDate(JToken.AsValue().AsText());

                    if (SkillCode = '') or (StartDate = 0D) or (EndDate = 0D) then
                        exit;

                    DayPlanningSequenceMgt.GenerateSequence(JobNo, JobTaskNo, SkillCode, TemplateCode, StartDate, EndDate, ExcludedWeekdaysCsv, WorkOrderNo);
                    RefreshTimeline();
                    // A new sequence can widen the parent Job Task's PlannedStartDate/PlannedEndDate
                    // (see codeunit 50695's ExtendJobTaskPlannedPeriod) via a separate Record variable,
                    // not through the host card's own bound Rec - so the host's header fields
                    // (Planned Start/End Date, Duration) would otherwise stay stale until the card is
                    // reopened. CurrPage.Update(false) here reloads the whole open card (this Part's
                    // host), not just this Part, the same way any other page-bound field refresh works.
                    CurrPage.Update(false);
                end;

                /// <summary>
                /// "Modify sequence" - payloadJson adds sequenceNo to OnCreateSequence's shape.
                /// </summary>
                trigger OnModifySequence(payloadJson: Text)
                var
                    PayloadJObj: JsonObject;
                    JToken: JsonToken;
                    SkillCode: Code[10];
                    TemplateCode: Code[20];
                    ExcludedWeekdaysCsv: Text;
                    StartDate: Date;
                    EndDate: Date;
                    SequenceNo: Integer;
                begin
                    PayloadJObj.ReadFrom(payloadJson);
                    if PayloadJObj.Get('skill', JToken) then
                        SkillCode := CopyStr(JToken.AsValue().AsText(), 1, MaxStrLen(SkillCode));
                    if PayloadJObj.Get('sequenceNo', JToken) then
                        SequenceNo := JToken.AsValue().AsInteger();
                    if PayloadJObj.Get('template', JToken) then
                        TemplateCode := CopyStr(JToken.AsValue().AsText(), 1, MaxStrLen(TemplateCode));
                    if PayloadJObj.Get('excludedWeekdays', JToken) then
                        ExcludedWeekdaysCsv := JToken.AsValue().AsText();
                    if PayloadJObj.Get('startDate', JToken) then
                        StartDate := ParseIsoDate(JToken.AsValue().AsText());
                    if PayloadJObj.Get('endDate', JToken) then
                        EndDate := ParseIsoDate(JToken.AsValue().AsText());

                    if (SkillCode = '') or (SequenceNo = 0) or (StartDate = 0D) or (EndDate = 0D) then
                        exit;

                    DayPlanningSequenceMgt.RegenerateSequence(JobNo, JobTaskNo, SkillCode, SequenceNo, TemplateCode, StartDate, EndDate, ExcludedWeekdaysCsv, WorkOrderNo);
                    RefreshTimeline();
                    // See the matching comment in OnCreateSequence above - a regenerated sequence can
                    // likewise widen the parent Job Task's planned period, so the host card needs the
                    // same refresh.
                    CurrPage.Update(false);
                end;

                trigger OnExecuteSequence(PayloadJson: Text)
                begin
                    if (JobNo = '') or (JobTaskNo = '') then
                        exit;
                    if not DayPlanningSequenceMgt.ExecuteSequenceSelection(PayloadJson, JobNo, JobTaskNo) then begin
                        CurrPage.DhxSequence.CancelSequence();
                        exit;
                    end;
                    CurrPage.DhxSequence.SequenceExecuted();
                    RefreshTimeline();
                    CurrPage.Update(false);
                end;

                trigger OnLookupSequenceResource()
                var
                    Resource: Record Resource;
                    ResourceList: Page "Resource List";
                begin
                    Resource.SetRange(Blocked, false);
                    ResourceList.SetTableView(Resource);
                    ResourceList.LookupMode(true);
                    if ResourceList.RunModal() = Action::LookupOK then begin
                        ResourceList.GetRecord(Resource);
                        CurrPage.DhxSequence.SetSequenceResource(Resource."No.");
                    end;
                end;

                trigger OnEventChanged(eventId: Text; eventData: Text)
                begin
                    DayPlanningSequenceMgt.UpdateEventFromJson(eventId, eventData);
                    RefreshTimeline();
                end;

                trigger OnEventCreated(eventData: Text)
                begin
                    DayPlanningSequenceMgt.CreateEventFromJson(JobNo, JobTaskNo, WorkOrderNo, eventData);
                    RefreshTimeline();
                    CurrPage.Update(false); // may widen the host Job Task's planned period
                end;

                trigger OnEventDeleted(eventId: Text)
                begin
                    DayPlanningSequenceMgt.DeleteEventById(eventId);
                    RefreshTimeline();
                end;

                trigger OnEventDblClick(eventId: Text; eventData: Text)
                begin
                    DayPlanningSequenceMgt.OpenDayPlanningCardByEventId(eventId);
                    RefreshTimeline();
                end;

                trigger OnOpenFocus()
                var
                    SequencePage: Page "Day Planning Sequence";
                begin
                    if (JobNo = '') or (JobTaskNo = '') then
                        exit;
                    SequencePage.SetContext(JobNo, JobTaskNo, '');
                    SequencePage.SetScopeFilters(JobNo, JobTaskNo, '');
                    SequencePage.SetNoPeriodFilter(); // all data, positioned on today - same as the FastTab
                    SequencePage.RunModal();
                end;

                trigger OnOpenAssignmentBoard(jobNo: Text; jobTaskNo: Text)
                var
                    ReqAssignBoard: Page "DHX Request Assignment Board";
                begin
                    ReqAssignBoard.SetJobTaskFilter(CopyStr(jobNo, 1, 20), CopyStr(jobTaskNo, 1, 20));
                    ReqAssignBoard.RunModal();
                end;

                trigger OnEventContextMenu(eventId: Text; action: Text)
                begin
                    DayPlanningSequenceMgt.HandleBarContextMenu(eventId, action);
                    RefreshTimeline();
                end;
            }
        }
    }

    var
        DayPlanningSequenceMgt: Codeunit "Day Planning Sequence Mgt.";
        VisualDefaultSettings: Codeunit "Visual Default Settings";
        JobNo: Code[20];
        JobTaskNo: Code[20];
        WorkOrderNo: Code[20];
        ControlIsReady: Boolean;

    /// <summary>
    /// Pushes Job No./Job Task No. context from the host card page, plus an optional Work Order
    /// No. to stamp onto newly-created/regenerated lines (table 50610 field 55). Blank is valid
    /// and expected when hosted from the Job Task card (page_50618_JobTaskCard_Project.al) - a
    /// task can span multiple work orders there, so there's no single value to pass. When hosted
    /// from the Workorder Card (Pag50662.WorkorderCard.al) the real Rec."Work Order No." is
    /// passed, so lines created/regenerated here also show up on that card's "Day Plannings"
    /// fasttab (page 50676), which filters on "Work Order No.". On first load (before ControlReady
    /// has fired) this just stores the context - ControlReady itself reads it to build the initial
    /// payload, same call-order precedent as page 50638's own SetContext. On a re-entry (context
    /// changing on an already-live control), it also pushes fresh data immediately via
    /// RefreshTimeline.
    /// </summary>
    procedure SetContext(NewJobNo: Code[20]; NewJobTaskNo: Code[20]; NewWorkOrderNo: Code[20])
    begin
        JobNo := NewJobNo;
        JobTaskNo := NewJobTaskNo;
        WorkOrderNo := NewWorkOrderNo;
        if ControlIsReady then
            RefreshTimeline();
    end;

    local procedure RefreshTimeline()
    var
        SectionsJsonTxt: Text;
        EventsJsonTxt: Text;
        EarliestDate: Date;
        LatestDate: Date;
    begin
        if not ControlIsReady then
            exit;
        if (JobNo = '') or (JobTaskNo = '') then
            exit;

        DayPlanningSequenceMgt.BuildSectionsAndEventsJson(JobNo, JobTaskNo, SectionsJsonTxt, EventsJsonTxt, EarliestDate, LatestDate);
        CurrPage.DhxSequence.RefreshTimeline(SectionsJsonTxt, EventsJsonTxt, EarliestDate, LatestDate);
        CurrPage.DhxSequence.SetFloatingSequences(DayPlanningSequenceMgt.BuildFloatingSequencesJson(JobNo, JobTaskNo, ''));
        PushHolidaysData(EarliestDate, LatestDate);
        PushNewSequenceDefaults();
    end;

    /// <summary>
    /// "New sequence" defaults: Skill = Daily Optimizer Setup."Default Skill"; Work-Hour Template =
    /// Job Task."Work Hour Template", else Daily Optimizer Setup."Work hour Template".
    /// </summary>
    local procedure PushNewSequenceDefaults()
    var
        DailyOptimizerSetup: Record "Daily Optimizer Setup";
        JobTask: Record "Job Task";
        TemplateCode: Code[20];
    begin
        if DailyOptimizerSetup.Get() then;
        if JobTask.Get(JobNo, JobTaskNo) then
            TemplateCode := JobTask."Work Hour Template";
        if TemplateCode = '' then
            TemplateCode := DailyOptimizerSetup."Work hour Template";
        CurrPage.DhxSequence.SetNewSequenceDefaults(DailyOptimizerSetup."Default Skill", TemplateCode);
    end;

    /// <summary>
    /// Same day-off/holiday shading as the Gantt add-in (src/dhx/ganttdemo2): reuses
    /// Codeunit "GanttChartDataHandler".GetHolidaysAsJson (already generic - Base Calendar driven,
    /// not Gantt-specific) so both add-ins render identical colors from the identical source data,
    /// instead of re-deriving calendar-exception logic here. Windowed to [AnchorDate, EndDate] -
    /// EndDate is now the caller's actual latest Plan Date (see codeunit 50695's LatestDate),
    /// matching whatever span this timeline itself dynamically renders, rather than the old
    /// hard-coded +31D window (that fixed window was exactly the same cutoff bug this whole
    /// dynamic-span change fixes). Falls back to AnchorDate+31D only when EndDate is blank (e.g.
    /// no data yet), same as the old default. AnchorDate itself falls back to Today() when there's
    /// no data yet (EarliestDate = 0D), same fallback Init/RefreshTimeline already apply to the
    /// scheduler's own anchor.
    /// </summary>
    local procedure PushHolidaysData(AnchorDate: Date; EndDate: Date)
    var
        GanttChartDataHandler: Codeunit "GanttChartDataHandler";
        HolidaysJsonTxt: Text;
    begin
        if AnchorDate = 0D then
            AnchorDate := Today();
        if EndDate = 0D then
            EndDate := CalcDate('<+31D>', AnchorDate);
        HolidaysJsonTxt := GanttChartDataHandler.GetHolidaysAsJson(AnchorDate, EndDate);
        CurrPage.DhxSequence.LoadHolidaysData(HolidaysJsonTxt);
    end;

    /// <summary>
    /// Parses a "yyyy-MM-dd" text (the format an HTML &lt;input type="date"&gt; always serializes
    /// to, regardless of the browser's display locale) into a Date, without relying on Evaluate's
    /// session-region-dependent text parsing. Returns 0D for anything that doesn't parse cleanly.
    /// </summary>
    local procedure ParseIsoDate(IsoDateTxt: Text): Date
    var
        Parts: List of [Text];
        YearNo: Integer;
        MonthNo: Integer;
        DayNo: Integer;
    begin
        if IsoDateTxt = '' then
            exit(0D);
        Parts := IsoDateTxt.Split('-');
        if Parts.Count() <> 3 then
            exit(0D);
        if not Evaluate(YearNo, Parts.Get(1)) then
            exit(0D);
        if not Evaluate(MonthNo, Parts.Get(2)) then
            exit(0D);
        if not Evaluate(DayNo, Parts.Get(3)) then
            exit(0D);
        exit(DMY2Date(DayNo, MonthNo, YearNo));
    end;
}
