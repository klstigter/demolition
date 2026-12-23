/// <summary>
/// Scheduling checks for floating requests. Everything here produces WARNINGS (the entered customer
/// requirements are never changed); structural errors live in table 50623 and codeunit 50620.
/// Codes: DATE_WINDOW, LOCK_DATE, TIME_WINDOW, LOCK_TIME, DURATION, IMPOSSIBLE, TASK_CONSTRAINT,
/// MAX_DURATION, UNRESOLVED.
/// </summary>
codeunit 50619 "Floating Request Validation"
{
    var
        CachedJobTask: Record "Job Task";
        CachedTaskLoaded: Boolean;

    /// <summary>
    /// Effective date window of a slot. Lower levels can only narrow: earliest = latest of (task Earliest
    /// Start Date, SNET/MSO constraint date, slot Earliest Date[, locked date]); latest = earliest of
    /// (task Latest Finish Date, FNLT/MFO constraint date, slot Latest Date[, locked date]).
    /// 0D means unbounded.
    /// </summary>
    procedure GetEffectiveDateWindow(FloatingRequest: Record "Floating Request"; IncludeLock: Boolean; var EarliestDate: Date; var LatestDate: Date)
    begin
        EarliestDate := 0D;
        LatestDate := 0D;
        LoadTask(FloatingRequest."Job No.", FloatingRequest."Job Task No.");
        NarrowEarliest(EarliestDate, CachedJobTask."Earliest Start Date");
        NarrowLatest(LatestDate, CachedJobTask."Latest Finish Date");
        if CachedJobTask."Constraint Date" <> 0D then
            case CachedJobTask."Constraint Type" of
                CachedJobTask."Constraint Type"::SNET, CachedJobTask."Constraint Type"::MSO:
                    NarrowEarliest(EarliestDate, CachedJobTask."Constraint Date");
            end;
        if CachedJobTask."Constraint Date" <> 0D then
            case CachedJobTask."Constraint Type" of
                CachedJobTask."Constraint Type"::FNLT, CachedJobTask."Constraint Type"::MFO:
                    NarrowLatest(LatestDate, CachedJobTask."Constraint Date");
            end;
        NarrowEarliest(EarliestDate, FloatingRequest."Earliest Date");
        NarrowLatest(LatestDate, FloatingRequest."Latest Date");
        if IncludeLock and FloatingRequest."Date Locked" and (FloatingRequest."Requested Date" <> 0D) then begin
            NarrowEarliest(EarliestDate, FloatingRequest."Requested Date");
            NarrowLatest(LatestDate, FloatingRequest."Requested Date");
        end;
    end;

    local procedure NarrowEarliest(var Current: Date; Candidate: Date)
    begin
        if (Candidate <> 0D) and ((Current = 0D) or (Candidate > Current)) then
            Current := Candidate;
    end;

    local procedure NarrowLatest(var Current: Date; Candidate: Date)
    begin
        if (Candidate <> 0D) and ((Current = 0D) or (Candidate < Current)) then
            Current := Candidate;
    end;

    /// <summary>Warnings of one outstanding slot against its own and its task's restrictions.</summary>
    procedure CheckSlot(FloatingRequest: Record "Floating Request"; var TempWarning: Record "Floating Request Warning" temporary)
    var
        EffEarliest: Date;
        EffLatest: Date;
        FullEarliest: Date;
        FullLatest: Date;
        WindowMinutes: Integer;
        ImpossibleDateLbl: Label 'The date restrictions of this slot and its task cannot all be met (effective earliest %1 is after effective latest %2).', Comment = '%1=Date, %2=Date';
        ImpossibleTimeLbl: Label 'The time window is too short for %1 required hour(s).', Comment = '%1=Hours';
        DateWindowLbl: Label 'Proposed date %1 is outside the allowed window %2 - %3.', Comment = '%1=Proposed date, %2=Earliest, %3=Latest';
        LockDateLbl: Label 'The date is locked to %1 but %2 is proposed.', Comment = '%1=Requested date, %2=Proposed date';
        TimeWindowLbl: Label 'Proposed time %1-%2 is outside the time window %3-%4.', Comment = '%1=Start, %2=End, %3=Window start, %4=Window end';
        LockStartLbl: Label 'The start time is locked to %1 but %2 is proposed.', Comment = '%1=Requested start, %2=Proposed start';
        LockEndLbl: Label 'The end time is locked to %1 but %2 is proposed.', Comment = '%1=Requested end, %2=Proposed end';
        DurationLbl: Label 'Proposed hours (%1) differ from the required hours (%2).', Comment = '%1=Proposed hours, %2=Required hours';
    begin
        GetEffectiveDateWindow(FloatingRequest, true, FullEarliest, FullLatest);
        if (FullEarliest <> 0D) and (FullLatest <> 0D) and (FullEarliest > FullLatest) then
            AddWarning(TempWarning, FloatingRequest, TempWarning.Severity::Warning, 'IMPOSSIBLE', StrSubstNo(ImpossibleDateLbl, FullEarliest, FullLatest));

        if (FloatingRequest."Window Start Time" <> 0T) and (FloatingRequest."Window End Time" <> 0T) then begin
            WindowMinutes := (FloatingRequest."Window End Time" - FloatingRequest."Window Start Time") div 60000;
            if WindowMinutes < Round(FloatingRequest."Required Hours" * 60, 1) + FloatingRequest."Idle Minutes" then
                AddWarning(TempWarning, FloatingRequest, TempWarning.Severity::Warning, 'IMPOSSIBLE', StrSubstNo(ImpossibleTimeLbl, FloatingRequest."Required Hours"));
        end;

        if FloatingRequest."Proposed Date" <> 0D then begin
            GetEffectiveDateWindow(FloatingRequest, false, EffEarliest, EffLatest);
            if ((EffEarliest <> 0D) and (FloatingRequest."Proposed Date" < EffEarliest)) or
               ((EffLatest <> 0D) and (FloatingRequest."Proposed Date" > EffLatest))
            then
                AddWarning(TempWarning, FloatingRequest, TempWarning.Severity::Warning, 'DATE_WINDOW', StrSubstNo(DateWindowLbl, FloatingRequest."Proposed Date", EffEarliest, EffLatest));
            if FloatingRequest."Date Locked" and (FloatingRequest."Requested Date" <> 0D) and (FloatingRequest."Proposed Date" <> FloatingRequest."Requested Date") then
                AddWarning(TempWarning, FloatingRequest, TempWarning.Severity::Warning, 'LOCK_DATE', StrSubstNo(LockDateLbl, FloatingRequest."Requested Date", FloatingRequest."Proposed Date"));
        end;

        if (FloatingRequest."Proposed Start Time" <> 0T) and (FloatingRequest."Proposed End Time" <> 0T) then begin
            if (FloatingRequest."Window Start Time" <> 0T) and (FloatingRequest."Proposed Start Time" < FloatingRequest."Window Start Time") or
               (FloatingRequest."Window End Time" <> 0T) and (FloatingRequest."Proposed End Time" > FloatingRequest."Window End Time")
            then
                AddWarning(TempWarning, FloatingRequest, TempWarning.Severity::Warning, 'TIME_WINDOW',
                    StrSubstNo(TimeWindowLbl, FloatingRequest."Proposed Start Time", FloatingRequest."Proposed End Time", FloatingRequest."Window Start Time", FloatingRequest."Window End Time"));
            if FloatingRequest."Start Time Locked" and (FloatingRequest."Requested Start Time" <> 0T) and (FloatingRequest."Proposed Start Time" <> FloatingRequest."Requested Start Time") then
                AddWarning(TempWarning, FloatingRequest, TempWarning.Severity::Warning, 'LOCK_TIME', StrSubstNo(LockStartLbl, FloatingRequest."Requested Start Time", FloatingRequest."Proposed Start Time"));
            if FloatingRequest."End Time Locked" and (FloatingRequest."Requested End Time" <> 0T) and (FloatingRequest."Proposed End Time" <> FloatingRequest."Requested End Time") then
                AddWarning(TempWarning, FloatingRequest, TempWarning.Severity::Warning, 'LOCK_TIME', StrSubstNo(LockEndLbl, FloatingRequest."Requested End Time", FloatingRequest."Proposed End Time"));
            if FloatingRequest."Proposed Hours" <> FloatingRequest."Required Hours" then
                AddWarning(TempWarning, FloatingRequest, TempWarning.Severity::Warning, 'DURATION', StrSubstNo(DurationLbl, FloatingRequest."Proposed Hours", FloatingRequest."Required Hours"));
        end;
    end;

    /// <summary>
    /// Task span and DHTMLX constraint check. Span = earliest/latest of all actual Day Planning of the task and
    /// the proposed dates of its OUTSTANDING floating requests (accepted sources are excluded: their Day Planning
    /// line represents them). Undated outstanding work is reported as UNRESOLVED instead of being assumed to fit.
    /// ASAP/ALAP are preferences and never produce a bound warning.
    /// </summary>
    procedure CheckTask(JobNo: Code[20]; JobTaskNo: Code[20]; var TempWarning: Record "Floating Request Warning" temporary)
    var
        DayPlanning: Record "Day Planning";
        FloatingRequest: Record "Floating Request";
        SpanStart: Date;
        SpanEnd: Date;
        Undated: Integer;
        SpanDays: Integer;
        UnresolvedLbl: Label '%1 outstanding request(s) have no proposed date yet: the task cannot be shown to meet its constraints.', Comment = '%1=Count';
        TaskStartLbl: Label 'The first work (%1) is before the task Earliest Start Date (%2).', Comment = '%1=Date, %2=Date';
        TaskFinishLbl: Label 'The last work (%1) is after the task Latest Finish Date (%2).', Comment = '%1=Date, %2=Date';
        ConstraintLbl: Label 'The planning constraint %1 %2 is not met by the work span %3 - %4.', Comment = '%1=Constraint type, %2=Constraint date, %3=Start, %4=End';
        MaxDurLbl: Label 'The work spans %1 day(s), more than the Max Duration of %2.', Comment = '%1=Days, %2=Max duration';
    begin
        LoadTask(JobNo, JobTaskNo);

        DayPlanning.SetCurrentKey("Job No.", "Job Task No.", "Plan Date");
        DayPlanning.SetRange("Job No.", JobNo);
        DayPlanning.SetRange("Job Task No.", JobTaskNo);
        DayPlanning.SetFilter("Plan Date", '<>%1', 0D);
        if DayPlanning.FindFirst() then
            SpanStart := DayPlanning."Plan Date";
        if DayPlanning.FindLast() then
            SpanEnd := DayPlanning."Plan Date";

        FloatingRequest.SetCurrentKey(Status, "Job No.", "Job Task No.");
        FloatingRequest.SetRange(Status, FloatingRequest.Status::Outstanding);
        FloatingRequest.SetRange("Job No.", JobNo);
        FloatingRequest.SetRange("Job Task No.", JobTaskNo);
        if FloatingRequest.FindSet() then
            repeat
                if FloatingRequest."Proposed Date" = 0D then
                    Undated += 1
                else begin
                    if (SpanStart = 0D) or (FloatingRequest."Proposed Date" < SpanStart) then
                        SpanStart := FloatingRequest."Proposed Date";
                    if FloatingRequest."Proposed Date" > SpanEnd then
                        SpanEnd := FloatingRequest."Proposed Date";
                end;
            until FloatingRequest.Next() = 0;

        if Undated > 0 then
            AddTaskWarning(TempWarning, JobNo, JobTaskNo, 'UNRESOLVED', StrSubstNo(UnresolvedLbl, Undated));
        if (SpanStart = 0D) or (SpanEnd = 0D) then
            exit;

        if (CachedJobTask."Earliest Start Date" <> 0D) and (SpanStart < CachedJobTask."Earliest Start Date") then
            AddTaskWarning(TempWarning, JobNo, JobTaskNo, 'TASK_CONSTRAINT', StrSubstNo(TaskStartLbl, SpanStart, CachedJobTask."Earliest Start Date"));
        if (CachedJobTask."Latest Finish Date" <> 0D) and (SpanEnd > CachedJobTask."Latest Finish Date") then
            AddTaskWarning(TempWarning, JobNo, JobTaskNo, 'TASK_CONSTRAINT', StrSubstNo(TaskFinishLbl, SpanEnd, CachedJobTask."Latest Finish Date"));

        if CachedJobTask."Constraint Date" <> 0D then
            if ConstraintViolated(CachedJobTask."Constraint Type", CachedJobTask."Constraint Date", SpanStart, SpanEnd) then
                AddTaskWarning(TempWarning, JobNo, JobTaskNo, 'TASK_CONSTRAINT',
                    StrSubstNo(ConstraintLbl, CachedJobTask."Constraint Type", CachedJobTask."Constraint Date", SpanStart, SpanEnd));

        // Max Duration is inclusive (End - Start + 1), as CalculateDuration/UpdateConstraintCalcDates already do.
        SpanDays := SpanEnd - SpanStart + 1;
        if (CachedJobTask."Max Duration" > 0) and (SpanDays > CachedJobTask."Max Duration") then
            AddTaskWarning(TempWarning, JobNo, JobTaskNo, 'MAX_DURATION', StrSubstNo(MaxDurLbl, SpanDays, CachedJobTask."Max Duration"));
    end;

    local procedure ConstraintViolated(ConstraintType: Enum "Job Task Constraint Type"; ConstraintDate: Date; SpanStart: Date; SpanEnd: Date): Boolean
    begin
        case ConstraintType of
            ConstraintType::SNET:
                exit(SpanStart < ConstraintDate);
            ConstraintType::SNLT:
                exit(SpanStart > ConstraintDate);
            ConstraintType::FNET:
                exit(SpanEnd < ConstraintDate);
            ConstraintType::FNLT:
                exit(SpanEnd > ConstraintDate);
            ConstraintType::MSO:
                exit(SpanStart <> ConstraintDate);
            ConstraintType::MFO:
                exit(SpanEnd <> ConstraintDate);
        end;
        exit(false); // ASAP / ALAP are preferences only
    end;

    /// <summary>Slot warnings of every slot in FloatingRequest's current filter (outstanding ones only) plus the task checks of each distinct task.</summary>
    procedure CheckAll(var FloatingRequest: Record "Floating Request"; var TempWarning: Record "Floating Request Warning" temporary)
    var
        Tasks: List of [Text];
        TaskKey: Text;
    begin
        if FloatingRequest.FindSet() then
            repeat
                if FloatingRequest.Status = FloatingRequest.Status::Outstanding then
                    CheckSlot(FloatingRequest, TempWarning);
                TaskKey := FloatingRequest."Job No." + '|' + FloatingRequest."Job Task No.";
                if not Tasks.Contains(TaskKey) then begin
                    Tasks.Add(TaskKey);
                    CheckTask(FloatingRequest."Job No.", FloatingRequest."Job Task No.", TempWarning);
                end;
            until FloatingRequest.Next() = 0;
    end;

    procedure AddWarning(var TempWarning: Record "Floating Request Warning" temporary; FloatingRequest: Record "Floating Request"; Severity: Option Warning,Error; WarningCode: Code[20]; MessageText: Text)
    begin
        InsertWarning(TempWarning, FloatingRequest."Entry No.", FloatingRequest."Job No.", FloatingRequest."Job Task No.", Severity, WarningCode, MessageText);
    end;

    procedure AddTaskWarning(var TempWarning: Record "Floating Request Warning" temporary; JobNo: Code[20]; JobTaskNo: Code[20]; WarningCode: Code[20]; MessageText: Text)
    begin
        InsertWarning(TempWarning, 0, JobNo, JobTaskNo, TempWarning.Severity::Warning, WarningCode, MessageText);
    end;

    local procedure InsertWarning(var TempWarning: Record "Floating Request Warning" temporary; EntryNo: Integer; JobNo: Code[20]; JobTaskNo: Code[20]; Severity: Option Warning,Error; WarningCode: Code[20]; MessageText: Text)
    var
        NextEntryNo: Integer;
    begin
        NextEntryNo := 1;
        if TempWarning.FindLast() then
            NextEntryNo := TempWarning."Entry No." + 1;
        TempWarning.Init();
        TempWarning."Entry No." := NextEntryNo;
        TempWarning."Floating Request Entry No." := EntryNo;
        TempWarning."Job No." := JobNo;
        TempWarning."Job Task No." := JobTaskNo;
        TempWarning.Severity := Severity;
        TempWarning.Code := WarningCode;
        TempWarning.Message := CopyStr(MessageText, 1, MaxStrLen(TempWarning.Message));
        TempWarning.Insert();
    end;

    local procedure LoadTask(JobNo: Code[20]; JobTaskNo: Code[20])
    begin
        if CachedTaskLoaded and (CachedJobTask."Job No." = JobNo) and (CachedJobTask."Job Task No." = JobTaskNo) then
            exit;
        Clear(CachedJobTask);
        CachedTaskLoaded := CachedJobTask.Get(JobNo, JobTaskNo);
    end;
}
