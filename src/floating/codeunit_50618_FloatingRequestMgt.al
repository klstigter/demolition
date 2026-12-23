/// <summary>
/// Generation, working-day mapping and proposed-placement persistence for Floating Requests (table 50623).
/// Sequence identity is the Day Planning one: (Job No., Job Task No., Skill, Sequence No.). A new sequence
/// number must be free in BOTH Floating Request and Day Planning.
/// </summary>
codeunit 50618 "Floating Request Mgt."
{
    var
        DayPlanningMgt: Codeunit "Day Plannings Mgt.";

    #region Defaults

    /// <summary>Work-Hour Template of the Job Task, else the Daily Optimizer Setup default, else blank (every weekday active).</summary>
    procedure GetTemplateCode(JobNo: Code[20]; JobTaskNo: Code[20]): Code[20]
    var
        JobTask: Record "Job Task";
        DailyOptimizerSetup: Record "Daily Optimizer Setup";
    begin
        if JobTask.Get(JobNo, JobTaskNo) then
            if JobTask."Work Hour Template" <> '' then
                exit(JobTask."Work Hour Template");
        if DailyOptimizerSetup.Get() then
            exit(DailyOptimizerSetup."Work hour Template");
        exit('');
    end;

    /// <summary>Default day times/idle of the template; 07:00-16:00 when it has none (same fallback as the sequence generator).</summary>
    procedure GetTemplateDefaults(TemplateCode: Code[20]; var StartTime: Time; var EndTime: Time; var IdleMinutes: Integer; var Hours: Decimal)
    var
        WorkHourTemplate: Record "Work-Hour Template";
    begin
        StartTime := 070000T;
        EndTime := 160000T;
        IdleMinutes := 0;
        if TemplateCode <> '' then
            if WorkHourTemplate.Get(TemplateCode) then begin
                IdleMinutes := WorkHourTemplate."Non Working Minutes";
                if (WorkHourTemplate."Default Start Time" <> 0T) and (WorkHourTemplate."Default End Time" <> 0T) then begin
                    StartTime := WorkHourTemplate."Default Start Time";
                    EndTime := WorkHourTemplate."Default End Time";
                end;
            end;
        Hours := ((EndTime - StartTime) div 60000 - IdleMinutes) / 60;
    end;

    #endregion

    #region Sequence numbers

    /// <summary>Lowest sequence number (from 1) used by neither Floating Request nor Day Planning for the Job/Task/Skill.</summary>
    procedure GetNextFreeSequenceNo(JobNo: Code[20]; JobTaskNo: Code[20]; SkillCode: Code[20]): Integer
    var
        FloatingRequest: Record "Floating Request";
        DayPlanning: Record "Day Planning";
        Candidate: Integer;
    begin
        FloatingRequest.SetCurrentKey("Job No.", "Job Task No.", Skill, "Sequence No.");
        FloatingRequest.SetRange("Job No.", JobNo);
        FloatingRequest.SetRange("Job Task No.", JobTaskNo);
        FloatingRequest.SetRange(Skill, SkillCode);
        DayPlanning.SetRange("Job No.", JobNo);
        DayPlanning.SetRange("Job Task No.", JobTaskNo);
        DayPlanning.SetRange(Skill, SkillCode);
        Candidate := 1;
        repeat
            FloatingRequest.SetRange("Sequence No.", Candidate);
            DayPlanning.SetRange("Sequence No.", Candidate);
            if FloatingRequest.IsEmpty() and DayPlanning.IsEmpty() then
                exit(Candidate);
            Candidate += 1;
        until false;
    end;

    local procedure SequenceExists(JobNo: Code[20]; JobTaskNo: Code[20]; SkillCode: Code[20]; SequenceNo: Integer): Boolean
    var
        FloatingRequest: Record "Floating Request";
        DayPlanning: Record "Day Planning";
    begin
        FloatingRequest.SetRange("Job No.", JobNo);
        FloatingRequest.SetRange("Job Task No.", JobTaskNo);
        FloatingRequest.SetRange(Skill, SkillCode);
        FloatingRequest.SetRange("Sequence No.", SequenceNo);
        if not FloatingRequest.IsEmpty() then
            exit(true);
        DayPlanning.SetRange("Job No.", JobNo);
        DayPlanning.SetRange("Job Task No.", JobTaskNo);
        DayPlanning.SetRange(Skill, SkillCode);
        DayPlanning.SetRange("Sequence No.", SequenceNo);
        exit(not DayPlanning.IsEmpty());
    end;

    #endregion

    #region Generation

    /// <summary>
    /// Quick request: NoOfPeople slots, each in its own sequence (one person per sequence), relative workday 1, no
    /// date, no resource. Hours = 0 takes the full-day hours, times and idle from the Work-Hour Template; otherwise
    /// the slot has no requested times (the demand is the hours, not a time window).
    /// </summary>
    procedure QuickCreate(JobNo: Code[20]; JobTaskNo: Code[20]; SkillCode: Code[20]; NoOfPeople: Integer; Hours: Decimal; EarliestDate: Date; LatestDate: Date; WindowStart: Time; WindowEnd: Time): Integer
    var
        FloatingRequest: Record "Floating Request";
        StartTime: Time;
        EndTime: Time;
        IdleMinutes: Integer;
        TemplateHours: Decimal;
        Person: Integer;
        NoPeopleErr: Label 'Number of people must be at least 1.';
    begin
        if NoOfPeople < 1 then
            Error(NoPeopleErr);
        if Hours = 0 then begin
            GetTemplateDefaults(GetTemplateCode(JobNo, JobTaskNo), StartTime, EndTime, IdleMinutes, TemplateHours);
            Hours := TemplateHours;
        end;
        for Person := 1 to NoOfPeople do begin
            FloatingRequest.Init();
            FloatingRequest."Entry No." := 0;
            FloatingRequest."Job No." := JobNo;
            FloatingRequest."Job Task No." := JobTaskNo;
            FloatingRequest.Skill := SkillCode;
            FloatingRequest."Sequence No." := GetNextFreeSequenceNo(JobNo, JobTaskNo, SkillCode);
            FloatingRequest."Relative Workday No." := 1;
            FloatingRequest."Required Hours" := Hours;
            FloatingRequest."Earliest Date" := EarliestDate;
            FloatingRequest."Latest Date" := LatestDate;
            FloatingRequest."Window Start Time" := WindowStart;
            FloatingRequest."Window End Time" := WindowEnd;
            if StartTime <> 0T then begin
                FloatingRequest."Requested Start Time" := StartTime;
                FloatingRequest."Requested End Time" := EndTime;
                FloatingRequest."Idle Minutes" := IdleMinutes;
            end;
            FloatingRequest.Insert(true);
        end;
        exit(NoOfPeople);
    end;

    /// <summary>
    /// Multi-day pattern: workdays 1..N for each of "No. of Resources" people, one sequence per person, relative
    /// positions only (no dates). Requested times/hours come from the buffer or else the Work-Hour Template.
    /// </summary>
    procedure GenerateMultiDay(var Buf: Record "Pre DayPlanning Request Buf." temporary; JobNo: Code[20]; JobTaskNo: Code[20]): Integer
    var
        FloatingRequest: Record "Floating Request";
        StartTime: Time;
        EndTime: Time;
        IdleMinutes: Integer;
        Hours: Decimal;
        Person: Integer;
        Workday: Integer;
        Created: Integer;
        SequenceNo: Integer;
        WorkdaysErr: Label 'Number of workdays must be at least 1.';
    begin
        if Buf."Number of Workdays" < 1 then
            Error(WorkdaysErr);
        ResolveSlotTimes(Buf, JobNo, JobTaskNo, StartTime, EndTime, IdleMinutes, Hours);
        for Person := 1 to Buf."No. of Resources" do begin
            SequenceNo := GetNextFreeSequenceNo(JobNo, JobTaskNo, Buf.Skill);
            for Workday := 1 to Buf."Number of Workdays" do begin
                InitFromBuffer(FloatingRequest, Buf, JobNo, JobTaskNo, SequenceNo, StartTime, EndTime, IdleMinutes, Hours);
                FloatingRequest."Relative Workday No." := Workday;
                FloatingRequest.Insert(true);
                Created += 1;
            end;
        end;
        exit(Created);
    end;

    /// <summary>
    /// Recurring weekdays (e.g. every Monday and Friday): until the absolute To Date OR for a fixed number of
    /// occurrences - exactly one of the two. Creates dated slots (Requested = Proposed Date; locked when the buffer
    /// says so), skipping non-working days when "Skip Non-Working Days" is on.
    /// </summary>
    procedure GenerateRecurring(var Buf: Record "Pre DayPlanning Request Buf." temporary; JobNo: Code[20]; JobTaskNo: Code[20]): Integer
    var
        FloatingRequest: Record "Floating Request";
        TemplateCode: Code[20];
        StartTime: Time;
        EndTime: Time;
        IdleMinutes: Integer;
        Hours: Decimal;
        Person: Integer;
        d: Date;
        Occurrence: Integer;
        Created: Integer;
        SequenceNo: Integer;
        ScanDays: Integer;
        EndOrOccErr: Label 'Enter either a To Date or a Number of Occurrences, not both and not neither.';
        FromErr: Label 'From Date must have a value.';
        WeekdayErr: Label 'Select at least one weekday.';
        NoDaysErr: Label 'No working day matches the selected weekdays within the range.';
    begin
        if Buf."Start Date" = 0D then
            Error(FromErr);
        if (Buf."End Date" <> 0D) = (Buf."Number of Occurrences" > 0) then
            Error(EndOrOccErr);
        if not (Buf.Monday or Buf.Tuesday or Buf.Wednesday or Buf.Thursday or Buf.Friday or Buf.Saturday or Buf.Sunday) then
            Error(WeekdayErr);
        TemplateCode := ResolveTemplate(Buf, JobNo, JobTaskNo);
        ResolveSlotTimes(Buf, JobNo, JobTaskNo, StartTime, EndTime, IdleMinutes, Hours);
        for Person := 1 to Buf."No. of Resources" do begin
            SequenceNo := GetNextFreeSequenceNo(JobNo, JobTaskNo, Buf.Skill);
            d := Buf."Start Date";
            Occurrence := 0;
            ScanDays := 0;
            while ((Buf."End Date" <> 0D) and (d <= Buf."End Date")) or ((Buf."Number of Occurrences" > 0) and (Occurrence < Buf."Number of Occurrences")) do begin
                if IsWeekdaySelected(Buf, Date2DWY(d, 1)) then
                    if (not Buf."Skip Non-Working Days") or DayPlanningMgt.IsActiveWorkDay(TemplateCode, d) then begin
                        Occurrence += 1;
                        InitFromBuffer(FloatingRequest, Buf, JobNo, JobTaskNo, SequenceNo, StartTime, EndTime, IdleMinutes, Hours);
                        FloatingRequest."Relative Workday No." := 0;
                        FloatingRequest."Requested Date" := d;
                        FloatingRequest."Date Locked" := Buf."Date Locked";
                        FloatingRequest."Proposed Date" := d;
                        FloatingRequest."Proposed Start Time" := StartTime;
                        FloatingRequest."Proposed End Time" := EndTime;
                        FloatingRequest.Insert(true);
                        Created += 1;
                    end;
                d += 1;
                ScanDays += 1;
                if ScanDays > 3660 then
                    Error(NoDaysErr);
            end;
        end;
        exit(Created);
    end;

    /// <summary>Dispatches the generator dialog (page 50657) result: Floating Mode Workdays or Recurring.</summary>
    procedure GenerateFromBuffer(var Buf: Record "Pre DayPlanning Request Buf." temporary; JobNo: Code[20]; JobTaskNo: Code[20]): Integer
    begin
        if Buf."Floating Mode" = Buf."Floating Mode"::Recurring then
            exit(GenerateRecurring(Buf, JobNo, JobTaskNo));
        exit(GenerateMultiDay(Buf, JobNo, JobTaskNo));
    end;

    local procedure ResolveTemplate(var Buf: Record "Pre DayPlanning Request Buf." temporary; JobNo: Code[20]; JobTaskNo: Code[20]): Code[20]
    begin
        if Buf."Work-Hour Template" <> '' then
            exit(Buf."Work-Hour Template");
        exit(GetTemplateCode(JobNo, JobTaskNo));
    end;

    local procedure ResolveSlotTimes(var Buf: Record "Pre DayPlanning Request Buf." temporary; JobNo: Code[20]; JobTaskNo: Code[20]; var StartTime: Time; var EndTime: Time; var IdleMinutes: Integer; var Hours: Decimal)
    var
        TemplateStart: Time;
        TemplateEnd: Time;
        TemplateIdle: Integer;
        TemplateHours: Decimal;
    begin
        GetTemplateDefaults(ResolveTemplate(Buf, JobNo, JobTaskNo), TemplateStart, TemplateEnd, TemplateIdle, TemplateHours);
        StartTime := TemplateStart;
        EndTime := TemplateEnd;
        if (Buf."DayPlanning Start" <> 0T) and (Buf."DayPlanning End" <> 0T) then begin
            StartTime := Buf."DayPlanning Start";
            EndTime := Buf."DayPlanning End";
        end;
        IdleMinutes := TemplateIdle;
        Hours := ((EndTime - StartTime) div 60000 - IdleMinutes) / 60;
        if Buf."Required Hours" > 0 then
            Hours := Buf."Required Hours";
    end;

    local procedure InitFromBuffer(var FloatingRequest: Record "Floating Request"; var Buf: Record "Pre DayPlanning Request Buf." temporary; JobNo: Code[20]; JobTaskNo: Code[20]; SequenceNo: Integer; StartTime: Time; EndTime: Time; IdleMinutes: Integer; Hours: Decimal)
    begin
        FloatingRequest.Init();
        FloatingRequest."Entry No." := 0;
        FloatingRequest."Job No." := JobNo;
        FloatingRequest."Job Task No." := JobTaskNo;
        FloatingRequest.Skill := Buf.Skill;
        FloatingRequest."Sequence No." := SequenceNo;
        FloatingRequest.Description := Buf.Description;
        FloatingRequest."Order Intake No." := Buf."Document No.";
        FloatingRequest."Required Hours" := Hours;
        FloatingRequest."Idle Minutes" := IdleMinutes;
        FloatingRequest."Requested Start Time" := StartTime;
        FloatingRequest."Requested End Time" := EndTime;
        FloatingRequest."Start Time Locked" := Buf."Start Time Locked";
        FloatingRequest."End Time Locked" := Buf."End Time Locked";
        FloatingRequest."Earliest Date" := Buf."Floating Earliest Date";
        FloatingRequest."Latest Date" := Buf."Floating Latest Date";
        FloatingRequest."Window Start Time" := Buf."Window Start";
        FloatingRequest."Window End Time" := Buf."Window End";
    end;

    local procedure IsWeekdaySelected(var Buf: Record "Pre DayPlanning Request Buf." temporary; IsoWeekday: Integer): Boolean
    begin
        case IsoWeekday of
            1:
                exit(Buf.Monday);
            2:
                exit(Buf.Tuesday);
            3:
                exit(Buf.Wednesday);
            4:
                exit(Buf.Thursday);
            5:
                exit(Buf.Friday);
            6:
                exit(Buf.Saturday);
            7:
                exit(Buf.Sunday);
        end;
        exit(false);
    end;

    #endregion

    #region Workday mapping and anchor

    /// <summary>
    /// Maps relative workday N (1 = first) to a date: walks forward from Anchor counting days on which
    /// IsActiveWorkDay is true (template weekdays + Base Calendar). A non-working anchor therefore means
    /// Workday 1 = the first working day on/after the anchor.
    /// </summary>
    procedure MapRelativeWorkday(Anchor: Date; WorkdayNo: Integer; TemplateCode: Code[20]): Date
    var
        d: Date;
        Counted: Integer;
        Scanned: Integer;
        NoWorkdayErr: Label 'No working day found within 3660 days after %1.', Comment = '%1=Anchor date';
    begin
        if WorkdayNo < 1 then
            exit(0D);
        d := Anchor;
        while Scanned <= 3660 do begin
            if DayPlanningMgt.IsActiveWorkDay(TemplateCode, d) then begin
                Counted += 1;
                if Counted = WorkdayNo then
                    exit(d);
            end;
            d += 1;
            Scanned += 1;
        end;
        Error(NoWorkdayErr, Anchor);
    end;

    /// <summary>
    /// Sets Proposed Date for the relative outstanding slots of the task (optionally one skill) from the candidate
    /// Workday 1 date. Date-locked slots keep their Requested Date; accepted slots and slots without a relative
    /// position are skipped. Requirement fields are never touched. Returns the number of modified slots.
    /// </summary>
    procedure ApplyAnchor(JobNo: Code[20]; JobTaskNo: Code[20]; Anchor: Date; SkillFilter: Code[20]): Integer
    var
        FloatingRequest: Record "Floating Request";
        TemplateCode: Code[20];
        NewDate: Date;
        Modified: Integer;
    begin
        FloatingRequest.LockTable();
        FloatingRequest.SetCurrentKey(Status, "Job No.", "Job Task No.");
        FloatingRequest.SetRange(Status, FloatingRequest.Status::Outstanding);
        FloatingRequest.SetRange("Job No.", JobNo);
        FloatingRequest.SetRange("Job Task No.", JobTaskNo);
        if SkillFilter <> '' then
            FloatingRequest.SetRange(Skill, SkillFilter);
        TemplateCode := GetTemplateCode(JobNo, JobTaskNo);
        if FloatingRequest.FindSet() then
            repeat
                NewDate := 0D;
                if FloatingRequest."Date Locked" and (FloatingRequest."Requested Date" <> 0D) then
                    NewDate := FloatingRequest."Requested Date"
                else
                    if FloatingRequest."Relative Workday No." > 0 then
                        NewDate := MapRelativeWorkday(Anchor, FloatingRequest."Relative Workday No.", TemplateCode);
                if (NewDate <> 0D) and (NewDate <> FloatingRequest."Proposed Date") then begin
                    FloatingRequest."Proposed Date" := NewDate;
                    SetDefaultProposedTimes(FloatingRequest, TemplateCode);
                    FloatingRequest.Modify(true);
                    Modified += 1;
                end;
            until FloatingRequest.Next() = 0;
        exit(Modified);
    end;

    /// <summary>
    /// Persists what the CPO shows for outstanding slots that have NO Proposed Date yet: a relative slot gets the date
    /// of its workday for Anchor, a date-locked slot its Requested Date; empty proposed times are defaulted like
    /// ApplyAnchor does. Slots that already have a Proposed Date are never touched. Idempotent. The version number is
    /// kept (this materialises the displayed placement, it is not a change the planner has to re-read). Returns the
    /// number of slots filled.
    /// </summary>
    procedure FillUndatedProposals(JobNo: Code[20]; JobTaskNo: Code[20]; Anchor: Date; EntryNos: List of [Integer]): Integer
    var
        FloatingRequest: Record "Floating Request";
        TemplateCode: Code[20];
        EntryNo: Integer;
        NewDate: Date;
        OldVersion: Integer;
        Filled: Integer;
    begin
        if Anchor = 0D then
            Anchor := Today();
        TemplateCode := GetTemplateCode(JobNo, JobTaskNo);
        foreach EntryNo in EntryNos do
            if FloatingRequest.Get(EntryNo) then
                if (FloatingRequest.Status = FloatingRequest.Status::Outstanding) and (FloatingRequest."Proposed Date" = 0D) and
                   (FloatingRequest."Job No." = JobNo) and (FloatingRequest."Job Task No." = JobTaskNo)
                then begin
                    NewDate := 0D;
                    if FloatingRequest."Date Locked" and (FloatingRequest."Requested Date" <> 0D) then
                        NewDate := FloatingRequest."Requested Date"
                    else
                        if FloatingRequest."Relative Workday No." > 0 then
                            NewDate := MapRelativeWorkday(Anchor, FloatingRequest."Relative Workday No.", TemplateCode);
                    if NewDate <> 0D then begin
                        OldVersion := FloatingRequest."Version No.";
                        FloatingRequest."Proposed Date" := NewDate;
                        SetDefaultProposedTimes(FloatingRequest, TemplateCode);
                        FloatingRequest.Modify(true);
                        FloatingRequest."Version No." := OldVersion;
                        FloatingRequest.Modify(false);
                        Filled += 1;
                    end;
                end;
        exit(Filled);
    end;

    /// <summary>
    /// Applies the placement the CPO shows after view-only moves (scrollbar carry, bar drag): payload
    /// {"viewDates":[{id, date, toSequenceNo?, newSequence?}]} (absent = nothing). Outstanding slots get Proposed Date
    /// := date (not for date-locked slots; empty proposed times are defaulted), toSequenceNo = an existing sequence of
    /// the same skill, newSequence = a view-only sequence number: all rows with the same number share ONE new sequence
    /// (next free number). The version number is kept. Called right before preview/accept only.
    /// </summary>
    procedure ApplyViewDates(PayloadJson: Text): Integer
    var
        FloatingRequest: Record "Floating Request";
        Root: JsonObject;
        Token: JsonToken;
        Rows: JsonArray;
        Row: JsonObject;
        NewDate: Date;
        OldVersion: Integer;
        ToSeq: Integer;
        ViewSeq: Integer;
        SeqKey: Text;
        NewSeqs: Dictionary of [Text, Integer];
        i: Integer;
        Applied: Integer;
    begin
        if not Root.ReadFrom(PayloadJson) then
            exit(0);
        if not Root.Get('viewDates', Token) then
            exit(0);
        Rows := Token.AsArray();
        for i := 0 to Rows.Count() - 1 do begin
            Rows.Get(i, Token);
            Row := Token.AsObject();
            NewDate := ParseIsoDate(GetText(Row, 'date'));
            ToSeq := GetInt(Row, 'toSequenceNo', 0);
            ViewSeq := GetInt(Row, 'newSequence', 0);
            if FloatingRequest.Get(GetInt(Row, 'id', 0)) then
                if FloatingRequest.Status = FloatingRequest.Status::Outstanding then begin
                    OldVersion := FloatingRequest."Version No.";
                    if (NewDate <> 0D) and not FloatingRequest."Date Locked" then begin
                        FloatingRequest."Proposed Date" := NewDate;
                        SetDefaultProposedTimes(FloatingRequest, GetTemplateCode(FloatingRequest."Job No.", FloatingRequest."Job Task No."));
                    end;
                    if ToSeq > 0 then begin
                        CheckTargetSequence(FloatingRequest, ToSeq);
                        FloatingRequest."Sequence No." := ToSeq;
                    end else
                        if ViewSeq > 0 then begin
                            SeqKey := FloatingRequest."Job No." + '|' + FloatingRequest."Job Task No." + '|' + FloatingRequest.Skill + '|' + Format(ViewSeq);
                            if not NewSeqs.ContainsKey(SeqKey) then
                                NewSeqs.Add(SeqKey, GetNextFreeSequenceNo(FloatingRequest."Job No.", FloatingRequest."Job Task No.", FloatingRequest.Skill));
                            FloatingRequest."Sequence No." := NewSeqs.Get(SeqKey);
                        end;
                    FloatingRequest.Modify(true);
                    FloatingRequest."Version No." := OldVersion;
                    FloatingRequest.Modify(false);
                    Applied += 1;
                end;
        end;
        exit(Applied);
    end;

    /// <summary>Fills empty proposed times: requested times, else the window start, else the template start; the end follows the demand.</summary>
    local procedure SetDefaultProposedTimes(var FloatingRequest: Record "Floating Request"; TemplateCode: Code[20])
    var
        TemplateStart: Time;
        TemplateEnd: Time;
        TemplateIdle: Integer;
        TemplateHours: Decimal;
        StartTime: Time;
        EndTime: Time;
    begin
        if (FloatingRequest."Proposed Start Time" <> 0T) and (FloatingRequest."Proposed End Time" <> 0T) then
            exit;
        if (FloatingRequest."Requested Start Time" <> 0T) and (FloatingRequest."Requested End Time" <> 0T) then begin
            FloatingRequest."Proposed Start Time" := FloatingRequest."Requested Start Time";
            FloatingRequest."Proposed End Time" := FloatingRequest."Requested End Time";
            exit;
        end;
        GetTemplateDefaults(TemplateCode, TemplateStart, TemplateEnd, TemplateIdle, TemplateHours);
        StartTime := TemplateStart;
        if FloatingRequest."Window Start Time" <> 0T then
            StartTime := FloatingRequest."Window Start Time";
        EndTime := StartTime + (Round(FloatingRequest."Required Hours" * 60, 1) + FloatingRequest."Idle Minutes") * 60000;
        if EndTime <= StartTime then
            exit; // would pass midnight: leave the times for the planner
        FloatingRequest."Proposed Start Time" := StartTime;
        FloatingRequest."Proposed End Time" := EndTime;
    end;

    #endregion

    #region Persistence of proposed placements and moves

    /// <summary>
    /// Saves a batch of proposed placements in one transaction: [{id, version, proposedDate, proposedStart,
    /// proposedEnd, toSequenceNo?}] (or {"placements":[...]}). Every row is validated first (exists, outstanding,
    /// version matches, valid interval, valid target sequence), then all rows are written. A stale version raises
    /// an error and nothing is written. Requirement/lock fields are never changed. Returns the number of rows saved.
    /// </summary>
    procedure SaveProposedPlacements(PayloadJson: Text): Integer
    var
        FloatingRequest: Record "Floating Request";
        Root: JsonToken;
        Rows: JsonArray;
        Token: JsonToken;
        Row: JsonObject;
        Ids: List of [Integer];
        ProposedDates: List of [Date];
        ProposedStarts: List of [Time];
        ProposedEnds: List of [Time];
        TargetSeqs: List of [Integer];
        NewSeqs: Dictionary of [Text, Integer];
        EntryNo: Integer;
        Version: Integer;
        PDate: Date;
        PStart: Time;
        PEnd: Time;
        ToSeq: Integer;
        i: Integer;
        PayloadErr: Label 'The placement payload is not valid JSON.';
        NotOutstandingErr: Label 'Floating Request %1 is no longer outstanding.', Comment = '%1=Entry No.';
        StaleErr: Label 'Floating Request %1 was changed by someone else (version %2, you saw %3). Reload and try again.', Comment = '%1=Entry No., %2=Current version, %3=Version seen';
        DuplicateErr: Label 'Floating Request %1 appears more than once in the payload.', Comment = '%1=Entry No.';
        IntervalErr: Label 'The proposed end time must be later than the start time for Floating Request %1.', Comment = '%1=Entry No.';
    begin
        FloatingRequest.LockTable();
        if not Root.ReadFrom(PayloadJson) then
            Error(PayloadErr);
        if Root.IsObject() then begin
            Root.AsObject().Get('placements', Token);
            Rows := Token.AsArray();
        end else
            Rows := Root.AsArray();

        // Phase 1: validate everything, collect parsed values
        for i := 0 to Rows.Count() - 1 do begin
            Rows.Get(i, Token);
            Row := Token.AsObject();
            EntryNo := GetInt(Row, 'id', 0);
            Version := GetInt(Row, 'version', 0);
            if Ids.Contains(EntryNo) then
                Error(DuplicateErr, EntryNo);
            FloatingRequest.Get(EntryNo);
            if FloatingRequest.Status <> FloatingRequest.Status::Outstanding then
                Error(NotOutstandingErr, EntryNo);
            if FloatingRequest."Version No." <> Version then
                Error(StaleErr, EntryNo, FloatingRequest."Version No.", Version);
            PDate := ParseIsoDate(GetText(Row, 'proposedDate'));
            PStart := ParseHhMm(GetText(Row, 'proposedStart'));
            PEnd := ParseHhMm(GetText(Row, 'proposedEnd'));
            if (PStart <> 0T) and (PEnd <> 0T) and (PEnd <= PStart) then
                Error(IntervalErr, EntryNo);
            ToSeq := GetInt(Row, 'toSequenceNo', -1);
            if ToSeq >= 0 then
                CheckTargetSequence(FloatingRequest, ToSeq);
            Ids.Add(EntryNo);
            ProposedDates.Add(PDate);
            ProposedStarts.Add(PStart);
            ProposedEnds.Add(PEnd);
            TargetSeqs.Add(ToSeq);
        end;

        // Phase 2: write
        for i := 1 to Ids.Count() do begin
            FloatingRequest.Get(Ids.Get(i));
            FloatingRequest."Proposed Date" := ProposedDates.Get(i);
            FloatingRequest."Proposed Start Time" := ProposedStarts.Get(i);
            FloatingRequest."Proposed End Time" := ProposedEnds.Get(i);
            if TargetSeqs.Get(i) >= 0 then
                FloatingRequest."Sequence No." := ResolveTargetSequence(FloatingRequest, TargetSeqs.Get(i), NewSeqs);
            FloatingRequest.Modify(true);
        end;
        exit(Ids.Count());
    end;

    /// <summary>
    /// Moves outstanding slots to another sequence of the SAME Job Task and Skill (the skill is never changed).
    /// Target 0 = a new sequence (next number free in both tables, shared by all moved slots).
    /// </summary>
    procedure MoveToSequence(EntryNos: List of [Integer]; TargetSequenceNo: Integer)
    var
        FloatingRequest: Record "Floating Request";
        First: Record "Floating Request";
        NewSeqs: Dictionary of [Text, Integer];
        EntryNo: Integer;
        NotOutstandingErr: Label 'Floating Request %1 is no longer outstanding.', Comment = '%1=Entry No.';
        IncompatibleErr: Label 'Floating Request %1 has a different Job Task or Skill and cannot move to this sequence.', Comment = '%1=Entry No.';
    begin
        FloatingRequest.LockTable();
        foreach EntryNo in EntryNos do begin
            FloatingRequest.Get(EntryNo);
            if FloatingRequest.Status <> FloatingRequest.Status::Outstanding then
                Error(NotOutstandingErr, EntryNo);
            if First."Entry No." = 0 then
                First := FloatingRequest
            else
                if (First."Job No." <> FloatingRequest."Job No.") or (First."Job Task No." <> FloatingRequest."Job Task No.") or (First.Skill <> FloatingRequest.Skill) then
                    Error(IncompatibleErr, EntryNo);
            CheckTargetSequence(FloatingRequest, TargetSequenceNo);
        end;
        foreach EntryNo in EntryNos do begin
            FloatingRequest.Get(EntryNo);
            FloatingRequest."Sequence No." := ResolveTargetSequence(FloatingRequest, TargetSequenceNo, NewSeqs);
            FloatingRequest.Modify(true);
        end;
    end;

    local procedure CheckTargetSequence(FloatingRequest: Record "Floating Request"; TargetSequenceNo: Integer)
    var
        NoSuchSequenceErr: Label 'Sequence %1 does not exist for skill %2 on this task. Use 0 to create a new sequence.', Comment = '%1=Sequence No., %2=Skill';
    begin
        if TargetSequenceNo = 0 then
            exit;
        if not SequenceExists(FloatingRequest."Job No.", FloatingRequest."Job Task No.", FloatingRequest.Skill, TargetSequenceNo) then
            Error(NoSuchSequenceErr, TargetSequenceNo, FloatingRequest.Skill);
    end;

    local procedure ResolveTargetSequence(FloatingRequest: Record "Floating Request"; TargetSequenceNo: Integer; var NewSeqs: Dictionary of [Text, Integer]): Integer
    var
        SeqKey: Text;
        NewNo: Integer;
    begin
        if TargetSequenceNo <> 0 then
            exit(TargetSequenceNo);
        SeqKey := FloatingRequest."Job No." + '|' + FloatingRequest."Job Task No." + '|' + FloatingRequest.Skill;
        if NewSeqs.Get(SeqKey, NewNo) then
            exit(NewNo);
        NewNo := GetNextFreeSequenceNo(FloatingRequest."Job No.", FloatingRequest."Job Task No.", FloatingRequest.Skill);
        // Remember the number for this batch: it only becomes "used" once the first moved row is written.
        NewSeqs.Add(SeqKey, NewNo);
        exit(NewNo);
    end;

    #endregion

    #region Queries and integrity

    procedure GetOutstanding(JobNo: Code[20]; JobTaskNo: Code[20]; var FloatingRequest: Record "Floating Request")
    begin
        FloatingRequest.Reset();
        FloatingRequest.SetCurrentKey(Status, "Job No.", "Job Task No.");
        FloatingRequest.SetRange(Status, FloatingRequest.Status::Outstanding);
        FloatingRequest.SetRange("Job No.", JobNo);
        FloatingRequest.SetRange("Job Task No.", JobTaskNo);
    end;

    /// <summary>
    /// Lists accepted sources whose Day Planning line no longer exists (or no longer points back to them).
    /// There is no automatic reversal; this only reports. Returns the number of problems.
    /// </summary>
    procedure CheckAcceptedIntegrity(var TempWarning: Record "Floating Request Warning" temporary): Integer
    var
        FloatingRequest: Record "Floating Request";
        DayPlanning: Record "Day Planning";
        Validation: Codeunit "Floating Request Validation";
        Problems: Integer;
        OrphanLbl: Label 'Accepted Floating Request %1 has no Day Planning line %2 any more.', Comment = '%1=Entry No., %2=Day Line No.';
    begin
        FloatingRequest.SetRange(Status, FloatingRequest.Status::Accepted);
        if FloatingRequest.FindSet() then
            repeat
                if not DayPlanning.Get(FloatingRequest."Job No.", FloatingRequest."Job Task No.", FloatingRequest."Accepted Day Line No.") or
                   (DayPlanning."Floating Request Entry No." <> FloatingRequest."Entry No.")
                then begin
                    Validation.AddWarning(TempWarning, FloatingRequest, TempWarning.Severity::Warning, 'ORPHAN',
                        StrSubstNo(OrphanLbl, FloatingRequest."Entry No.", FloatingRequest."Accepted Day Line No."));
                    Problems += 1;
                end;
            until FloatingRequest.Next() = 0;
        exit(Problems);
    end;

    #endregion

    #region Parsing helpers

    procedure ParseIsoDate(Value: Text): Date
    var
        Result: Date;
        DateErr: Label 'Invalid date "%1". Use yyyy-MM-dd.', Comment = '%1=Value';
    begin
        if Value = '' then
            exit(0D);
        if not Evaluate(Result, Value, 9) then
            Error(DateErr, Value);
        exit(Result);
    end;

    procedure ParseHhMm(Value: Text): Time
    var
        Result: Time;
        TimeErr: Label 'Invalid time "%1". Use HH:mm.', Comment = '%1=Value';
    begin
        if Value = '' then
            exit(0T);
        if StrLen(Value) = 5 then
            Value += ':00';
        if not Evaluate(Result, Value, 9) then
            Error(TimeErr, Value);
        exit(Result);
    end;

    local procedure GetText(Row: JsonObject; PropertyName: Text): Text
    var
        Token: JsonToken;
    begin
        if not Row.Get(PropertyName, Token) then
            exit('');
        if Token.AsValue().IsNull() then
            exit('');
        exit(Token.AsValue().AsText());
    end;

    local procedure GetInt(Row: JsonObject; PropertyName: Text; DefaultValue: Integer): Integer
    var
        Token: JsonToken;
    begin
        if not Row.Get(PropertyName, Token) then
            exit(DefaultValue);
        if Token.AsValue().IsNull() then
            exit(DefaultValue);
        exit(Token.AsValue().AsInteger());
    end;

    #endregion
}
