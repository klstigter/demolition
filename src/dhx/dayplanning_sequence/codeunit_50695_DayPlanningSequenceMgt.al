/// <summary>
/// Business logic for "Day Planning Sequence" (control add-in page 50711): assigns/repairs the
/// small-ordinal "Sequence No." field on table 50610 "Day Planning" (row/thread identity =
/// (Job No., Job Task No., Skill, Sequence No.)), and generates/regenerates a whole thread of Day
/// Planning lines across a date range in one batch. Also hosts the JS-event-driven single-bar
/// CRUD helpers for the add-in (drag/resize/delete), mirroring codeunit 50604 "DHX Data
/// Handler"'s event-id convention: "|"-delimited text, here "JobNo|JobTaskNo|DayLineNo".
/// </summary>
codeunit 50695 "Day Planning Sequence Mgt."
{
    var
        OnlySectionKeys: List of [Text];

    /// <summary>Date range of the "Open Sequences" action: the current week (from Monday) plus the next 7 weeks.</summary>
    procedure GetOpenSequencesPeriod(var PeriodFrom: Date; var PeriodTo: Date)
    begin
        PeriodFrom := CalcDate('<-CW>', Today());
        PeriodTo := CalcDate('<CW+7W>', Today());
    end;

    /// <summary>
    /// Ensures DayPlanning."Sequence No." is a small ordinal (1, 2, 3, ...) that no OTHER Day
    /// Planning line for the same [Job No., Job Task No., Skill, Plan Date] already holds. Called
    /// from table 50610's OnInsert/OnModify whenever Skill is non-blank - safe to call repeatedly
    /// (idempotent no-op when the current value has no conflict), and never Inserts/Modifies any
    /// record itself (only mutates Rec's own in-memory field), so it cannot recurse.
    /// Contract: "Sequence No." must be non-zero whenever Skill &lt;&gt; '' (also while "Plan Date" is
    /// still 0D; the number is kept when the date is filled in, unless it then conflicts) - see
    /// test/DayPlanningSequenceNo.Test.Codeunit.al. Temporary records are never numbered.
    /// </summary>
    procedure CalcSequence(var DayPlanning: Record "Day Planning")
    var
        OtherDayPlanning: Record "Day Planning";
        Candidate: Integer;
    begin
        if DayPlanning.IsTemporary() or (DayPlanning.Skill = '') then
            exit;

        OtherDayPlanning.SetRange("Job No.", DayPlanning."Job No.");
        OtherDayPlanning.SetRange("Job Task No.", DayPlanning."Job Task No.");
        OtherDayPlanning.SetRange(Skill, DayPlanning.Skill);
        OtherDayPlanning.SetRange("Plan Date", DayPlanning."Plan Date");
        OtherDayPlanning.SetFilter("Day Line No.", '<>%1', DayPlanning."Day Line No.");
        if DayPlanning."Sequence No." <> 0 then begin
            OtherDayPlanning.SetRange("Sequence No.", DayPlanning."Sequence No.");
            if OtherDayPlanning.IsEmpty() then
                exit; // current value has no conflict, keep it
            OtherDayPlanning.SetRange("Sequence No."); // clear filter, fall through to reassignment
        end;

        Candidate := 1;
        OtherDayPlanning.SetRange("Sequence No.", Candidate);
        while not OtherDayPlanning.IsEmpty() do begin
            Candidate += 1;
            OtherDayPlanning.SetRange("Sequence No.", Candidate);
        end;
        DayPlanning."Sequence No." := Candidate;
    end;

    // Insert/Modify/ModifyAll without RunTrigger skip table 50610's OnInsert/OnModify, but the table
    // events still fire. Only a missing (0) number is filled here: a caller's own number is kept.
    [EventSubscriber(ObjectType::Table, Database::"Day Planning", OnBeforeInsertEvent, '', false, false)]
    local procedure FillSequenceNoOnBeforeInsert(var Rec: Record "Day Planning"; RunTrigger: Boolean)
    begin
        if (not RunTrigger) and (Rec."Sequence No." = 0) then
            CalcSequence(Rec);
    end;

    [EventSubscriber(ObjectType::Table, Database::"Day Planning", OnBeforeModifyEvent, '', false, false)]
    local procedure FillSequenceNoOnBeforeModify(var Rec: Record "Day Planning"; RunTrigger: Boolean)
    begin
        if (not RunTrigger) and (Rec."Sequence No." = 0) then
            CalcSequence(Rec);
    end;

    /// <summary>
    /// Batch-creates a brand new "sequence" thread: picks the lowest Sequence No. used by neither
    /// Day Planning nor Floating Request for [Job No., Job Task No., Skill] on any date, so it
    /// never fills an existing sequence (that is "Modify sequence"), then inserts one Day Planning line per surviving
    /// calendar date (excluded weekdays and inactive Work-Hour-Template/calendar days are
    /// skipped). Returns the assigned Sequence No.
    /// </summary>
    procedure GenerateSequence(JobNo: Code[20]; JobTaskNo: Code[20]; SkillCode: Code[10]; WorkHourTemplateCode: Code[20]; StartDate: Date; EndDate: Date; ExcludedWeekdaysCsv: Text; WorkOrderNo: Code[20]): Integer
    var
        WorkHourTemplate: Record "Work-Hour Template";
        DayPlanningMgt: Codeunit "Day Plannings Mgt.";
        FloatingRequestMgt: Codeunit "Floating Request Mgt.";
        SequenceNo: Integer;
        d: Date;
        ActualMinDate: Date;
        ActualMaxDate: Date;
    begin
        SequenceNo := FloatingRequestMgt.GetNextFreeSequenceNo(JobNo, JobTaskNo, SkillCode);
        if WorkHourTemplateCode <> '' then
            WorkHourTemplate.Get(WorkHourTemplateCode);

        d := StartDate;
        while d <= EndDate do begin
            if not IsWeekdayExcluded(ExcludedWeekdaysCsv, Date2DWY(d, 1)) then
                if DayPlanningMgt.IsActiveWorkDay(WorkHourTemplateCode, d) then begin
                    InsertSequenceLine(JobNo, JobTaskNo, SkillCode, SequenceNo, WorkHourTemplate, d, WorkOrderNo);
                    if ActualMinDate = 0D then
                        ActualMinDate := d;
                    ActualMaxDate := d;
                end;
            d := CalcDate('<+1D>', d);
        end;

        ExtendJobTaskPlannedPeriod(JobNo, JobTaskNo, ActualMinDate, ActualMaxDate);
        exit(SequenceNo);
    end;

    /// <summary>
    /// Regenerates an EXISTING sequence thread in place: deletes every current Day Planning line
    /// for [Job No., Job Task No., Skill, Sequence No.] (respecting the table's OnDelete guard -
    /// TestField("Assigned Hours",0)/TestField("Realized Hours",0) - so a line with
    /// assigned/realized hours makes this error out rather than silently skip), then re-runs the
    /// same date-iteration/insert logic as GenerateSequence but FORCES the same Sequence No. for
    /// row continuity. Since step 1 already cleared every prior occupant of that number for this
    /// Job/Task/Skill, CalcSequence (fired from Day Planning's own OnInsert) will find no conflict
    /// and keep it - unless a different, unrelated generation batch already occupies that exact
    /// number on one particular overlapping date, in which case CalcSequence bumps just that one
    /// date's line to a different free number. That is correct, intentional behavior per spec.
    /// </summary>
    procedure RegenerateSequence(JobNo: Code[20]; JobTaskNo: Code[20]; SkillCode: Code[10]; SequenceNo: Integer; WorkHourTemplateCode: Code[20]; StartDate: Date; EndDate: Date; ExcludedWeekdaysCsv: Text; WorkOrderNo: Code[20])
    var
        DayPlanning: Record "Day Planning";
        WorkHourTemplate: Record "Work-Hour Template";
        DayPlanningMgt: Codeunit "Day Plannings Mgt.";
        d: Date;
        ActualMinDate: Date;
        ActualMaxDate: Date;
    begin
        DayPlanning.SetRange("Job No.", JobNo);
        DayPlanning.SetRange("Job Task No.", JobTaskNo);
        DayPlanning.SetRange(Skill, SkillCode);
        DayPlanning.SetRange("Sequence No.", SequenceNo);
        if DayPlanning.FindSet(true) then
            repeat
                DayPlanning.Delete(true);
            until DayPlanning.Next() = 0;
        if WorkHourTemplateCode <> '' then
            WorkHourTemplate.Get(WorkHourTemplateCode);

        d := StartDate;
        while d <= EndDate do begin
            if not IsWeekdayExcluded(ExcludedWeekdaysCsv, Date2DWY(d, 1)) then
                if DayPlanningMgt.IsActiveWorkDay(WorkHourTemplateCode, d) then begin
                    InsertSequenceLine(JobNo, JobTaskNo, SkillCode, SequenceNo, WorkHourTemplate, d, WorkOrderNo);
                    if ActualMinDate = 0D then
                        ActualMinDate := d;
                    ActualMaxDate := d;
                end;
            d := CalcDate('<+1D>', d);
        end;

        ExtendJobTaskPlannedPeriod(JobNo, JobTaskNo, ActualMinDate, ActualMaxDate);
    end;

    procedure ExecuteSequenceSelection(PayloadJson: Text; ContextJobNo: Code[20]; ContextJobTaskNo: Code[20]): Boolean
    var
        DayPlanning: Record "Day Planning";
        Payload: JsonObject;
        Pattern: JsonObject;
        Lines: JsonObject;
        Token: JsonToken;
        JobNo: Code[20];
        JobTaskNo: Code[20];
        SkillCode: Code[10];
        ActionName: Text;
        EventId: Text;
        EventIds: List of [Text];
        LineJobNo: Code[20];
        LineJobTaskNo: Code[20];
        ResourceNo: Code[20];
        SequenceNo: Integer;
        DayLineNo: Integer;
        AssignedSide: Boolean;
        ExpectedDate: Date;
    begin
        if not Payload.ReadFrom(PayloadJson) then
            Error('The Sequence selection is invalid.');
        ParseSectionId(SequenceSelectionValue(Payload, 'section').AsText(), JobNo, JobTaskNo, SkillCode, SequenceNo);
        if (JobNo = '') or (JobTaskNo = '') or (SkillCode = '') or (SequenceNo <= 0) then
            Error('Select a Sequence.');
        if ((ContextJobNo <> '') and (ContextJobNo <> JobNo)) or
           ((ContextJobTaskNo <> '') and (ContextJobTaskNo <> JobTaskNo))
        then
            Error('The selected Sequence is outside this Project Task.');

        ActionName := SequenceSelectionValue(Payload, 'action').AsText();
        // Asked once for the whole selection, before any line is locked or changed.
        if ActionName = 'resource' then
            if not ConfirmSequenceResourceSkill(CopyStr(SequenceSelectionValue(Payload, 'resource').AsText(), 1, MaxStrLen(ResourceNo)), SkillCode) then
                exit(false);
        DayPlanning.LockTable();
        DayPlanning.SetRange("Job No.", JobNo);
        DayPlanning.SetRange("Job Task No.", JobTaskNo);
        DayPlanning.SetRange(Skill, SkillCode);
        DayPlanning.SetRange("Sequence No.", SequenceNo);
        if not DayPlanning.FindFirst() then
            Error('The selected Sequence no longer exists.');

        if ActionName = 'add' then begin
            AddSelectedSequenceDates(DayPlanning, Payload);
            exit(true);
        end;

        if not (ActionName in ['times', 'resource', 'delete']) then
            Error('Select a valid Sequence action.');
        AssignedSide := SequenceSelectionValue(Payload, 'assigned').AsBoolean();
        if ActionName = 'times' then begin
            Payload.Get('pattern', Token);
            Pattern := Token.AsObject();
        end;
        if ActionName = 'resource' then begin
            ResourceNo := CopyStr(SequenceSelectionValue(Payload, 'resource').AsText(), 1, MaxStrLen(ResourceNo));
            if ResourceNo = '' then
                Error('Select a Resource.');
        end;
        Payload.Get('lines', Token);
        Lines := Token.AsObject();
        EventIds := Lines.Keys();
        if EventIds.Count() = 0 then
            Error('Select at least one existing Time Slot.');

        foreach EventId in EventIds do begin
            ParseEventId(EventId, LineJobNo, LineJobTaskNo, DayLineNo);
            if (LineJobNo <> JobNo) or (LineJobTaskNo <> JobTaskNo) then
                Error('A selected line is outside the Sequence.');
            if not DayPlanning.Get(JobNo, JobTaskNo, DayLineNo) then
                Error('A selected Day Planning line no longer exists.');
            if not Evaluate(ExpectedDate, SequenceSelectionValue(Lines, EventId).AsText(), 9) then
                Error('A selected date is invalid.');
            if (DayPlanning.Skill <> SkillCode) or (DayPlanning."Sequence No." <> SequenceNo) or
               (DayPlanning."Plan Date" <> ExpectedDate)
            then
                Error('A selected Day Planning line has moved. Refresh the Sequence and select again.');

            case ActionName of
                'delete':
                    DayPlanning.Delete(true);
                'times':
                    UpdateSelectedSequenceTimes(DayPlanning, AssignedSide, Pattern);
                'resource':
                    UpdateSelectedSequenceResource(DayPlanning, AssignedSide, ResourceNo);
            end;
        end;
        exit(true);
    end;

    local procedure ConfirmSequenceResourceSkill(ResourceNo: Code[20]; SkillCode: Code[10]): Boolean
    var
        OptimizerSetup: Record "Daily Optimizer Setup";
        ResourceSkill: Record "Resource Skill";
        SkillMismatchQst: Label 'Resource %1 does not have Sequence skill %2. Do you want to continue?', Comment = '%1 = Resource No., %2 = Skill Code';
    begin
        if (ResourceNo = '') or (not GuiAllowed()) then
            exit(true);
        if OptimizerSetup.Get() then
            if OptimizerSetup."Do Not Show Skill Confirm" then
                exit(true);
        ResourceSkill.SetRange(Type, ResourceSkill.Type::Resource);
        ResourceSkill.SetRange("No.", ResourceNo);
        ResourceSkill.SetRange("Skill Code", SkillCode);
        if not ResourceSkill.IsEmpty() then
            exit(true);
        exit(Confirm(SkillMismatchQst, false, ResourceNo, SkillCode));
    end;

    local procedure AddSelectedSequenceDates(var SequenceLine: Record "Day Planning"; Payload: JsonObject)
    var
        ExistingLine: Record "Day Planning";
        WorkHourTemplate: Record "Work-Hour Template";
        DayPlanningMgt: Codeunit "Day Plannings Mgt.";
        DateToken: JsonToken;
        DatesToken: JsonToken;
        SelectedDates: JsonArray;
        TemplateCode: Code[20];
        PlanDate: Date;
        FirstDate: Date;
        LastDate: Date;
    begin
        TemplateCode := CopyStr(SequenceSelectionValue(Payload, 'template').AsText(), 1, MaxStrLen(TemplateCode));
        if TemplateCode = '' then
            Error('Select a Work-Hour Template.');
        WorkHourTemplate.Get(TemplateCode);
        Payload.Get('dates', DatesToken);
        SelectedDates := DatesToken.AsArray();
        ExistingLine.CopyFilters(SequenceLine);
        foreach DateToken in SelectedDates do begin
            if not Evaluate(PlanDate, DateToken.AsValue().AsText(), 9) then
                Error('A selected date is invalid.');
            ExistingLine.SetRange("Plan Date", PlanDate);
            if (PlanDate >= Today()) and ExistingLine.IsEmpty() and DayPlanningMgt.IsActiveWorkDay(WorkHourTemplate.Code, PlanDate) then begin
                InsertSequenceLine(SequenceLine."Job No.", SequenceLine."Job Task No.", SequenceLine.Skill,
                    SequenceLine."Sequence No.", WorkHourTemplate, PlanDate, SequenceLine."Order Intake No.");
                if (FirstDate = 0D) or (PlanDate < FirstDate) then
                    FirstDate := PlanDate;
                if PlanDate > LastDate then
                    LastDate := PlanDate;
            end;
        end;
        if FirstDate = 0D then
            Error('No selected date is empty and eligible for this Work-Hour Template and calendar.');
        ExtendJobTaskPlannedPeriod(SequenceLine."Job No.", SequenceLine."Job Task No.", FirstDate, LastDate);
    end;

    local procedure UpdateSelectedSequenceTimes(var DayPlanning: Record "Day Planning"; AssignedSide: Boolean; Pattern: JsonObject)
    var
        DayPattern: JsonObject;
        Token: JsonToken;
        StartTime: Time;
        EndTime: Time;
        IdleMinutes: Integer;
    begin
        if not Pattern.Get(Format(Date2DWY(DayPlanning."Plan Date", 1), 0, 9), Token) then
            Error('Enter a week pattern for every selected weekday.');
        DayPattern := Token.AsObject();
        if not Evaluate(StartTime, SequenceSelectionValue(DayPattern, 'start').AsText(), 9) then
            Error('The start time is invalid.');
        if not Evaluate(EndTime, SequenceSelectionValue(DayPattern, 'end').AsText(), 9) then
            Error('The end time is invalid.');
        IdleMinutes := SequenceSelectionValue(DayPattern, 'idle').AsInteger();
        if (StartTime = 0T) or (EndTime <= StartTime) or (IdleMinutes < 0) or
           (IdleMinutes >= ((EndTime - StartTime) div 60000))
        then
            Error('Enter start and end times with idle minutes shorter than the Time Slot.');

        if AssignedSide then begin
            DayPlanning."Start Time Assigned" := StartTime;
            DayPlanning."End Time Assigned" := EndTime;
            DayPlanning.Validate("Idle Minutes Assigned", IdleMinutes);
            DayPlanning.AssignedCheck();
        end else begin
            DayPlanning."Start Time Requested" := StartTime;
            DayPlanning."End Time Requested" := EndTime;
            DayPlanning.Validate("Idle Minutes Requested", IdleMinutes);
        end;
        DayPlanning.Modify(true);
    end;

    /// <summary>Sets the Requested Resource on every line of a just-generated sequence (resource context of "Open Sequences" from a resource marker).</summary>
    procedure SetRequestedResourceOnSequence(JobNo: Code[20]; JobTaskNo: Code[20]; SkillCode: Code[10]; SequenceNo: Integer; ResourceNo: Code[20])
    var
        DayPlanning: Record "Day Planning";
        Resource: Record Resource;
    begin
        if not Resource.Get(ResourceNo) then
            exit;
        DayPlanning.SetRange("Job No.", JobNo);
        DayPlanning.SetRange("Job Task No.", JobTaskNo);
        DayPlanning.SetRange(Skill, SkillCode);
        DayPlanning.SetRange("Sequence No.", SequenceNo);
        if DayPlanning.FindSet() then
            repeat
                DayPlanning.Validate("Requested Resource No.", ResourceNo);
                DayPlanning.Skill := SkillCode; // Validate replaces Skill with the resource's first skill - keep the sequence's own
                DayPlanning.Modify(true);
            until DayPlanning.Next() = 0;
    end;

    local procedure UpdateSelectedSequenceResource(var DayPlanning: Record "Day Planning"; AssignedSide: Boolean; ResourceNo: Code[20])
    var
        Resource: Record Resource;
        SequenceSkill: Code[20];
    begin
        Resource.Get(ResourceNo);
        Resource.TestField(Blocked, false);
        SequenceSkill := DayPlanning.Skill;

        // Resource validation already sets or clears the pool based on the selected Resource.
        if AssignedSide then
            DayPlanning.Validate("Assigned Resource No.", ResourceNo)
        else begin
            DayPlanning.Validate("Requested Resource No.", ResourceNo);
            DayPlanning.Skill := SequenceSkill;
        end;
        DayPlanning.Modify(true);
    end;

    local procedure SequenceSelectionValue(Payload: JsonObject; PropertyName: Text): JsonValue
    var
        Token: JsonToken;
    begin
        if not Payload.Get(PropertyName, Token) then
            Error('The Sequence selection is missing %1.', PropertyName);
        exit(Token.AsValue());
    end;

    local procedure InsertSequenceLine(JobNo: Code[20]; JobTaskNo: Code[20]; SkillCode: Code[10]; SequenceNo: Integer; WorkHourTemplate: Record "Work-Hour Template"; PlanDate: Date; WorkOrderNo: Code[20])
    var
        DefaultStartTimeTok: Time;
        DefaultEndTimeTok: Time;
    begin
        if (WorkHourTemplate."Default Start Time" <> 0T) and (WorkHourTemplate."Default End Time" <> 0T) then begin
            DefaultStartTimeTok := WorkHourTemplate."Default Start Time";
            DefaultEndTimeTok := WorkHourTemplate."Default End Time";
        end else begin
            DefaultStartTimeTok := 070000T;
            DefaultEndTimeTok := 160000T;
        end;

        InsertRequestedSlot(JobNo, JobTaskNo, SkillCode, SequenceNo, PlanDate, DefaultStartTimeTok, DefaultEndTimeTok,
            WorkHourTemplate."Non Working Minutes",
            ((DefaultEndTimeTok - DefaultStartTimeTok) div 60000 - WorkHourTemplate."Non Working Minutes") / 60,
            WorkOrderNo, 0, '');
    end;

    /// <summary>
    /// Inserts ONE Requested time slot (no assignment) and returns its Day Line No. Shared by the
    /// sequence generator (InsertSequenceLine) and by floating request acceptance (codeunit 50620),
    /// which passes the source Floating Request Entry No. and an optional Requested Resource No.
    /// restriction (assigned directly, never via Validate(), and never any Assigned field).
    /// </summary>
    procedure InsertRequestedSlot(JobNo: Code[20]; JobTaskNo: Code[20]; SkillCode: Code[20]; SequenceNo: Integer; PlanDate: Date; StartTime: Time; EndTime: Time; IdleMinutes: Integer; RequestedHours: Decimal; OrderIntakeNo: Code[20]; FloatingRequestEntryNo: Integer; RequestedResourceNo: Code[20]): Integer
    var
        NewDayPlanning: Record "Day Planning";
    begin
        NewDayPlanning.Init();
        NewDayPlanning."Job No." := JobNo;
        NewDayPlanning."Job Task No." := JobTaskNo;
        NewDayPlanning.Skill := SkillCode;
        NewDayPlanning."Plan Date" := PlanDate;
        NewDayPlanning."Sequence No." := SequenceNo;
        NewDayPlanning."Order Intake No." := OrderIntakeNo;
        NewDayPlanning."Day Line No." := NewDayPlanning.GetNextDayLineNo(PlanDate, JobNo, JobTaskNo);
        NewDayPlanning."Data Owner" := NewDayPlanning."Data Owner"::Planner;
        NewDayPlanning."Floating Request Entry No." := FloatingRequestEntryNo;
        NewDayPlanning."Requested Resource No." := RequestedResourceNo;
        NewDayPlanning."Start Time Requested" := StartTime;
        NewDayPlanning."End Time Requested" := EndTime;
        NewDayPlanning."Idle Minutes Requested" := IdleMinutes;
        // "Requested Hours" is NOT simply (End-Start-NonWorking): table 50610's own
        // CalculateRequestedWorkingHours() routes through
        // "General Planning Utilities".DayPlanningFulFillment, which exits early (leaving the
        // hours at 0) whenever "Requested Resource No." is blank - and a sequence-generated line
        // deliberately has no resource yet (Skill only, resource gets assigned later via
        // drag/drop, same as the demo app). So Requested Hours is computed directly here instead
        // of via Validate(), mirroring the sanctioned override codeunit 50610's own
        // CreateDayPlanning already uses for pattern-generated lines
        // (`DayPlannings."Requested Hours" := DayPlanningPattern."Requested Hours";`, bypassing
        // the same resource-dependent path) rather than an ad-hoc new calc.
        NewDayPlanning."Requested Hours" := RequestedHours;
        NewDayPlanning.Insert(true); // fires OnInsert -> CalcSequence(Rec) as a no-op safety check
        exit(NewDayPlanning."Day Line No.");
    end;

    /// <summary>
    /// Widens the parent Job Task's PlannedStartDate/PlannedEndDate (tableext 50605) so a newly
    /// generated/regenerated sequence is never left dangling outside the task's displayed planned
    /// window. Unlike codeunit 50617 "DayPlanning Period Sync Mgt."'s own
    /// ExtendJobTaskEndDateIfNeeded - which only ever pushes the END date forward, because that
    /// flow already has an explicit "old period" (OldStart/OldEnd) it is diffing the reschedule
    /// against - this one is symmetric in both directions: the sequence add-in has no prior "old
    /// period" to anchor to, so a brand new sequence can legitimately start EARLIER than the
    /// task's current Planned Start Date just as easily as it can run later than its Planned End
    /// Date. Direct field assignment + explicit CalculateDuration() (never Validate()) deliberately
    /// mirrors ExtendJobTaskEndDateIfNeeded's own pattern, so tableext 50605's
    /// PlannedStartDate/PlannedEndDate OnValidate triggers - which are deliberately NOT wired to
    /// any Day-Planning-sync flow, per that tableext's own doc comments - do not unexpectedly fire.
    /// </summary>
    procedure ExtendJobTaskPlannedPeriod(JobNo: Code[20]; JobTaskNo: Code[20]; RangeStart: Date; RangeEnd: Date)
    var
        JobTask: Record "Job Task";
        Changed: Boolean;
    begin
        if (RangeStart = 0D) or (RangeEnd = 0D) then
            exit;
        if not JobTask.Get(JobNo, JobTaskNo) then
            exit;
        if (JobTask.VisualBarStartDate = 0D) or (RangeStart < JobTask.VisualBarStartDate) then begin
            JobTask.VisualBarStartDate := RangeStart;
            Changed := true;
        end;
        if (JobTask.VisualBarEndDate = 0D) or (RangeEnd > JobTask.VisualBarEndDate) then begin
            JobTask.VisualBarEndDate := RangeEnd;
            Changed := true;
        end;
        if Changed then begin
            JobTask.CalculateDuration();
            JobTask.Modify(true);
            OnAfterExtendJobTaskPlannedPeriod(JobNo, JobTaskNo);
        end;
    end;

    [IntegrationEvent(false, false)]
    local procedure OnAfterExtendJobTaskPlannedPeriod(JobNo: Code[20]; JobTaskNo: Code[20])
    begin
    end;

    /// <summary>
    /// ExcludedWeekdaysCsv is a comma-separated list of ISO weekday numbers (1=Monday..7=Sunday,
    /// matching Date2DWY(D,1)), e.g. "6,7" to exclude Saturday/Sunday. Blank = nothing excluded.
    /// </summary>
    local procedure IsWeekdayExcluded(ExcludedWeekdaysCsv: Text; WeekdayNo: Integer): Boolean
    var
        Parts: List of [Text];
        PartTxt: Text;
        ParsedWeekdayNo: Integer;
    begin
        if ExcludedWeekdaysCsv = '' then
            exit(false);

        Parts := ExcludedWeekdaysCsv.Split(',');
        foreach PartTxt in Parts do
            if Evaluate(ParsedWeekdayNo, PartTxt.Trim()) then
                if ParsedWeekdayNo = WeekdayNo then
                    exit(true);
        exit(false);
    end;

    #region JS event-id convention ("JobNo|JobTaskNo|DayLineNo") - mirrors codeunit 50604's "|"-split convention

    procedure BuildEventId(JobNo: Code[20]; JobTaskNo: Code[20]; DayLineNo: Integer): Text
    begin
        exit(StrSubstNo('%1|%2|%3', JobNo, JobTaskNo, DayLineNo));
    end;

    local procedure ParseEventId(EventId: Text; var JobNo: Code[20]; var JobTaskNo: Code[20]; var DayLineNo: Integer)
    var
        Parts: List of [Text];
    begin
        Parts := EventId.Split('|');
        JobNo := CopyStr(Parts.Get(1), 1, MaxStrLen(JobNo));
        JobTaskNo := CopyStr(Parts.Get(2), 1, MaxStrLen(JobTaskNo));
        Evaluate(DayLineNo, Parts.Get(3));
    end;

    /// <summary>
    /// Row/thread key = (Job No., Job Task No., Skill, Sequence No.), same "|"-delimited scheme.
    /// </summary>
    procedure BuildSectionId(JobNo: Code[20]; JobTaskNo: Code[20]; SkillCode: Code[10]; SequenceNo: Integer): Text
    begin
        exit(StrSubstNo('%1|%2|%3|%4', JobNo, JobTaskNo, SkillCode, SequenceNo));
    end;

    local procedure ParseSectionId(SectionId: Text; var JobNo: Code[20]; var JobTaskNo: Code[20]; var SkillCode: Code[10]; var SequenceNo: Integer)
    var
        Parts: List of [Text];
    begin
        Parts := SectionId.Split('|');
        JobNo := CopyStr(Parts.Get(1), 1, MaxStrLen(JobNo));
        JobTaskNo := CopyStr(Parts.Get(2), 1, MaxStrLen(JobTaskNo));
        SkillCode := CopyStr(Parts.Get(3), 1, MaxStrLen(SkillCode));
        Evaluate(SequenceNo, Parts.Get(4));
    end;

    #endregion JS event-id convention

    #region Single-bar CRUD (drag/resize/delete) - scoped strictly to the eventId's own record

    /// <summary>
    /// Applies a drag/resize/move from the timeline back onto the single Day Planning line the
    /// eventId identifies. EventDataJson carries the new section_id (row the bar was dropped on -
    /// may move the line to a different Skill/Sequence No.) and the new start_date/end_date
    /// (drives Plan Date + Start/End Time Requested). Skill/Plan Date changes let CalcSequence
    /// re-fire naturally via the table's own OnModify trigger - not called directly here.
    /// </summary>
    procedure UpdateEventFromJson(EventId: Text; EventDataJson: Text)
    var
        DayPlanning: Record "Day Planning";
        DHXDataHandler: Codeunit "DHX Data Handler";
        EventJObj: JsonObject;
        JToken: JsonToken;
        JobNo: Code[20];
        JobTaskNo: Code[20];
        DayLineNo: Integer;
        NewSectionId: Text;
        NewSkillCode: Code[10];
        NewSequenceNo: Integer;
        UtcDateTime: DateTime;
        LocalDateTime: DateTime;
    begin
        ParseEventId(EventId, JobNo, JobTaskNo, DayLineNo);
        if not DayPlanning.Get(JobNo, JobTaskNo, DayLineNo) then
            exit;

        EventJObj.ReadFrom(EventDataJson);
        if EventJObj.Get('section_id', JToken) then begin
            NewSectionId := JToken.AsValue().AsText();
            ParseSectionId(NewSectionId, JobNo, JobTaskNo, NewSkillCode, NewSequenceNo);
            DayPlanning.Validate(Skill, NewSkillCode);
            DayPlanning."Sequence No." := NewSequenceNo;
        end;

        // JS Date objects serialize via JSON.stringify to ISO-8601 UTC text (e.g.
        // "2026-08-28T07:00:00.000Z") - same shape codeunit 50604's OnEventChanged_Project
        // parses, and the same ConvertToUserTimeZone conversion is reused here rather than
        // re-deriving timezone-offset logic.
        if EventJObj.Get('start_date', JToken) then
            if Evaluate(UtcDateTime, JToken.AsValue().AsText()) then begin
                LocalDateTime := DHXDataHandler.ConvertToUserTimeZone(UtcDateTime);
                DayPlanning.Validate("Plan Date", DT2Date(LocalDateTime));
                DayPlanning."Start Time Requested" := DT2Time(LocalDateTime);
            end;
        if EventJObj.Get('end_date', JToken) then
            if Evaluate(UtcDateTime, JToken.AsValue().AsText()) then begin
                LocalDateTime := DHXDataHandler.ConvertToUserTimeZone(UtcDateTime);
                DayPlanning."End Time Requested" := DT2Time(LocalDateTime);
            end;

        DayPlanning.CalculateWorkingHours();
        DayPlanning.Modify(true);
    end;

    /// <summary>
    /// Creates one Day Planning line from a bar the user dragged on an empty timeline cell. The
    /// row (section_id) supplies Skill + Sequence No.; Job/Task/Work Order come from the host page.
    /// No resource is set (same as sequence-generated lines), so Requested Hours is computed
    /// directly - see InsertSequenceLine.
    /// </summary>
    procedure CreateEventFromJson(JobNo: Code[20]; JobTaskNo: Code[20]; WorkOrderNo: Code[20]; EventDataJson: Text)
    var
        DayPlanning: Record "Day Planning";
        DHXDataHandler: Codeunit "DHX Data Handler";
        DayPlanningsMgt: Codeunit "Day Plannings Mgt.";
        EventJObj: JsonObject;
        JToken: JsonToken;
        Reason: Text;
        SectionJobNo: Code[20];
        SectionTaskNo: Code[20];
        SkillCode: Code[10];
        SequenceNo: Integer;
        UtcDateTime: DateTime;
        StartDateTime: DateTime;
        EndDateTime: DateTime;
    begin
        EventJObj.ReadFrom(EventDataJson);
        if not EventJObj.Get('section_id', JToken) then
            exit;
        ParseSectionId(JToken.AsValue().AsText(), SectionJobNo, SectionTaskNo, SkillCode, SequenceNo);
        if not EventJObj.Get('start_date', JToken) then
            exit;
        if not Evaluate(UtcDateTime, JToken.AsValue().AsText()) then
            exit;
        StartDateTime := DHXDataHandler.ConvertToUserTimeZone(UtcDateTime);
        if not EventJObj.Get('end_date', JToken) then
            exit;
        if not Evaluate(UtcDateTime, JToken.AsValue().AsText()) then
            exit;
        EndDateTime := DHXDataHandler.ConvertToUserTimeZone(UtcDateTime);

        DayPlanning.Init();
        DayPlanning."Job No." := JobNo;
        DayPlanning."Job Task No." := JobTaskNo;
        DayPlanning.Skill := SkillCode;
        DayPlanning."Sequence No." := SequenceNo;
        DayPlanning."Plan Date" := DT2Date(StartDateTime);
        DayPlanning."Order Intake No." := WorkOrderNo;
        DayPlanning."Day Line No." := DayPlanning.GetNextDayLineNo(DayPlanning."Plan Date", JobNo, JobTaskNo);
        DayPlanning."Start Time Requested" := DT2Time(StartDateTime);
        DayPlanning."End Time Requested" := DT2Time(EndDateTime);
        DayPlanning."Requested Hours" := (DT2Time(EndDateTime) - DT2Time(StartDateTime)) / 3600000;
        DayPlanning.Insert(true);

        // "Set to default time" button of the create popup: same as the bar right-click "Apply Start/Time based Template".
        if EventJObj.Get('applyTemplate', JToken) then
            if JToken.AsValue().AsBoolean() then
                if not DayPlanningsMgt.ApplyTemplateTimes(DayPlanning, Reason) then
                    Message(Reason);

        ExtendJobTaskPlannedPeriod(JobNo, JobTaskNo, DayPlanning."Plan Date", DayPlanning."Plan Date");
    end;

    /// <summary>
    /// Deletes the single Day Planning line identified by eventId. Respects the table's OnDelete
    /// guard as-is (errors if Assigned/Realized Hours are non-zero) - not suppressed here.
    /// </summary>
    procedure DeleteEventById(EventId: Text)
    var
        DayPlanning: Record "Day Planning";
        JobNo: Code[20];
        JobTaskNo: Code[20];
        DayLineNo: Integer;
    begin
        ParseEventId(EventId, JobNo, JobTaskNo, DayLineNo);
        if DayPlanning.Get(JobNo, JobTaskNo, DayLineNo) then
            DayPlanning.Delete(true);
    end;

    /// <summary>
    /// Opens the existing "Day Planning Card Opt" (page 50668) for the single record eventId
    /// identifies - reused as-is, per spec, rather than building a new card for this add-in.
    /// </summary>
    procedure OpenDayPlanningCardByEventId(EventId: Text)
    var
        DayPlanning: Record "Day Planning";
        DayPlanningCard: Page "Day Planning Card Opt";
        JobNo: Code[20];
        JobTaskNo: Code[20];
        DayLineNo: Integer;
    begin
        ParseEventId(EventId, JobNo, JobTaskNo, DayLineNo);
        if not DayPlanning.Get(JobNo, JobTaskNo, DayLineNo) then
            exit;
        DayPlanningCard.SetRecord(DayPlanning);
        DayPlanningCard.RunModal();
    end;

    /// <summary>
    /// Bar right-click: same actions as the Task Scheduler (Visual) bar menu. DHX Data Handler expects the
    /// 4-part id Job|Task|PlanDate|LineNo, so the sequence add-in's Job|Task|LineNo id is converted first.
    /// </summary>
    procedure HandleBarContextMenu(EventId: Text; Action: Text)
    var
        DayPlanning: Record "Day Planning";
        DHXDataHandler: Codeunit "DHX Data Handler";
        JobNo: Code[20];
        JobTaskNo: Code[20];
        DayLineNo: Integer;
        SchedId: Text;
    begin
        ParseEventId(EventId, JobNo, JobTaskNo, DayLineNo);
        if not DayPlanning.Get(JobNo, JobTaskNo, DayLineNo) then
            exit;
        SchedId := StrSubstNo('%1|%2|%3|%4', JobNo, JobTaskNo, Format(DayPlanning."Plan Date"), DayLineNo);
        case Action of
            'ShowJobResources':
                DHXDataHandler.ShowJobResourcesForEvent(SchedId);
            'OpenTask':
                DHXDataHandler.OpenJobTaskCardFromEventId(SchedId);
            'OpenDayPlanning':
                DHXDataHandler.OpenDayPlanning(SchedId);
            'OpenDayPlanningCard':
                DHXDataHandler.OpenDayPlanningCard(SchedId);
            'OpenCapacity':
                DHXDataHandler.OpenCapacityFromEventId(SchedId);
            'OpenDayPlanningVisual':
                DHXDataHandler.OpenDayPlanningVisual(SchedId);
            'OpenResourceSchedulerAssigned':
                DHXDataHandler.OpenResourceSchedulerAssigned(SchedId);
            'OpenResSchedulerTimeline':
                DHXDataHandler.OpenResSchedulerTimeline(SchedId);
            'OpenResourceSchedulerRequested':
                DHXDataHandler.OpenResourceSchedulerRequested(SchedId);
            'OpenRequestedResourceCard':
                DHXDataHandler.OpenRequestedResourceCard(SchedId);
            'OpenAssignedResourceCard':
                DHXDataHandler.OpenAssignedResourceCard(SchedId);
        end;
    end;

    #endregion Single-bar CRUD

    #region JSON assembly for the add-in (sections/events/skills/templates)

    /// <summary>
    /// Builds the timeline's row (section) list and bar (event) list for [JobNo, JobTaskNo],
    /// grouped into (Job No., Job Task No., Skill, Sequence No.) rows per spec. EarliestDate is
    /// the earliest Plan Date found (0D if none), used by the add-in to pick an initial scroll
    /// position. LatestDate is the latest Plan Date found (0D if none), used together with
    /// EarliestDate by the add-in to size the timeline's horizontal span dynamically to the
    /// actual data range, instead of a fixed window that can silently cut off real data.
    /// </summary>
    procedure BuildSectionsAndEventsJson(JobNo: Code[20]; JobTaskNo: Code[20]; var SectionsJson: Text; var EventsJson: Text; var EarliestDate: Date; var LatestDate: Date)
    begin
        BuildSectionsAndEventsJson(JobNo, JobTaskNo, '', '', 0D, 0D, SectionsJson, EventsJson, EarliestDate, LatestDate);
    end;

    /// <summary>
    /// Filter-text overload used by the standalone page 50712: each filter is standard BC filter
    /// syntax and is ignored when blank; PeriodFrom/PeriodTo bound Plan Date (either may be 0D) (all-blank = every Day Planning line with a Skill). The
    /// Resource filter matches when "Assigned Resource No." OR "Requested Resource No." fits.
    /// Job/Task descriptions for the event tooltips are looked up per line through a small
    /// Dictionary cache, since several Jobs/Tasks can be in view.
    /// </summary>
    procedure BuildSectionsAndEventsJson(JobFilter: Text; JobTaskFilter: Text; SkillFilter: Text; ResourceFilter: Text; PeriodFrom: Date; PeriodTo: Date; var SectionsJson: Text; var EventsJson: Text; var EarliestDate: Date; var LatestDate: Date)
    var
        DayPlanning: Record "Day Planning";
        SkillCodeRec: Record "Skill Code";
        Job: Record Job;
        JobTask: Record "Job Task";
        VisualDefaultSettings: Codeunit "Visual Default Settings";
        SectionsArray: JsonArray;
        EventsArray: JsonArray;
        SectionObj: JsonObject;
        EventObj: JsonObject;
        SeenSectionKeys: List of [Text];
        MinDateBySection: Dictionary of [Text, Date];
        MaxDateBySection: Dictionary of [Text, Date];
        JobNameCache: Dictionary of [Text, Text];
        TaskNameCache: Dictionary of [Text, Text];
        SectionKey: Text;
        LoopSectionKey: Text;
        TaskCacheKey: Text;
        SkillDescription: Text[100];
        BarColorHex: Text;
        RowJobNo: Code[20];
        RowJobTaskNo: Code[20];
        RowSkillCode: Code[10];
        RowSequenceNo: Integer;
        PaletteIndex: Integer;
        ProjectName: Text;
        TaskName: Text;
        ResNameCache: Dictionary of [Code[20], Text];
        BarStartTime: Time;
        BarEndTime: Time;
        IsGhost: Boolean;
    begin
        EarliestDate := 0D;
        LatestDate := 0D;

        // Ascending Plan Date order, so MinDateBySection is fixed on each section's first sighting
        // and MaxDateBySection is simply overwritten every time (last write = latest date) - one
        // pass, no separate aggregate query needed for the Modify-panel Start/End Date prefill.
        if JobFilter <> '' then
            DayPlanning.SetFilter("Job No.", JobFilter);
        if JobTaskFilter <> '' then
            DayPlanning.SetFilter("Job Task No.", JobTaskFilter);
        if SkillFilter <> '' then
            DayPlanning.SetFilter(Skill, SkillFilter)
        else
            DayPlanning.SetFilter(Skill, '<>%1', '');
        if (PeriodFrom <> 0D) or (PeriodTo <> 0D) then
            if PeriodTo = 0D then
                DayPlanning.SetFilter("Plan Date", '%1..', PeriodFrom)
            else
                DayPlanning.SetRange("Plan Date", PeriodFrom, PeriodTo); // From = 0D gives ..To
        if ResourceFilter <> '' then begin
            // OR across two fields: mark the matches of each pass, then show marked lines only.
            DayPlanning.SetFilter("Assigned Resource No.", ResourceFilter);
            MarkDayPlanningMatches(DayPlanning);
            DayPlanning.SetRange("Assigned Resource No.");
            DayPlanning.SetFilter("Requested Resource No.", ResourceFilter);
            MarkDayPlanningMatches(DayPlanning);
            DayPlanning.SetRange("Requested Resource No.");
            DayPlanning.MarkedOnly(true);
        end;
        DayPlanning.SetCurrentKey("Job No.", "Job Task No.", "Plan Date", "Day Line No.");
        if DayPlanning.FindSet() then
            repeat
                // A line without Plan Date has no place on the timeline and would drag EarliestDate to 0D (view starts Jan 1, hiding the real dates).
                if (DayPlanning."Plan Date" <> 0D) and ((OnlySectionKeys.Count() = 0) or OnlySectionKeys.Contains(BuildSectionId(DayPlanning."Job No.", DayPlanning."Job Task No.", DayPlanning.Skill, DayPlanning."Sequence No."))) then begin
                    if not JobNameCache.Get(DayPlanning."Job No.", ProjectName) then begin
                        ProjectName := '';
                        if Job.Get(DayPlanning."Job No.") then
                            ProjectName := Job.Description;
                        JobNameCache.Add(DayPlanning."Job No.", ProjectName);
                    end;
                    TaskCacheKey := DayPlanning."Job No." + '|' + DayPlanning."Job Task No.";
                    if not TaskNameCache.Get(TaskCacheKey, TaskName) then begin
                        TaskName := '';
                        if JobTask.Get(DayPlanning."Job No.", DayPlanning."Job Task No.") then
                            TaskName := JobTask.Description;
                        TaskNameCache.Add(TaskCacheKey, TaskName);
                    end;
                    if (EarliestDate = 0D) or (DayPlanning."Plan Date" < EarliestDate) then
                        EarliestDate := DayPlanning."Plan Date";
                    if DayPlanning."Plan Date" > LatestDate then
                        LatestDate := DayPlanning."Plan Date";

                    SectionKey := BuildSectionId(DayPlanning."Job No.", DayPlanning."Job Task No.", DayPlanning.Skill, DayPlanning."Sequence No.");
                    if not SeenSectionKeys.Contains(SectionKey) then begin
                        SeenSectionKeys.Add(SectionKey);
                        MinDateBySection.Add(SectionKey, DayPlanning."Plan Date");
                    end;
                    MaxDateBySection.Set(SectionKey, DayPlanning."Plan Date");

                    Clear(EventObj);
                    EventObj.Add('id', BuildEventId(DayPlanning."Job No.", DayPlanning."Job Task No.", DayPlanning."Day Line No."));
                    EventObj.Add('section_id', SectionKey);
                    GetEventSpan(DayPlanning, BarStartTime, BarEndTime, IsGhost);
                    EventObj.Add('start_date', FormatEventDateTime(DayPlanning."Plan Date", BarStartTime));
                    EventObj.Add('end_date', FormatEventDateTime(DayPlanning."Plan Date", BarEndTime));
                    EventObj.Add('ghost', IsGhost);
                    if IsGhost then
                        EventObj.Add('text', FormatBarTimesAndHours(BarStartTime, BarEndTime, 0))
                    else
                        EventObj.Add('text', FormatEventBarText(DayPlanning));
                    EventObj.Add('skill', DayPlanning.Skill);
                    // Standard single-Day-Planning-line hover tooltip fields (2026-09-11) - see this
                    // procedure's own ProjectName/TaskName doc comment above.
                    EventObj.Add('job', DayPlanning."Job No.");
                    EventObj.Add('jobDescription', ProjectName);
                    EventObj.Add('task', DayPlanning."Job Task No.");
                    EventObj.Add('taskDescription', TaskName);
                    EventObj.Add('sequenceNo', DayPlanning."Sequence No.");
                    if DayPlanning."Start Time Assigned" <> 0T then
                        EventObj.Add('assignedStartTime', Format(DayPlanning."Start Time Assigned", 0, '<Hours24,2>:<Minutes,2>'))
                    else
                        EventObj.Add('assignedStartTime', '');
                    if DayPlanning."End Time Assigned" <> 0T then
                        EventObj.Add('assignedEndTime', Format(DayPlanning."End Time Assigned", 0, '<Hours24,2>:<Minutes,2>'))
                    else
                        EventObj.Add('assignedEndTime', '');
                    EventObj.Add('assigned', DayPlanning.Assigned);
                    EventObj.Add('assignedResourceNo', DayPlanning."Assigned Resource No.");
                    EventObj.Add('requestedResourceNo', DayPlanning."Requested Resource No.");
                    // Names for the row-label hover card's "Resources & hours" table and the bar tooltip.
                    EventObj.Add('assignedResourceName', GetCachedResourceName(ResNameCache, DayPlanning."Assigned Resource No."));
                    EventObj.Add('requestedResourceName', GetCachedResourceName(ResNameCache, DayPlanning."Requested Resource No."));
                    EventObj.Add('planStatus', Format(DayPlanning."Plan Status"));
                    EventObj.Add('requestedHours', DayPlanning."Requested Hours");
                    EventObj.Add('assignedHours', DayPlanning."Assigned Hours");
                    EventObj.Add('requestedIdleMinutes', DayPlanning."Idle Minutes Requested");
                    EventObj.Add('assignedIdleMinutes', DayPlanning."Idle Minutes Assigned");
                    EventsArray.Add(EventObj);
                end;
            until DayPlanning.Next() = 0;
        foreach LoopSectionKey in SeenSectionKeys do begin
            ParseSectionId(LoopSectionKey, RowJobNo, RowJobTaskNo, RowSkillCode, RowSequenceNo);
            if SkillCodeRec.Get(RowSkillCode) then
                SkillDescription := SkillCodeRec.Description
            else
                SkillDescription := RowSkillCode;

            BarColorHex := VisualDefaultSettings.GetSkillBarColor(RowSkillCode, PaletteIndex);

            Clear(SectionObj);
            SectionObj.Add('key', LoopSectionKey);
            SectionObj.Add('jobNo', RowJobNo);
            SectionObj.Add('jobTaskNo', RowJobTaskNo);
            if not JobNameCache.Get(RowJobNo, ProjectName) then
                ProjectName := '';
            SectionObj.Add('jobDescription', ProjectName);
            if not TaskNameCache.Get(RowJobNo + '|' + RowJobTaskNo, TaskName) then
                TaskName := '';
            SectionObj.Add('taskDescription', TaskName);
            SectionObj.Add('skill', RowSkillCode);
            SectionObj.Add('skillDescription', SkillDescription);
            SectionObj.Add('sequenceNo', RowSequenceNo);
            SectionObj.Add('color', BarColorHex);
            SectionObj.Add('fontColor', VisualDefaultSettings.GetSkillFontColor(RowSkillCode));
            SectionObj.Add('borderColor', VisualDefaultSettings.GetSkillBorderColor(RowSkillCode, PaletteIndex));
            PaletteIndex += 1;
            SectionObj.Add('weekPattern', BuildSequenceWeekPattern(RowJobNo, RowJobTaskNo, RowSkillCode, RowSequenceNo));
            SectionObj.Add('label', StrSubstNo('%1 - Seq %2', SkillDescription, RowSequenceNo));
            SectionObj.Add('minDate', Format(MinDateBySection.Get(LoopSectionKey), 0, '<Year4>-<Month,2>-<Day,2>'));
            SectionObj.Add('maxDate', Format(MaxDateBySection.Get(LoopSectionKey), 0, '<Year4>-<Month,2>-<Day,2>'));
            SectionsArray.Add(SectionObj);
        end;

        // A period filter drives the displayed timeline span, even where the edge days have no lines.
        if PeriodFrom <> 0D then
            EarliestDate := PeriodFrom;
        if PeriodTo <> 0D then
            LatestDate := PeriodTo;

        SectionsArray.WriteTo(SectionsJson);
        EventsArray.WriteTo(EventsJson);
    end;

    /// <summary>
    /// JSON array of {jobNo, jobTaskNo, skill, skillDescription, sequenceNo}: sequence numbers held only by an
    /// outstanding Floating Request (no Day Planning line yet), which explain gaps in the sequence list.
    /// Filters are BC filter text, ignored when blank. Period and resource filters are deliberately not applied:
    /// they do not affect whether a number is taken.
    /// </summary>
    procedure BuildFloatingSequencesJson(JobFilter: Text; JobTaskFilter: Text; SkillFilter: Text): Text
    var
        FloatingRequest: Record "Floating Request";
        DayPlanning: Record "Day Planning";
        SkillCodeRec: Record "Skill Code";
        EntriesArray: JsonArray;
        EntryObj: JsonObject;
        SkillCode: Code[10];
        SkillDescription: Text;
        EntryKey: Text;
        LastEntryKey: Text;
        ResultTxt: Text;
    begin
        FloatingRequest.SetCurrentKey("Job No.", "Job Task No.", Skill, "Sequence No.", "Relative Workday No.");
        FloatingRequest.SetLoadFields("Job No.", "Job Task No.", Skill, "Sequence No.");
        FloatingRequest.SetRange(Status, FloatingRequest.Status::Outstanding);
        FloatingRequest.SetFilter(Skill, '<>%1', '');
        if SkillFilter <> '' then begin
            FloatingRequest.FilterGroup(2);
            FloatingRequest.SetFilter(Skill, SkillFilter);
            FloatingRequest.FilterGroup(0);
        end;
        FloatingRequest.SetFilter("Sequence No.", '<>%1', 0);
        if JobFilter <> '' then
            FloatingRequest.SetFilter("Job No.", JobFilter);
        if JobTaskFilter <> '' then
            FloatingRequest.SetFilter("Job Task No.", JobTaskFilter);
        if FloatingRequest.FindSet() then
            repeat
                SkillCode := CopyStr(FloatingRequest.Skill, 1, MaxStrLen(SkillCode));
                EntryKey := BuildSectionId(FloatingRequest."Job No.", FloatingRequest."Job Task No.", SkillCode, FloatingRequest."Sequence No.");
                if EntryKey <> LastEntryKey then begin
                    LastEntryKey := EntryKey;
                    DayPlanning.SetRange("Job No.", FloatingRequest."Job No.");
                    DayPlanning.SetRange("Job Task No.", FloatingRequest."Job Task No.");
                    DayPlanning.SetRange(Skill, SkillCode);
                    DayPlanning.SetRange("Sequence No.", FloatingRequest."Sequence No.");
                    if DayPlanning.IsEmpty() and ((not HasOnlySections()) or IsInOnlyScope(FloatingRequest."Job No.", FloatingRequest."Job Task No.", SkillCode)) then begin
                        SkillDescription := '';
                        if SkillCodeRec.Get(SkillCode) then
                            SkillDescription := SkillCodeRec.Description;
                        if SkillDescription = '' then
                            SkillDescription := SkillCode;
                        Clear(EntryObj);
                        EntryObj.Add('jobNo', FloatingRequest."Job No.");
                        EntryObj.Add('jobTaskNo', FloatingRequest."Job Task No.");
                        EntryObj.Add('skill', SkillCode);
                        EntryObj.Add('skillDescription', SkillDescription);
                        EntryObj.Add('sequenceNo', FloatingRequest."Sequence No.");
                        EntriesArray.Add(EntryObj);
                    end;
                end;
            until FloatingRequest.Next() = 0;
        EntriesArray.WriteTo(ResultTxt);
        exit(ResultTxt);
    end;

    /// <summary>
    /// Bar span so every Day Planning line is visible: Assigned times whenever Assigned Hours exist
    /// (always dominant, even if Requested Hours also exist), else Requested times when Requested Hours exist,
    /// else a "ghost" (dashed, blurred) bar on the Work-Hour Template span of the Job Task
    /// (fallback: Daily Optimizer Setup).
    /// </summary>
    local procedure GetEventSpan(DayPlanning: Record "Day Planning"; var StartTime: Time; var EndTime: Time; var IsGhost: Boolean)
    var
        JobTask: Record "Job Task";
        DailyOptimizerSetup: Record "Daily Optimizer Setup";
        WorkHourTemplate: Record "Work-Hour Template";
        TemplateCode: Code[20];
    begin
        IsGhost := false;
        if (DayPlanning."Assigned Hours" <> 0) and (DayPlanning."End Time Assigned" > DayPlanning."Start Time Assigned") then begin
            StartTime := DayPlanning."Start Time Assigned";
            EndTime := DayPlanning."End Time Assigned";
            exit;
        end;
        if (DayPlanning."Requested Hours" <> 0) and (DayPlanning."End Time Requested" > DayPlanning."Start Time Requested") then begin
            StartTime := DayPlanning."Start Time Requested";
            EndTime := DayPlanning."End Time Requested";
            exit;
        end;

        IsGhost := true;
        StartTime := 070000T;
        EndTime := 160000T;
        if JobTask.Get(DayPlanning."Job No.", DayPlanning."Job Task No.") then
            TemplateCode := JobTask."Work Hour Template";
        if TemplateCode = '' then
            if DailyOptimizerSetup.Get() then
                TemplateCode := DailyOptimizerSetup."Work hour Template";
        if TemplateCode <> '' then
            if WorkHourTemplate.Get(TemplateCode) then
                if (WorkHourTemplate."Default Start Time" <> 0T) and (WorkHourTemplate."Default End Time" > WorkHourTemplate."Default Start Time") then begin
                    StartTime := WorkHourTemplate."Default Start Time";
                    EndTime := WorkHourTemplate."Default End Time";
                end;
    end;

    local procedure GetCachedResourceName(var ResNameCache: Dictionary of [Code[20], Text]; ResourceNo: Code[20]): Text
    var
        Resource: Record Resource;
        ResName: Text;
    begin
        if ResourceNo = '' then
            exit('');
        if ResNameCache.Get(ResourceNo, ResName) then
            exit(ResName);
        ResName := ResourceNo;
        Resource.SetLoadFields(Name);
        if Resource.Get(ResourceNo) then
            if Resource.Name <> '' then
                ResName := Resource.Name;
        ResNameCache.Add(ResourceNo, ResName);
        exit(ResName);
    end;

    /// <summary>The restricted scope as distinct "Project / Task / Skill" lines (max 5, then "..."), for messages.</summary>
    procedure GetOnlySectionsText(): Text
    var
        SectionKey: Text;
        JobNo: Code[20];
        JobTaskNo: Code[20];
        SkillCode: Code[10];
        SequenceNo: Integer;
        Line: Text;
        Result: Text;
        Seen: List of [Text];
        Lf: Text[1];
    begin
        Lf[1] := 10;
        foreach SectionKey in OnlySectionKeys do begin
            ParseSectionId(SectionKey, JobNo, JobTaskNo, SkillCode, SequenceNo);
            Line := StrSubstNo('Project %1 / Task %2 / Skill %3', JobNo, JobTaskNo, SkillCode);
            if not Seen.Contains(Line) then begin
                if Seen.Count() = 5 then begin
                    Result += Lf + '...';
                    break;
                end;
                Seen.Add(Line);
                Result += Lf + Line;
            end;
        end;
        exit(CopyStr(Result, 2));
    end;

    /// <summary>Distinct Job / Task / Skill values of the restricted rows as "A|B" filter text (for the filter tooltip).</summary>
    procedure GetOnlyScopeFilters(var JobFilterTxt: Text; var JobTaskFilterTxt: Text; var SkillFilterTxt: Text)
    var
        SectionKey: Text;
        JobNo: Code[20];
        JobTaskNo: Code[20];
        SkillCode: Code[10];
        SequenceNo: Integer;
    begin
        JobFilterTxt := '';
        JobTaskFilterTxt := '';
        SkillFilterTxt := '';
        foreach SectionKey in OnlySectionKeys do begin
            ParseSectionId(SectionKey, JobNo, JobTaskNo, SkillCode, SequenceNo);
            AddDistinct(JobFilterTxt, JobNo);
            AddDistinct(JobTaskFilterTxt, JobTaskNo);
            AddDistinct(SkillFilterTxt, SkillCode);
        end;
    end;

    local procedure AddDistinct(var FilterTxt: Text; Value: Text)
    begin
        if Value = '' then
            exit;
        if StrSubstNo('|%1|', FilterTxt).Contains(StrSubstNo('|%1|', Value)) then
            exit;
        if FilterTxt <> '' then
            FilterTxt += '|';
        FilterTxt += Value;
    end;

    /// <summary>True when the restricted view already covers this Job/Task/Skill (a new sequence of it is shown via AddOnlySection).</summary>
    procedure IsInOnlyScope(JobNo: Code[20]; JobTaskNo: Code[20]; SkillCode: Code[10]): Boolean
    var
        SectionKey: Text;
        KeyJobNo: Code[20];
        KeyJobTaskNo: Code[20];
        KeySkillCode: Code[10];
        KeySequenceNo: Integer;
    begin
        foreach SectionKey in OnlySectionKeys do begin
            ParseSectionId(SectionKey, KeyJobNo, KeyJobTaskNo, KeySkillCode, KeySequenceNo);
            if (KeyJobNo = JobNo) and (KeyJobTaskNo = JobTaskNo) and (KeySkillCode = SkillCode) then
                exit(true);
        end;
    end;

    /// <summary>Adds a row to the restricted view (no-op when the view is not restricted).</summary>
    procedure AddOnlySection(JobNo: Code[20]; JobTaskNo: Code[20]; SkillCode: Code[10]; SequenceNo: Integer)
    begin
        if OnlySectionKeys.Count() > 0 then
            OnlySectionKeys.Add(BuildSectionId(JobNo, JobTaskNo, SkillCode, SequenceNo));
    end;

    /// <summary>True while the view is restricted to specific sequence rows (see SetOnlySections).</summary>
    procedure HasOnlySections(): Boolean
    begin
        exit(OnlySectionKeys.Count() > 0);
    end;

    /// <summary>
    /// Restricts BuildSectionsAndEventsJson to the given section keys (JSON array text of
    /// BuildSectionId keys). Blank/'[]' removes the restriction.
    /// </summary>
    procedure SetOnlySections(KeysJson: Text)
    var
        KeysArray: JsonArray;
        KeyToken: JsonToken;
    begin
        Clear(OnlySectionKeys);
        if KeysJson = '' then
            exit;
        if not KeysArray.ReadFrom(KeysJson) then
            exit;
        foreach KeyToken in KeysArray do
            OnlySectionKeys.Add(KeyToken.AsValue().AsText());
    end;

    local procedure MarkDayPlanningMatches(var DayPlanning: Record "Day Planning")
    begin
        if DayPlanning.FindSet() then
            repeat
                DayPlanning.Mark(true);
            until DayPlanning.Next() = 0;
    end;

    procedure BuildSkillsJson(): Text
    var
        SkillCodeRec: Record "Skill Code";
        VisualDefaultSettings: Codeunit "Visual Default Settings";
        SkillsArray: JsonArray;
        SkillObj: JsonObject;
        PaletteIndex: Integer;
        ResultTxt: Text;
    begin
        if SkillCodeRec.FindSet() then
            repeat
                Clear(SkillObj);
                SkillObj.Add('code', SkillCodeRec.Code);
                SkillObj.Add('description', SkillCodeRec.Description);
                SkillObj.Add('color', VisualDefaultSettings.GetSkillBarColor(SkillCodeRec.Code, PaletteIndex));
                SkillsArray.Add(SkillObj);
                PaletteIndex += 1;
            until SkillCodeRec.Next() = 0;
        SkillsArray.WriteTo(ResultTxt);
        exit(ResultTxt);
    end;

    /// <summary>
    /// One entry per Work-Hour Template, including which ISO weekdays (1=Mon..7=Sun) are active
    /// per Codeunit "Day Plannings Mgt.".GetActiveWeekdaysText, so the add-in's "Exclude days"
    /// toggles can enable/disable the right days for whichever template the user picks.
    /// </summary>
    procedure BuildTemplatesJson(): Text
    var
        WorkHourTemplate: Record "Work-Hour Template";
        DayPlanningMgt: Codeunit "Day Plannings Mgt.";
        TemplatesArray: JsonArray;
        TemplateObj: JsonObject;
        ResultTxt: Text;
    begin
        if WorkHourTemplate.FindSet() then
            repeat
                Clear(TemplateObj);
                TemplateObj.Add('code', WorkHourTemplate.Code);
                TemplateObj.Add('description', WorkHourTemplate.Description);
                TemplateObj.Add('activeWeekdays', DayPlanningMgt.GetActiveWeekdaysText(WorkHourTemplate.Code));
                TemplatesArray.Add(TemplateObj);
            until WorkHourTemplate.Next() = 0;
        TemplatesArray.WriteTo(ResultTxt);
        exit(ResultTxt);
    end;

    local procedure BuildSequenceWeekPattern(JobNo: Code[20]; JobTaskNo: Code[20]; SkillCode: Code[10]; SequenceNo: Integer): JsonObject
    var
        DayPlanning: Record "Day Planning";
        Requested: JsonObject;
        Assigned: JsonObject;
        WeekPattern: JsonObject;
        OccupiedDates: JsonArray;
        LastDate: Date;
        Weekday: Text;
    begin
        DayPlanning.SetRange("Job No.", JobNo);
        DayPlanning.SetRange("Job Task No.", JobTaskNo);
        DayPlanning.SetRange(Skill, SkillCode);
        DayPlanning.SetRange("Sequence No.", SequenceNo);
        DayPlanning.SetFilter("Plan Date", '<>%1', 0D);
        DayPlanning.SetCurrentKey("Job No.", "Job Task No.", "Plan Date", "Day Line No.");
        if DayPlanning.FindSet() then
            repeat
                if DayPlanning."Plan Date" <> LastDate then begin
                    LastDate := DayPlanning."Plan Date";
                    OccupiedDates.Add(Format(LastDate, 0, 9));
                end;
                Weekday := Format(Date2DWY(DayPlanning."Plan Date", 1), 0, 9);
                AddSequenceWeekday(Requested, Weekday, DayPlanning."Start Time Requested",
                    DayPlanning."End Time Requested", DayPlanning."Idle Minutes Requested");
                AddSequenceWeekday(Assigned, Weekday, DayPlanning."Start Time Assigned",
                    DayPlanning."End Time Assigned", DayPlanning."Idle Minutes Assigned");
            until (DayPlanning.Next() = 0);
        WeekPattern.Add('occupiedDates', OccupiedDates);
        WeekPattern.Add('requested', Requested);
        WeekPattern.Add('assigned', Assigned);
        exit(WeekPattern);
    end;

    local procedure AddSequenceWeekday(var Pattern: JsonObject; Weekday: Text; StartTime: Time; EndTime: Time; IdleMinutes: Integer)
    var
        Times: JsonArray;
    begin
        if (StartTime = 0T) or (EndTime = 0T) or Pattern.Contains(Weekday) then
            exit;
        Times.Add(Format(StartTime, 0, '<Hours24,2>:<Minutes,2>:<Seconds,2>'));
        Times.Add(Format(EndTime, 0, '<Hours24,2>:<Minutes,2>:<Seconds,2>'));
        Times.Add(Format(IdleMinutes, 0, 9));
        Pattern.Add(Weekday, Times);
    end;

    local procedure FormatEventDateTime(PlanDate: Date; PlanTime: Time): Text
    begin
        exit(Format(PlanDate, 0, '<Year4>-<Month,2>-<Day,2>') + ' ' + Format(PlanTime, 0, '<Hours24,2>:<Minutes,2>:<Seconds,2>'));
    end;

    // Shows the assignment's times and hours once the line is assigned; the bar itself stays on the requested times.
    local procedure FormatEventBarText(DayPlanning: Record "Day Planning"): Text
    begin
        if DayPlanning.Assigned then
            exit(FormatBarTimesAndHours(DayPlanning."Start Time Assigned", DayPlanning."End Time Assigned", DayPlanning."Assigned Hours"));
        exit(FormatBarTimesAndHours(DayPlanning."Start Time Requested", DayPlanning."End Time Requested", DayPlanning."Requested Hours"));
    end;

    local procedure FormatBarTimesAndHours(StartTime: Time; EndTime: Time; Hours: Decimal): Text
    begin
        exit(StrSubstNo('%1-%2 . %3h',
            Format(StartTime, 0, '<Hours24,2>:<Minutes,2>'),
            Format(EndTime, 0, '<Hours24,2>:<Minutes,2>'),
            Hours));
    end;

    #endregion JSON assembly
}
