codeunit 60040 "Floating Request Tests"
{
    // Full-cycle tests of "Floating Requests & Partial Acceptance": data model (table 50623), generation and
    // workday mapping (codeunit 50618), validation warnings (codeunit 50619), acceptance into Day Planning
    // (codeunit 50620, via the new public InsertRequestedSlot of codeunit 50695) and the JSON contract for the CPO
    // (codeunit 50621). Scenario numbers refer to the test matrix of the implementation plan (section 8); rows
    // 11, 12 and 20 are JavaScript/Playwright-only and are not covered here.
    Subtype = Test;
    TestPermissions = Disabled;

    var
        IsInitialized: Boolean;
        TestJobNo: Code[20];
        TestTaskNo: Code[20];
        SkillA: Code[20];
        SkillB: Code[20];
        TemplateCode: Code[10];
        ResourceNo: Code[20];

    local procedure Initialize()
    var
        Job: Record Job;
        JobTask: Record "Job Task";
        SkillCode: Record "Skill Code";
        WorkHourTemplate: Record "Work-Hour Template";
        Resource: Record Resource;
    begin
        TestJobNo := 'FLT-JOB';
        TestTaskNo := '1000';
        SkillA := 'FLTSKL-A';
        SkillB := 'FLTSKL-B';
        TemplateCode := 'FLTWH';
        ResourceNo := 'FLTRES';

        if not IsInitialized then begin
            if not Job.Get(TestJobNo) then begin
                Job.Init();
                Job."No." := TestJobNo;
                Job.Description := 'Floating Request Test Job';
                Job.Insert();
            end;
            if not WorkHourTemplate.Get(TemplateCode) then begin
                WorkHourTemplate.Init();
                WorkHourTemplate.Code := TemplateCode;
                WorkHourTemplate.Monday := 8;
                WorkHourTemplate.Tuesday := 8;
                WorkHourTemplate.Wednesday := 8;
                WorkHourTemplate.Thursday := 8;
                WorkHourTemplate.Friday := 8;
                WorkHourTemplate."Default Start Time" := 070000T;
                WorkHourTemplate."Default End Time" := 160000T;
                WorkHourTemplate."Non Working Minutes" := 60;
                WorkHourTemplate.Insert();
            end;
            if not JobTask.Get(TestJobNo, TestTaskNo) then begin
                JobTask.Init();
                JobTask."Job No." := TestJobNo;
                JobTask."Job Task No." := TestTaskNo;
                JobTask.Description := 'Floating Request Test Task';
                JobTask."Job Task Type" := JobTask."Job Task Type"::Posting;
                JobTask."Work Hour Template" := TemplateCode;
                JobTask.Insert();
            end;
            if not SkillCode.Get(SkillA) then begin
                SkillCode.Init();
                SkillCode.Code := SkillA;
                SkillCode.Description := 'Floating test skill A';
                SkillCode.Insert();
            end;
            if not SkillCode.Get(SkillB) then begin
                SkillCode.Init();
                SkillCode.Code := SkillB;
                SkillCode.Description := 'Floating test skill B';
                SkillCode.Insert();
            end;
            if not Resource.Get(ResourceNo) then begin
                Resource.Init();
                Resource."No." := ResourceNo;
                Resource.Name := 'Floating test resource';
                Resource.Insert();
            end;
            IsInitialized := true;
            Commit();
        end;
        ClearData();
    end;

    local procedure ClearData()
    var
        FloatingRequest: Record "Floating Request";
        DayPlanning: Record "Day Planning";
        JobTask: Record "Job Task";
    begin
        // al_run_tests does not roll back between test methods: every test clears its own data (DeleteAll
        // without triggers, so accepted rows can be removed too).
        FloatingRequest.SetRange("Job No.", TestJobNo);
        FloatingRequest.DeleteAll();
        DayPlanning.SetRange("Job No.", TestJobNo);
        DayPlanning.DeleteAll();
        JobTask.Get(TestJobNo, TestTaskNo);
        JobTask."Work Hour Template" := TemplateCode;
        JobTask."Constraint Type" := JobTask."Constraint Type"::ASAP;
        JobTask."Constraint Date" := 0D;
        JobTask."Max Duration" := 0;
        JobTask."Earliest Start Date" := 0D;
        JobTask."Latest Finish Date" := 0D;
        JobTask.VisualBarStartDate := 0D;
        JobTask.VisualBarEndDate := 0D;
        JobTask.Modify();
    end;

    // ---------------------------------------------------------------------------------------------------
    // Helpers
    // ---------------------------------------------------------------------------------------------------

    local procedure D(Day: Integer; Month: Integer; Year: Integer): Date
    begin
        exit(DMY2Date(Day, Month, Year));
    end;

    local procedure InsertFR(SkillCode: Code[20]; SequenceNo: Integer; Hours: Decimal): Integer
    var
        FloatingRequest: Record "Floating Request";
    begin
        FloatingRequest.Init();
        FloatingRequest."Job No." := TestJobNo;
        FloatingRequest."Job Task No." := TestTaskNo;
        FloatingRequest.Skill := SkillCode;
        FloatingRequest."Sequence No." := SequenceNo;
        FloatingRequest."Relative Workday No." := 1;
        FloatingRequest."Required Hours" := Hours;
        FloatingRequest.Insert(true);
        exit(FloatingRequest."Entry No.");
    end;

    local procedure InsertPlacedFR(SkillCode: Code[20]; SequenceNo: Integer; Hours: Decimal; PlaceDate: Date; PlaceStart: Time; PlaceEnd: Time): Integer
    var
        FloatingRequest: Record "Floating Request";
        EntryNo: Integer;
    begin
        EntryNo := InsertFR(SkillCode, SequenceNo, Hours);
        FloatingRequest.Get(EntryNo);
        FloatingRequest."Proposed Date" := PlaceDate;
        FloatingRequest."Proposed Start Time" := PlaceStart;
        FloatingRequest."Proposed End Time" := PlaceEnd;
        FloatingRequest.Modify(true);
        exit(EntryNo);
    end;

    local procedure InsertDayPlanning(SkillCode: Code[20]; SequenceNo: Integer; PlanDate: Date): Integer
    var
        DayPlanning: Record "Day Planning";
    begin
        DayPlanning.Init();
        DayPlanning."Job No." := TestJobNo;
        DayPlanning."Job Task No." := TestTaskNo;
        DayPlanning."Day Line No." := DayPlanning.GetNextDayLineNo(PlanDate, TestJobNo, TestTaskNo);
        DayPlanning.Skill := SkillCode;
        DayPlanning."Sequence No." := SequenceNo;
        DayPlanning."Plan Date" := PlanDate;
        DayPlanning.Insert(true);
        exit(DayPlanning."Day Line No.");
    end;

    local procedure SingleId(EntryNo: Integer) Ids: List of [Integer]
    begin
        Ids.Add(EntryNo);
    end;

    local procedure HasCode(var TempWarning: Record "Floating Request Warning" temporary; WarningCode: Code[20]): Boolean
    begin
        TempWarning.Reset();
        TempWarning.SetRange(Code, WarningCode);
        exit(not TempWarning.IsEmpty());
    end;

    local procedure SlotWarnings(EntryNo: Integer; var TempWarning: Record "Floating Request Warning" temporary)
    var
        FloatingRequest: Record "Floating Request";
        Validation: Codeunit "Floating Request Validation";
    begin
        TempWarning.Reset();
        TempWarning.DeleteAll();
        FloatingRequest.Get(EntryNo);
        Validation.CheckSlot(FloatingRequest, TempWarning);
    end;

    local procedure NewBuffer(var Buf: Record "Pre DayPlanning Request Buf." temporary)
    begin
        Buf.Init();
        Buf."Entry No." := 1;
        Buf.Skill := SkillA;
        Buf."No. of Resources" := 1;
        Buf."Work-Hour Template" := TemplateCode;
        Buf."Skip Non-Working Days" := true;
        Buf.Monday := false;
        Buf.Tuesday := false;
        Buf.Wednesday := false;
        Buf.Thursday := false;
        Buf.Friday := false;
        Buf.Saturday := false;
        Buf.Sunday := false;
        Buf.Insert();
    end;

    local procedure AssertAreEqual(Expected: Variant; Actual: Variant; ErrMsg: Text)
    begin
        if Format(Expected) <> Format(Actual) then
            Error('%1 Expected: %2, Actual: %3', ErrMsg, Format(Expected), Format(Actual));
    end;

    local procedure AssertIsTrue(Condition: Boolean; ErrMsg: Text)
    begin
        if not Condition then
            Error(ErrMsg);
    end;

    local procedure AssertIsFalse(Condition: Boolean; ErrMsg: Text)
    begin
        if Condition then
            Error(ErrMsg);
    end;

    local procedure AssertErrorContains(Fragment: Text)
    begin
        if StrPos(GetLastErrorText(), Fragment) = 0 then
            Error('Expected an error containing "%1" but got "%2".', Fragment, GetLastErrorText());
    end;

    // ---------------------------------------------------------------------------------------------------
    // 1 Small two-hour request without date; quick entry
    // ---------------------------------------------------------------------------------------------------

    [Test]
    procedure QuickRequestTwoHoursHasNoDateAndNoResource()
    var
        FloatingRequest: Record "Floating Request";
        FloatingMgt: Codeunit "Floating Request Mgt.";
    begin
        // [GIVEN] a clean task
        Initialize();

        // [WHEN] a quick request for 2 hours, 1 person, is created
        FloatingMgt.QuickCreate(TestJobNo, TestTaskNo, SkillA, 1, 2, 0D, 0D, 0T, 0T);

        // [THEN] one outstanding slot with 2 hours, no date, no resource
        FloatingRequest.SetRange("Job No.", TestJobNo);
        AssertAreEqual(1, FloatingRequest.Count(), 'One slot expected.');
        FloatingRequest.FindFirst();
        AssertAreEqual(2, FloatingRequest."Required Hours", 'Required Hours.');
        AssertAreEqual(0D, FloatingRequest."Proposed Date", 'No fake proposed date.');
        AssertAreEqual(0D, FloatingRequest."Requested Date", 'No fake requested date.');
        AssertAreEqual('', FloatingRequest."Requested Resource No.", 'No resource.');
        AssertAreEqual(FloatingRequest.Status::Outstanding, FloatingRequest.Status, 'Status.');
        AssertAreEqual(1, FloatingRequest."Version No.", 'Initial version.');
    end;

    [Test]
    procedure QuickRequestSeveralPeopleGetOwnSequences()
    var
        FloatingRequest: Record "Floating Request";
        FloatingMgt: Codeunit "Floating Request Mgt.";
    begin
        // [GIVEN] an existing Day Planning line holding sequence 1 for the skill
        Initialize();
        InsertDayPlanning(SkillA, 1, D(4, 1, 2027));

        // [WHEN] a quick request for 3 people is created
        FloatingMgt.QuickCreate(TestJobNo, TestTaskNo, SkillA, 3, 4, 0D, 0D, 0T, 0T);

        // [THEN] three slots, one new sequence each, none colliding with the Day Planning sequence
        FloatingRequest.SetRange("Job No.", TestJobNo);
        FloatingRequest.SetCurrentKey("Job No.", "Job Task No.", Skill, "Sequence No.", "Relative Workday No.");
        AssertAreEqual(3, FloatingRequest.Count(), 'Three slots.');
        FloatingRequest.FindSet();
        AssertAreEqual(2, FloatingRequest."Sequence No.", 'First free number is 2 (1 used in Day Planning).');
        FloatingRequest.Next();
        AssertAreEqual(3, FloatingRequest."Sequence No.", 'Second sequence.');
        FloatingRequest.Next();
        AssertAreEqual(4, FloatingRequest."Sequence No.", 'Third sequence.');
    end;

    // ---------------------------------------------------------------------------------------------------
    // 2 Workday mapping across a weekend; non-working anchor (O4)
    // ---------------------------------------------------------------------------------------------------

    [Test]
    procedure ThreeConsecutiveWorkdaysFromFridaySkipTheWeekend()
    var
        FloatingMgt: Codeunit "Floating Request Mgt.";
    begin
        Initialize();
        AssertAreEqual(D(8, 1, 2027), FloatingMgt.MapRelativeWorkday(D(8, 1, 2027), 1, TemplateCode), 'Workday 1 = Fri 8 Jan.');
        AssertAreEqual(D(11, 1, 2027), FloatingMgt.MapRelativeWorkday(D(8, 1, 2027), 2, TemplateCode), 'Workday 2 = Mon 11 Jan.');
        AssertAreEqual(D(12, 1, 2027), FloatingMgt.MapRelativeWorkday(D(8, 1, 2027), 3, TemplateCode), 'Workday 3 = Tue 12 Jan.');
    end;

    [Test]
    procedure NonWorkingAnchorMapsWorkdayOneToNextWorkingDay()
    var
        FloatingMgt: Codeunit "Floating Request Mgt.";
    begin
        Initialize();
        // Saturday 9 Jan 2027
        AssertAreEqual(D(11, 1, 2027), FloatingMgt.MapRelativeWorkday(D(9, 1, 2027), 1, TemplateCode), 'Workday 1 = first working day on/after the anchor.');
    end;

    [Test]
    procedure MultiDayGenerationCreatesRelativeSlotsWithoutDates()
    var
        FloatingRequest: Record "Floating Request";
        Buf: Record "Pre DayPlanning Request Buf." temporary;
        FloatingMgt: Codeunit "Floating Request Mgt.";
    begin
        Initialize();
        NewBuffer(Buf);
        Buf."Number of Workdays" := 3;
        Buf."No. of Resources" := 2;
        Buf.Modify();

        AssertAreEqual(6, FloatingMgt.GenerateMultiDay(Buf, TestJobNo, TestTaskNo), '2 people x 3 workdays.');

        FloatingRequest.SetRange("Job No.", TestJobNo);
        AssertAreEqual(6, FloatingRequest.Count(), 'Six slots.');
        FloatingRequest.SetFilter("Proposed Date", '<>%1', 0D);
        AssertAreEqual(0, FloatingRequest.Count(), 'No dates until an anchor is applied.');
        FloatingRequest.SetRange("Proposed Date");
        FloatingRequest.SetRange("Sequence No.", 1);
        AssertAreEqual(3, FloatingRequest.Count(), 'First person has workdays 1..3 in sequence 1.');
        FloatingRequest.FindFirst();
        AssertAreEqual(8, FloatingRequest."Required Hours", 'Template day 07:00-16:00 minus 60 idle = 8 h.');
    end;

    // ---------------------------------------------------------------------------------------------------
    // 3 Change of candidate start: relative slots move, fixed appointment stays
    // ---------------------------------------------------------------------------------------------------

    [Test]
    procedure ChangingTheAnchorMovesRelativeSlotsButNotLockedDates()
    var
        FloatingRequest: Record "Floating Request";
        Buf: Record "Pre DayPlanning Request Buf." temporary;
        FloatingMgt: Codeunit "Floating Request Mgt.";
        LockedId: Integer;
    begin
        Initialize();
        NewBuffer(Buf);
        Buf."Number of Workdays" := 3;
        Buf.Modify();
        FloatingMgt.GenerateMultiDay(Buf, TestJobNo, TestTaskNo);
        LockedId := InsertFR(SkillB, 1, 2);
        FloatingRequest.Get(LockedId);
        FloatingRequest."Requested Date" := D(20, 1, 2027);
        FloatingRequest."Date Locked" := true;
        FloatingRequest.Modify(true);

        // [WHEN] anchor Fri 8 Jan, then Fri 15 Jan
        FloatingMgt.ApplyAnchor(TestJobNo, TestTaskNo, D(8, 1, 2027), '');
        FloatingRequest.SetRange(Skill, SkillA);
        FloatingRequest.SetRange("Relative Workday No.", 3);
        FloatingRequest.FindFirst();
        AssertAreEqual(D(12, 1, 2027), FloatingRequest."Proposed Date", 'Workday 3 for anchor 8 Jan.');
        FloatingMgt.ApplyAnchor(TestJobNo, TestTaskNo, D(15, 1, 2027), '');

        // [THEN] the pattern moved; the locked appointment did not
        FloatingRequest.Get(FloatingRequest."Entry No.");
        AssertAreEqual(D(19, 1, 2027), FloatingRequest."Proposed Date", 'Workday 3 for anchor 15 Jan is Tue 19 Jan.');
        FloatingRequest.Get(LockedId);
        AssertAreEqual(D(20, 1, 2027), FloatingRequest."Proposed Date", 'Locked slot keeps its date.');
        AssertAreEqual(D(20, 1, 2027), FloatingRequest."Requested Date", 'Requirement untouched.');
        AssertIsTrue(FloatingRequest."Date Locked", 'Lock untouched.');
    end;

    // ---------------------------------------------------------------------------------------------------
    // 4 Recurring Monday/Friday with end date / occurrences
    // ---------------------------------------------------------------------------------------------------

    [Test]
    procedure RecurringMondayFridayUntilEndDateCreatesExactlyTheWorkingSlots()
    var
        FloatingRequest: Record "Floating Request";
        Buf: Record "Pre DayPlanning Request Buf." temporary;
        FloatingMgt: Codeunit "Floating Request Mgt.";
    begin
        Initialize();
        NewBuffer(Buf);
        Buf.Monday := true;
        Buf.Friday := true;
        Buf."Start Date" := D(4, 1, 2027);
        Buf."End Date" := D(29, 1, 2027);
        Buf.Modify();

        AssertAreEqual(8, FloatingMgt.GenerateRecurring(Buf, TestJobNo, TestTaskNo), 'Mondays 4,11,18,25 + Fridays 8,15,22,29.');

        FloatingRequest.SetRange("Job No.", TestJobNo);
        FloatingRequest.SetCurrentKey("Proposed Date");
        FloatingRequest.FindLast();
        AssertAreEqual(D(29, 1, 2027), FloatingRequest."Proposed Date", 'Nothing beyond the end date.');
        FloatingRequest.SetFilter("Proposed Date", '>%1', D(29, 1, 2027));
        AssertIsTrue(FloatingRequest.IsEmpty(), 'No slot after the end date.');
        FloatingRequest.SetRange("Proposed Date", D(11, 1, 2027));
        FloatingRequest.FindFirst();
        AssertAreEqual(2, Date2DWY(FloatingRequest."Proposed Date", 2), 'ISO week of 11 Jan 2027 is 2.');
        AssertAreEqual(FloatingRequest."Proposed Date", FloatingRequest."Requested Date", 'Dated slot.');
    end;

    [Test]
    procedure RecurringByOccurrencesAndExactlyOneEndRule()
    var
        FloatingRequest: Record "Floating Request";
        Buf: Record "Pre DayPlanning Request Buf." temporary;
        FloatingMgt: Codeunit "Floating Request Mgt.";
    begin
        Initialize();
        NewBuffer(Buf);
        Buf.Monday := true;
        Buf.Friday := true;
        Buf."Start Date" := D(4, 1, 2027);
        Buf."Number of Occurrences" := 5;
        Buf.Modify();
        AssertAreEqual(5, FloatingMgt.GenerateRecurring(Buf, TestJobNo, TestTaskNo), 'Five occurrences.');
        FloatingRequest.SetRange("Job No.", TestJobNo);
        FloatingRequest.SetCurrentKey("Proposed Date");
        FloatingRequest.FindLast();
        AssertAreEqual(D(18, 1, 2027), FloatingRequest."Proposed Date", '5th occurrence: 4,8,11,15,18 Jan.');

        // both end rules -> error
        Buf."End Date" := D(29, 1, 2027);
        Buf.Modify();
        asserterror FloatingMgt.GenerateRecurring(Buf, TestJobNo, TestTaskNo);
        AssertErrorContains('either a To Date or a Number of Occurrences');

        // neither -> error
        Buf."End Date" := 0D;
        Buf."Number of Occurrences" := 0;
        Buf.Modify();
        asserterror FloatingMgt.GenerateRecurring(Buf, TestJobNo, TestTaskNo);
        AssertErrorContains('either a To Date or a Number of Occurrences');
    end;

    // ---------------------------------------------------------------------------------------------------
    // 5 Date window
    // ---------------------------------------------------------------------------------------------------

    [Test]
    procedure DateWindowBothBoundsWarnsOutsideAndKeepsRequirements()
    var
        FloatingRequest: Record "Floating Request";
        TempWarning: Record "Floating Request Warning" temporary;
        EntryNo: Integer;
    begin
        Initialize();
        EntryNo := InsertPlacedFR(SkillA, 1, 2, D(12, 1, 2027), 080000T, 100000T);
        FloatingRequest.Get(EntryNo);
        FloatingRequest."Earliest Date" := D(10, 1, 2027);
        FloatingRequest."Latest Date" := D(15, 1, 2027);
        FloatingRequest.Modify(true);

        SlotWarnings(EntryNo, TempWarning);
        AssertIsFalse(HasCode(TempWarning, 'DATE_WINDOW'), 'Inside the window: no warning.');

        FloatingRequest."Proposed Date" := D(9, 1, 2027);
        FloatingRequest.Modify(true);
        SlotWarnings(EntryNo, TempWarning);
        AssertIsTrue(HasCode(TempWarning, 'DATE_WINDOW'), 'Before the window.');

        FloatingRequest."Proposed Date" := D(16, 1, 2027);
        FloatingRequest.Modify(true);
        SlotWarnings(EntryNo, TempWarning);
        AssertIsTrue(HasCode(TempWarning, 'DATE_WINDOW'), 'After the window.');

        FloatingRequest."Proposed Date" := D(15, 1, 2027);
        FloatingRequest.Modify(true);
        SlotWarnings(EntryNo, TempWarning);
        AssertIsFalse(HasCode(TempWarning, 'DATE_WINDOW'), 'Both bounds inclusive.');

        FloatingRequest.Get(EntryNo);
        AssertAreEqual(D(10, 1, 2027), FloatingRequest."Earliest Date", 'Requirement preserved.');
        AssertAreEqual(D(15, 1, 2027), FloatingRequest."Latest Date", 'Requirement preserved.');
    end;

    [Test]
    procedure DateWindowEarliestOnlyAndLatestOnly()
    var
        FloatingRequest: Record "Floating Request";
        TempWarning: Record "Floating Request Warning" temporary;
        EntryNo: Integer;
    begin
        Initialize();
        EntryNo := InsertPlacedFR(SkillA, 1, 2, D(9, 1, 2027), 080000T, 100000T);
        FloatingRequest.Get(EntryNo);
        FloatingRequest."Earliest Date" := D(10, 1, 2027);
        FloatingRequest.Modify(true);
        SlotWarnings(EntryNo, TempWarning);
        AssertIsTrue(HasCode(TempWarning, 'DATE_WINDOW'), 'Earliest only: before warns.');
        FloatingRequest."Proposed Date" := D(30, 6, 2027);
        FloatingRequest.Modify(true);
        SlotWarnings(EntryNo, TempWarning);
        AssertIsFalse(HasCode(TempWarning, 'DATE_WINDOW'), 'Earliest only: any later date is fine.');

        FloatingRequest."Earliest Date" := 0D;
        FloatingRequest."Latest Date" := D(15, 1, 2027);
        FloatingRequest.Modify(true);
        SlotWarnings(EntryNo, TempWarning);
        AssertIsTrue(HasCode(TempWarning, 'DATE_WINDOW'), 'Latest only: after warns.');
        FloatingRequest."Proposed Date" := D(2, 1, 2020);
        FloatingRequest.Modify(true);
        SlotWarnings(EntryNo, TempWarning);
        AssertIsFalse(HasCode(TempWarning, 'DATE_WINDOW'), 'Latest only: any earlier date is fine.');
    end;

    [Test]
    procedure LockedDateProducesLockWarningWithoutChangingTheLock()
    var
        FloatingRequest: Record "Floating Request";
        TempWarning: Record "Floating Request Warning" temporary;
        EntryNo: Integer;
    begin
        Initialize();
        EntryNo := InsertPlacedFR(SkillA, 1, 2, D(14, 1, 2027), 080000T, 100000T);
        FloatingRequest.Get(EntryNo);
        FloatingRequest."Requested Date" := D(15, 1, 2027);
        FloatingRequest."Date Locked" := true;
        FloatingRequest.Modify(true);
        SlotWarnings(EntryNo, TempWarning);
        AssertIsTrue(HasCode(TempWarning, 'LOCK_DATE'), 'Moved away from the locked date.');
        FloatingRequest.Get(EntryNo);
        AssertIsTrue(FloatingRequest."Date Locked", 'Lock kept.');
        AssertAreEqual(D(15, 1, 2027), FloatingRequest."Requested Date", 'Locked date kept.');
    end;

    // ---------------------------------------------------------------------------------------------------
    // 6 Two hours within 08:00-12:00 / 7 mandatory presence
    // ---------------------------------------------------------------------------------------------------

    [Test]
    procedure TwoHoursInsideTimeWindowFitsAtTenToTwelveAndWarnsAtElevenToThirteen()
    var
        FloatingRequest: Record "Floating Request";
        TempWarning: Record "Floating Request Warning" temporary;
        EntryNo: Integer;
    begin
        Initialize();
        EntryNo := InsertPlacedFR(SkillA, 1, 2, D(12, 1, 2027), 100000T, 120000T);
        FloatingRequest.Get(EntryNo);
        FloatingRequest."Window Start Time" := 080000T;
        FloatingRequest."Window End Time" := 120000T;
        FloatingRequest.Modify(true);

        SlotWarnings(EntryNo, TempWarning);
        AssertIsFalse(HasCode(TempWarning, 'TIME_WINDOW'), '10:00-12:00 fits.');
        AssertIsFalse(HasCode(TempWarning, 'DURATION'), 'Proposed 2 h = required 2 h.');

        FloatingRequest."Proposed Start Time" := 110000T;
        FloatingRequest."Proposed End Time" := 130000T;
        FloatingRequest.Modify(true);
        SlotWarnings(EntryNo, TempWarning);
        AssertIsTrue(HasCode(TempWarning, 'TIME_WINDOW'), '11:00-13:00 leaves the window.');

        FloatingRequest.Get(EntryNo);
        AssertAreEqual(2, FloatingRequest."Required Hours", 'Demand stays 2 h, not the 4 h window.');
        AssertAreEqual(080000T, FloatingRequest."Window Start Time", 'Window start fixed.');
        AssertAreEqual(120000T, FloatingRequest."Window End Time", 'Window end fixed.');
    end;

    [Test]
    procedure MandatoryPresenceKeepsLocksAndWarnsOnAnotherTime()
    var
        FloatingRequest: Record "Floating Request";
        TempWarning: Record "Floating Request Warning" temporary;
        EntryNo: Integer;
    begin
        Initialize();
        EntryNo := InsertPlacedFR(SkillA, 1, 4, D(12, 1, 2027), 080000T, 120000T);
        FloatingRequest.Get(EntryNo);
        FloatingRequest."Requested Start Time" := 080000T;
        FloatingRequest."Requested End Time" := 120000T;
        FloatingRequest."Start Time Locked" := true;
        FloatingRequest."End Time Locked" := true;
        FloatingRequest.Modify(true);
        SlotWarnings(EntryNo, TempWarning);
        AssertIsFalse(HasCode(TempWarning, 'LOCK_TIME'), 'As requested: no warning.');

        FloatingRequest."Proposed Start Time" := 090000T;
        FloatingRequest."Proposed End Time" := 130000T;
        FloatingRequest.Modify(true);
        SlotWarnings(EntryNo, TempWarning);
        AssertIsTrue(HasCode(TempWarning, 'LOCK_TIME'), 'Another time warns.');

        FloatingRequest.Get(EntryNo);
        AssertIsTrue(FloatingRequest."Start Time Locked" and FloatingRequest."End Time Locked", 'Locks preserved.');
        AssertAreEqual(4, FloatingRequest."Required Hours", 'Four hours requested.');
        AssertAreEqual(080000T, FloatingRequest."Requested Start Time", 'Requirement preserved.');
    end;

    // ---------------------------------------------------------------------------------------------------
    // 8 Task and slot windows
    // ---------------------------------------------------------------------------------------------------

    [Test]
    procedure TaskAndSlotWindowsIntersectAndImpossibleOverlapIsReported()
    var
        FloatingRequest: Record "Floating Request";
        JobTask: Record "Job Task";
        TempWarning: Record "Floating Request Warning" temporary;
        Validation: Codeunit "Floating Request Validation";
        EntryNo: Integer;
        EffEarliest: Date;
        EffLatest: Date;
    begin
        Initialize();
        JobTask.Get(TestJobNo, TestTaskNo);
        JobTask."Earliest Start Date" := D(11, 1, 2027);
        JobTask."Latest Finish Date" := D(20, 1, 2027);
        JobTask.Modify();
        EntryNo := InsertPlacedFR(SkillA, 1, 2, D(12, 1, 2027), 080000T, 100000T);
        FloatingRequest.Get(EntryNo);
        FloatingRequest."Earliest Date" := D(8, 1, 2027);
        FloatingRequest."Latest Date" := D(25, 1, 2027);
        FloatingRequest.Modify(true);

        Validation.GetEffectiveDateWindow(FloatingRequest, false, EffEarliest, EffLatest);
        AssertAreEqual(D(11, 1, 2027), EffEarliest, 'Latest of the lower bounds.');
        AssertAreEqual(D(20, 1, 2027), EffLatest, 'Earliest of the upper bounds.');

        // a slot window that does not overlap the task window
        FloatingRequest."Earliest Date" := D(22, 1, 2027);
        FloatingRequest."Latest Date" := D(30, 1, 2027);
        FloatingRequest."Proposed Date" := D(25, 1, 2027);
        FloatingRequest.Modify(true);
        SlotWarnings(EntryNo, TempWarning);
        AssertIsTrue(HasCode(TempWarning, 'IMPOSSIBLE'), 'Impossible overlap reported.');
        AssertAreEqual(D(22, 1, 2027), FloatingRequest."Earliest Date", 'Requirement kept as entered.');
    end;

    // ---------------------------------------------------------------------------------------------------
    // 9 Max duration, fixed inspection, undated work
    // ---------------------------------------------------------------------------------------------------

    [Test]
    procedure TaskSpanChecksMaxDurationConstraintAndUnresolvedAndIgnoresAcceptedProposal()
    var
        FloatingRequest: Record "Floating Request";
        JobTask: Record "Job Task";
        TempWarning: Record "Floating Request Warning" temporary;
        Validation: Codeunit "Floating Request Validation";
        AcceptedId: Integer;
        DayLineNo: Integer;
    begin
        Initialize();
        // accepted work: Day Planning on 11 Jan; its source row carries an obsolete proposal on 30 Jan
        DayLineNo := InsertDayPlanning(SkillA, 1, D(11, 1, 2027));
        AcceptedId := InsertPlacedFR(SkillA, 1, 2, D(30, 1, 2027), 080000T, 100000T);
        FloatingRequest.Get(AcceptedId);
        FloatingRequest.MarkAccepted(DayLineNo);
        // outstanding proposal on 15 Jan + one undated slot
        InsertPlacedFR(SkillB, 1, 2, D(15, 1, 2027), 080000T, 100000T);
        InsertFR(SkillB, 2, 2);

        JobTask.Get(TestJobNo, TestTaskNo);
        JobTask."Max Duration" := 3;
        JobTask."Constraint Type" := JobTask."Constraint Type"::MFO;
        JobTask."Constraint Date" := D(14, 1, 2027);
        JobTask.Modify();

        Validation.CheckTask(TestJobNo, TestTaskNo, TempWarning);

        AssertIsTrue(HasCode(TempWarning, 'MAX_DURATION'), 'Span 11-15 Jan = 5 days > 3 (inclusive).');
        AssertIsTrue(HasCode(TempWarning, 'TASK_CONSTRAINT'), 'Must finish on 14 Jan but the last work is 15 Jan.');
        AssertIsTrue(HasCode(TempWarning, 'UNRESOLVED'), 'Undated outstanding slot is unresolved.');
        // 30 Jan (accepted source's proposal) would give 20 days; it must not be part of the span
        TempWarning.SetRange(Code, 'MAX_DURATION');
        TempWarning.FindFirst();
        AssertIsTrue(StrPos(TempWarning.Message, '5 day') > 0, 'Span is 5 days: ' + TempWarning.Message);
    end;

    [Test]
    procedure AscAndAlapConstraintsAreOnlyPreferencesAndEarliestStartIsChecked()
    var
        JobTask: Record "Job Task";
        TempWarning: Record "Floating Request Warning" temporary;
        Validation: Codeunit "Floating Request Validation";
    begin
        Initialize();
        InsertPlacedFR(SkillA, 1, 2, D(15, 1, 2027), 080000T, 100000T);
        JobTask.Get(TestJobNo, TestTaskNo);
        JobTask."Constraint Type" := JobTask."Constraint Type"::ALAP;
        JobTask."Constraint Date" := D(1, 1, 2027);
        JobTask."Earliest Start Date" := D(18, 1, 2027);
        JobTask.Modify();
        Validation.CheckTask(TestJobNo, TestTaskNo, TempWarning);
        TempWarning.SetRange(Code, 'TASK_CONSTRAINT');
        AssertAreEqual(1, TempWarning.Count(), 'Only the Earliest Start Date is violated; ALAP gives no bound warning.');
    end;

    // ---------------------------------------------------------------------------------------------------
    // 10 Per-skill demand overlay (capacity engine itself is covered by the existing SkillCapacityChart tests)
    // ---------------------------------------------------------------------------------------------------

    [Test]
    procedure DailyOverlayJsonSeparatesSkillsAndExcludesAcceptedAndUndated()
    var
        FloatingRequest: Record "Floating Request";
        FloatingJson: Codeunit "Floating Request CPO Json";
        Rows: JsonArray;
        Token: JsonToken;
        Row: JsonObject;
        i: Integer;
        HoursA: Decimal;
        HoursB: Decimal;
        Json: Text;
    begin
        Initialize();
        InsertPlacedFR(SkillA, 1, 2, D(12, 1, 2027), 080000T, 100000T);
        InsertPlacedFR(SkillA, 2, 3, D(12, 1, 2027), 080000T, 110000T);
        InsertPlacedFR(SkillB, 1, 4, D(12, 1, 2027), 080000T, 120000T);
        InsertPlacedFR(SkillB, 2, 5, D(13, 1, 2027), 080000T, 130000T);
        InsertFR(SkillA, 3, 9);
        FloatingRequest.SetRange("Job No.", TestJobNo);
        FloatingRequest.SetRange(Skill, SkillB);
        FloatingRequest.SetRange("Sequence No.", 2);
        FloatingRequest.FindFirst();
        FloatingRequest.MarkAccepted(10000);

        Json := FloatingJson.BuildFloatingDailyJson(D(12, 1, 2027), D(12, 1, 2027));
        Rows.ReadFrom(Json);
        for i := 0 to Rows.Count() - 1 do begin
            Rows.Get(i, Token);
            Row := Token.AsObject();
            Row.Get('skill', Token);
            if Token.AsValue().AsText() = SkillA then begin
                Row.Get('hours', Token);
                HoursA += Token.AsValue().AsDecimal();
            end;
            if Token.AsValue().AsText() = SkillB then begin
                Row.Get('hours', Token);
                HoursB += Token.AsValue().AsDecimal();
            end;
        end;
        AssertAreEqual(5, HoursA, 'Skill A 2+3 on the day; undated 9 h excluded.');
        AssertAreEqual(4, HoursB, 'Skill B 4; accepted 5 h on another day excluded.');
    end;

    // ---------------------------------------------------------------------------------------------------
    // 13 Move to another sequence
    // ---------------------------------------------------------------------------------------------------

    [Test]
    procedure MoveSlotToExistingAndToNewSequenceKeepsSkillAndDemand()
    var
        FloatingRequest: Record "Floating Request";
        FloatingMgt: Codeunit "Floating Request Mgt.";
        IdA1: Integer;
        IdA2: Integer;
        IdB1: Integer;
        IdA3: Integer;
        Ids: List of [Integer];
    begin
        Initialize();
        IdA1 := InsertFR(SkillA, 1, 2);
        IdA2 := InsertFR(SkillA, 4, 2);
        IdB1 := InsertFR(SkillB, 1, 2);
        InsertDayPlanning(SkillA, 2, D(4, 1, 2027));
        IdA3 := InsertFR(SkillA, 3, 2);

        // existing sequence of the same skill
        FloatingMgt.MoveToSequence(SingleId(IdA2), 1);
        FloatingRequest.Get(IdA2);
        AssertAreEqual(1, FloatingRequest."Sequence No.", 'Moved to sequence 1.');
        AssertAreEqual(SkillA, FloatingRequest.Skill, 'Skill preserved.');

        // new sequence: free in both tables (1 and 3 used by slots, 2 by Day Planning, 4 was just vacated)
        FloatingMgt.MoveToSequence(SingleId(IdA2), 0);
        FloatingRequest.Get(IdA2);
        AssertAreEqual(4, FloatingRequest."Sequence No.", 'New number is free in Floating Request and Day Planning.');

        // incompatible skill in the same move, and a sequence that does not exist
        Ids.Add(IdA1);
        Ids.Add(IdB1);
        Commit();
        asserterror FloatingMgt.MoveToSequence(Ids, 0);
        AssertErrorContains('different Job Task or Skill');
        asserterror FloatingMgt.MoveToSequence(SingleId(IdA1), 77);
        AssertErrorContains('does not exist');

        FloatingRequest.SetRange("Job No.", TestJobNo);
        AssertAreEqual(4, FloatingRequest.Count(), 'No demand created or lost.');
    end;

    // ---------------------------------------------------------------------------------------------------
    // Proposed placement persistence (JSON batch, versions)
    // ---------------------------------------------------------------------------------------------------

    [Test]
    procedure SavePlacementsBatchWritesAllRowsAndStaleVersionWritesNone()
    var
        FloatingRequest: Record "Floating Request";
        FloatingMgt: Codeunit "Floating Request Mgt.";
        Id1: Integer;
        Id2: Integer;
        Payload: Text;
        OldVersion: Integer;
    begin
        Initialize();
        Id1 := InsertFR(SkillA, 1, 2);
        Id2 := InsertFR(SkillA, 2, 2);
        FloatingRequest.Get(Id1);
        AssertAreEqual(1, FloatingRequest."Version No.", 'Version 1.');

        Payload := StrSubstNo('[{"id":%1,"version":1,"proposedDate":"2027-01-12","proposedStart":"10:00","proposedEnd":"12:00"},' +
                              '{"id":%2,"version":1,"proposedDate":"2027-01-13","proposedStart":"08:00","proposedEnd":"10:00","toSequenceNo":1}]', Id1, Id2);
        AssertAreEqual(2, FloatingMgt.SaveProposedPlacements(Payload), 'Two rows saved.');
        FloatingRequest.Get(Id1);
        AssertAreEqual(D(12, 1, 2027), FloatingRequest."Proposed Date", 'Proposed date.');
        AssertAreEqual(100000T, FloatingRequest."Proposed Start Time", 'Proposed start.');
        AssertAreEqual(2, FloatingRequest."Proposed Hours", 'Derived proposed hours.');
        AssertAreEqual(2, FloatingRequest."Version No.", 'Version incremented by the modify.');
        AssertAreEqual(2, FloatingRequest."Required Hours", 'Requirement untouched.');
        FloatingRequest.Get(Id2);
        AssertAreEqual(1, FloatingRequest."Sequence No.", 'Moved into sequence 1.');

        // stale version on the second row: nothing may be written for the first
        OldVersion := 1;
        Commit();
        Payload := StrSubstNo('[{"id":%1,"version":2,"proposedDate":"2027-02-01","proposedStart":"08:00","proposedEnd":"10:00"},' +
                              '{"id":%2,"version":%3,"proposedDate":"2027-02-02","proposedStart":"08:00","proposedEnd":"10:00"}]', Id1, Id2, OldVersion);
        asserterror FloatingMgt.SaveProposedPlacements(Payload);
        AssertErrorContains('was changed by someone else');
        FloatingRequest.Get(Id1);
        AssertAreEqual(D(12, 1, 2027), FloatingRequest."Proposed Date", 'All-or-nothing: first row unchanged.');
    end;

    // ---------------------------------------------------------------------------------------------------
    // 14-16 Acceptance
    // ---------------------------------------------------------------------------------------------------

    [Test]
    procedure AcceptSubsetOfASequenceCreatesOnlySelectedRequestedLines()
    var
        FloatingRequest: Record "Floating Request";
        DayPlanning: Record "Day Planning";
        JobTask: Record "Job Task";
        Acceptance: Codeunit "Floating Request Acceptance";
        TempWarning: Record "Floating Request Warning" temporary;
        Id1: Integer;
        Id2: Integer;
        Id3: Integer;
        Ids: List of [Integer];
        NoVersions: List of [Integer];
    begin
        // [GIVEN] one sequence with three dated slots, one carrying an order intake no. and a resource restriction
        Initialize();
        Id1 := InsertPlacedFR(SkillA, 1, 8, D(11, 1, 2027), 070000T, 160000T);
        Id2 := InsertPlacedFR(SkillA, 1, 8, D(12, 1, 2027), 070000T, 160000T);
        Id3 := InsertPlacedFR(SkillA, 1, 8, D(13, 1, 2027), 070000T, 160000T);
        FloatingRequest.Get(Id1);
        FloatingRequest."Idle Minutes" := 60;
        FloatingRequest."Requested Resource No." := ResourceNo;
        FloatingRequest.Modify(true);
        FloatingRequest.Get(Id2);
        FloatingRequest."Idle Minutes" := 60;
        FloatingRequest.Modify(true);

        // [WHEN] two slots are accepted
        Ids.Add(Id1);
        Ids.Add(Id2);
        AssertAreEqual(2, Acceptance.Accept(TestJobNo, TestTaskNo, Ids, NoVersions, TempWarning), 'Two accepted.');

        // [THEN] two Requested lines with source link, same sequence, no assignment
        DayPlanning.SetRange("Job No.", TestJobNo);
        AssertAreEqual(2, DayPlanning.Count(), 'Only the selected slots became Day Planning.');
        DayPlanning.SetRange("Floating Request Entry No.", Id1);
        DayPlanning.FindFirst();
        AssertAreEqual(SkillA, DayPlanning.Skill, 'Skill preserved.');
        AssertAreEqual(1, DayPlanning."Sequence No.", 'Sequence identity preserved.');
        AssertAreEqual(D(11, 1, 2027), DayPlanning."Plan Date", 'Date.');
        AssertAreEqual(070000T, DayPlanning."Start Time Requested", 'Start.');
        AssertAreEqual(160000T, DayPlanning."End Time Requested", 'End.');
        AssertAreEqual(8, DayPlanning."Requested Hours", 'Requested hours = floating hours.');
        AssertAreEqual(60, DayPlanning."Idle Minutes Requested", 'Idle minutes.');
        AssertAreEqual('', DayPlanning."Assigned Resource No.", 'No resource assignment.');
        AssertAreEqual(0, DayPlanning."Assigned Hours", 'No assigned hours.');
        AssertIsFalse(DayPlanning.Assigned, 'Not assigned.');
        AssertAreEqual(ResourceNo, DayPlanning."Requested Resource No.", 'Requested resource restriction copied.');
        AssertAreEqual(DayPlanning."Data Owner"::Planner, DayPlanning."Data Owner", 'Data owner Planner.');
        FloatingRequest.Get(Id1);
        AssertAreEqual(FloatingRequest.Status::Accepted, FloatingRequest.Status, 'Source accepted.');
        AssertAreEqual(DayPlanning."Day Line No.", FloatingRequest."Accepted Day Line No.", 'Source points at the line.');
        AssertIsTrue(FloatingRequest."Accepted At" <> 0DT, 'Accepted at.');
        FloatingRequest.Get(Id3);
        AssertAreEqual(FloatingRequest.Status::Outstanding, FloatingRequest.Status, 'Remaining slot still floats.');

        // [THEN] Visual Bar extended, planning status partially accepted
        JobTask.Get(TestJobNo, TestTaskNo);
        AssertAreEqual(D(11, 1, 2027), JobTask.VisualBarStartDate, 'Visual bar start.');
        AssertAreEqual(D(12, 1, 2027), JobTask.VisualBarEndDate, 'Visual bar end.');
        AssertAreEqual(JobTask.GetFloatingPlanningStatus()::"Partially Accepted", JobTask.GetFloatingPlanningStatus(), 'Partially accepted.');
    end;

    [Test]
    procedure AcceptAllOutstandingMakesTaskAcceptedAndRemovesOverlay()
    var
        JobTask: Record "Job Task";
        DayPlanning: Record "Day Planning";
        Acceptance: Codeunit "Floating Request Acceptance";
        FloatingJson: Codeunit "Floating Request CPO Json";
        TempWarning: Record "Floating Request Warning" temporary;
        Ids: List of [Integer];
        NoVersions: List of [Integer];
        PlanStatusBefore: Enum "Plan Status";
    begin
        Initialize();
        InsertPlacedFR(SkillA, 1, 2, D(11, 1, 2027), 080000T, 100000T);
        InsertPlacedFR(SkillB, 1, 3, D(12, 1, 2027), 080000T, 110000T);

        Acceptance.ExpandScope(TestJobNo, TestTaskNo, '', 0, Ids);
        AssertAreEqual(2, Ids.Count(), 'Scope task expands to both outstanding slots.');
        Acceptance.Accept(TestJobNo, TestTaskNo, Ids, NoVersions, TempWarning);

        JobTask.Get(TestJobNo, TestTaskNo);
        JobTask.CalcFields("Floating Outstanding Count", "Floating Accepted Count");
        AssertAreEqual(0, JobTask."Floating Outstanding Count", 'No outstanding.');
        AssertAreEqual(2, JobTask."Floating Accepted Count", 'Two accepted.');
        AssertAreEqual(JobTask.GetFloatingPlanningStatus()::Accepted, JobTask.GetFloatingPlanningStatus(), 'Accepted.');
        DayPlanning.SetRange("Job No.", TestJobNo);
        DayPlanning.SetRange("Assigned Resource No.", '');
        AssertAreEqual(2, DayPlanning.Count(), 'No resource assigned on any line.');
        DayPlanning.FindFirst();
        AssertAreEqual(PlanStatusBefore, DayPlanning."Plan Status", 'Plan status untouched.');
        AssertAreEqual('[]', FloatingJson.BuildFloatingDailyJson(D(1, 1, 2027), D(31, 1, 2027)), 'No overlay for accepted sources.');
    end;

    [Test]
    procedure ExistingActualWorkDoesNotMakeNewIntakePartiallyAccepted()
    var
        JobTask: Record "Job Task";
        FloatingMgt: Codeunit "Floating Request Mgt.";
    begin
        Initialize();
        InsertDayPlanning(SkillA, 1, D(4, 1, 2027));
        JobTask.Get(TestJobNo, TestTaskNo);
        AssertAreEqual(JobTask.GetFloatingPlanningStatus()::" ", JobTask.GetFloatingPlanningStatus(), 'No floating history: blank.');

        FloatingMgt.QuickCreate(TestJobNo, TestTaskNo, SkillA, 1, 2, 0D, 0D, 0T, 0T);
        JobTask.Get(TestJobNo, TestTaskNo);
        AssertAreEqual(JobTask.GetFloatingPlanningStatus()::Floating, JobTask.GetFloatingPlanningStatus(), 'New intake is Floating, not Partially Accepted.');
    end;

    // ---------------------------------------------------------------------------------------------------
    // Acceptance validation: errors block, SEQ_CONFLICT (O2), no-date
    // ---------------------------------------------------------------------------------------------------

    [Test]
    procedure PreviewBlocksSequenceConflictMissingDateAndStaleVersion()
    var
        FloatingRequest: Record "Floating Request";
        Acceptance: Codeunit "Floating Request Acceptance";
        TempWarning: Record "Floating Request Warning" temporary;
        IdConflict: Integer;
        IdNoDate: Integer;
        IdSame1: Integer;
        IdSame2: Integer;
        Ids: List of [Integer];
        Versions: List of [Integer];
        NoVersions: List of [Integer];
    begin
        Initialize();
        // Day Planning already holds (skill A, sequence 1, 11 Jan)
        InsertDayPlanning(SkillA, 1, D(11, 1, 2027));
        IdConflict := InsertPlacedFR(SkillA, 1, 2, D(11, 1, 2027), 080000T, 100000T);
        Ids.Add(IdConflict);
        AssertIsFalse(Acceptance.Preview(TestJobNo, TestTaskNo, Ids, NoVersions, TempWarning), 'Sequence conflict is an error.');
        AssertIsTrue(HasCode(TempWarning, 'SEQ_CONFLICT'), 'SEQ_CONFLICT reported.');

        // missing proposed date
        Clear(Ids);
        TempWarning.Reset();
        TempWarning.DeleteAll();
        IdNoDate := InsertFR(SkillB, 1, 2);
        Ids.Add(IdNoDate);
        AssertIsFalse(Acceptance.Preview(TestJobNo, TestTaskNo, Ids, NoVersions, TempWarning), 'No date is an error.');
        AssertIsTrue(HasCode(TempWarning, 'NO_DATE'), 'NO_DATE reported.');

        // two selected slots on the same (sequence, date)
        Clear(Ids);
        TempWarning.Reset();
        TempWarning.DeleteAll();
        IdSame1 := InsertPlacedFR(SkillB, 5, 2, D(14, 1, 2027), 080000T, 100000T);
        IdSame2 := InsertPlacedFR(SkillB, 5, 2, D(14, 1, 2027), 100000T, 120000T);
        Ids.Add(IdSame1);
        Ids.Add(IdSame2);
        AssertIsFalse(Acceptance.Preview(TestJobNo, TestTaskNo, Ids, NoVersions, TempWarning), 'Same sequence+date twice is an error.');
        AssertIsTrue(HasCode(TempWarning, 'SEQ_CONFLICT'), 'SEQ_CONFLICT among the selection.');

        // stale version
        Clear(Ids);
        TempWarning.Reset();
        TempWarning.DeleteAll();
        Ids.Add(IdSame1);
        Versions.Add(99);
        AssertIsFalse(Acceptance.Preview(TestJobNo, TestTaskNo, Ids, Versions, TempWarning), 'Stale version is an error.');
        AssertIsTrue(HasCode(TempWarning, 'STALE'), 'STALE reported.');

        FloatingRequest.SetRange("Job No.", TestJobNo);
        FloatingRequest.SetRange(Status, FloatingRequest.Status::Accepted);
        AssertIsTrue(FloatingRequest.IsEmpty(), 'Preview never writes.');
    end;

    // ---------------------------------------------------------------------------------------------------
    // 17 Repeated acceptance / 18 Failure rolls everything back
    // ---------------------------------------------------------------------------------------------------

    [Test]
    procedure RepeatedAcceptanceIsRejectedAndCreatesNoDuplicateLine()
    var
        DayPlanning: Record "Day Planning";
        Acceptance: Codeunit "Floating Request Acceptance";
        TempWarning: Record "Floating Request Warning" temporary;
        Id: Integer;
        Ids: List of [Integer];
        NoVersions: List of [Integer];
    begin
        Initialize();
        Id := InsertPlacedFR(SkillA, 1, 2, D(11, 1, 2027), 080000T, 100000T);
        Ids.Add(Id);
        Acceptance.Accept(TestJobNo, TestTaskNo, Ids, NoVersions, TempWarning);

        TempWarning.Reset();
        TempWarning.DeleteAll();
        Commit();
        asserterror Acceptance.Accept(TestJobNo, TestTaskNo, Ids, NoVersions, TempWarning);
        AssertErrorContains('already accepted');

        DayPlanning.SetRange("Job No.", TestJobNo);
        AssertAreEqual(1, DayPlanning.Count(), 'Exactly one Day Planning line.');
    end;

    [Test]
    procedure FailureWhileAcceptingRollsBackEveryLineAndStamp()
    var
        FloatingRequest: Record "Floating Request";
        DayPlanning: Record "Day Planning";
        Acceptance: Codeunit "Floating Request Acceptance";
        FailHelper: Codeunit "Floating Accept Fail Helper";
        TempWarning: Record "Floating Request Warning" temporary;
        Ids: List of [Integer];
        NoVersions: List of [Integer];
    begin
        Initialize();
        Ids.Add(InsertPlacedFR(SkillA, 1, 2, D(11, 1, 2027), 080000T, 100000T));
        Ids.Add(InsertPlacedFR(SkillA, 1, 2, D(12, 1, 2027), 080000T, 100000T));
        Ids.Add(InsertPlacedFR(SkillA, 1, 2, D(13, 1, 2027), 080000T, 100000T));
        Commit();

        BindSubscription(FailHelper);
        FailHelper.FailOnCall(2);
        asserterror Acceptance.Accept(TestJobNo, TestTaskNo, Ids, NoVersions, TempWarning);
        AssertErrorContains('Simulated failure');
        UnbindSubscription(FailHelper);

        DayPlanning.SetRange("Job No.", TestJobNo);
        AssertAreEqual(0, DayPlanning.Count(), 'No Day Planning line survived the failure.');
        FloatingRequest.SetRange("Job No.", TestJobNo);
        FloatingRequest.SetRange(Status, FloatingRequest.Status::Accepted);
        AssertAreEqual(0, FloatingRequest.Count(), 'No source was stamped accepted.');
    end;

    // ---------------------------------------------------------------------------------------------------
    // 19 Accepted rows are fixed; rescheduling keeps the link; integrity check
    // ---------------------------------------------------------------------------------------------------

    [Test]
    procedure AcceptedRowsAreLockedAndRescheduledDayPlanningKeepsItsLink()
    var
        FloatingRequest: Record "Floating Request";
        DayPlanning: Record "Day Planning";
        Acceptance: Codeunit "Floating Request Acceptance";
        FloatingMgt: Codeunit "Floating Request Mgt.";
        TempWarning: Record "Floating Request Warning" temporary;
        Id: Integer;
        Ids: List of [Integer];
        NoVersions: List of [Integer];
        Problems: Integer;
    begin
        Initialize();
        Id := InsertPlacedFR(SkillA, 1, 2, D(11, 1, 2027), 080000T, 100000T);
        Ids.Add(Id);
        Acceptance.Accept(TestJobNo, TestTaskNo, Ids, NoVersions, TempWarning);

        // accepted source cannot be modified or deleted
        Commit();
        FloatingRequest.Get(Id);
        FloatingRequest."Required Hours" := 5;
        asserterror FloatingRequest.Modify(true);
        AssertErrorContains('accepted and can no longer be changed');
        FloatingRequest.Get(Id);
        asserterror FloatingRequest.Delete(true);
        AssertErrorContains('accepted and cannot be deleted');

        // rescheduling the actual line with the existing rules keeps the link
        DayPlanning.SetRange("Floating Request Entry No.", Id);
        DayPlanning.FindFirst();
        DayPlanning."Plan Date" := D(18, 1, 2027);
        DayPlanning.Modify(true);
        DayPlanning.Get(DayPlanning."Job No.", DayPlanning."Job Task No.", DayPlanning."Day Line No.");
        AssertAreEqual(Id, DayPlanning."Floating Request Entry No.", 'Link kept after reschedule.');
        TempWarning.Reset();
        TempWarning.DeleteAll();
        AssertAreEqual(0, FloatingMgt.CheckAcceptedIntegrity(TempWarning), 'Integrity check is clean.');

        // deleting the actual line leaves an orphaned source that the integrity check lists
        DayPlanning.Delete(true);
        AssertAreEqual(1, FloatingMgt.CheckAcceptedIntegrity(TempWarning), 'Orphaned accepted source reported.');
        AssertIsTrue(HasCode(TempWarning, 'ORPHAN'), 'ORPHAN code.');
    end;

    // ---------------------------------------------------------------------------------------------------
    // 21 Midnight vs unset, structural validation, version
    // ---------------------------------------------------------------------------------------------------

    [Test]
    procedure MidnightIsDistinctFromUnsetTime()
    var
        FloatingRequest: Record "Floating Request";
        Id: Integer;
    begin
        Initialize();
        Id := InsertFR(SkillA, 1, 2);
        FloatingRequest.Get(Id);
        FloatingRequest."Window Start Time" := 000000T;
        FloatingRequest."Window End Time" := 060000T;
        FloatingRequest.Modify(true);

        FloatingRequest.Get(Id);
        AssertIsTrue(FloatingRequest."Window Start Time" <> 0T, 'Midnight is not the unset value.');
        AssertAreEqual(000000T, FloatingRequest."Window Start Time", 'Midnight read back.');
        AssertIsTrue(FloatingRequest."Requested Start Time" = 0T, 'Untouched time is unset.');
    end;

    [Test]
    procedure StructuralErrorsAreRejectedButConflictingRequirementsAreStored()
    var
        FloatingRequest: Record "Floating Request";
    begin
        Initialize();
        // zero hours
        FloatingRequest.Init();
        FloatingRequest."Job No." := TestJobNo;
        FloatingRequest."Job Task No." := TestTaskNo;
        FloatingRequest.Skill := SkillA;
        FloatingRequest."Sequence No." := 1;
        FloatingRequest."Required Hours" := 0;
        asserterror FloatingRequest.Insert(true);
        AssertErrorContains('Required Hours must be greater than 0');

        // reversed interval
        FloatingRequest."Required Hours" := 2;
        FloatingRequest."Window Start Time" := 120000T;
        FloatingRequest."Window End Time" := 080000T;
        asserterror FloatingRequest.Insert(true);
        AssertErrorContains('must be later than');

        // unknown skill
        FloatingRequest."Window Start Time" := 0T;
        FloatingRequest."Window End Time" := 0T;
        FloatingRequest.Skill := 'NOSUCHSKILL';
        asserterror FloatingRequest.Insert(true);
        AssertErrorContains('does not exist');

        // Earliest after Latest is a warning situation, not a structural error
        FloatingRequest.Skill := SkillA;
        FloatingRequest."Earliest Date" := D(20, 1, 2027);
        FloatingRequest."Latest Date" := D(10, 1, 2027);
        FloatingRequest.Insert(true);
        AssertAreEqual(D(20, 1, 2027), FloatingRequest."Earliest Date", 'Stored as entered.');
    end;

    // ---------------------------------------------------------------------------------------------------
    // O11: the existing sequence generator is unchanged (it now routes through InsertRequestedSlot)
    // ---------------------------------------------------------------------------------------------------

    [Test]
    procedure ExistingSequenceGeneratorStillCreatesTemplateBasedRequestedLines()
    var
        DayPlanning: Record "Day Planning";
        SequenceMgt: Codeunit "Day Planning Sequence Mgt.";
        SequenceNo: Integer;
    begin
        Initialize();
        SequenceNo := SequenceMgt.GenerateSequence(TestJobNo, TestTaskNo, CopyStr(SkillA, 1, 10), TemplateCode, D(11, 1, 2027), D(13, 1, 2027), '', 'ORD-X');

        DayPlanning.SetRange("Job No.", TestJobNo);
        AssertAreEqual(3, DayPlanning.Count(), 'Three working days.');
        DayPlanning.FindFirst();
        AssertAreEqual(1, SequenceNo, 'First free sequence.');
        AssertAreEqual(070000T, DayPlanning."Start Time Requested", 'Template start.');
        AssertAreEqual(160000T, DayPlanning."End Time Requested", 'Template end.');
        AssertAreEqual(60, DayPlanning."Idle Minutes Requested", 'Template idle.');
        AssertAreEqual(8, DayPlanning."Requested Hours", 'Hours = 9 h span - 60 min.');
        AssertAreEqual('', DayPlanning."Requested Resource No.", 'No resource.');
        AssertAreEqual(0, DayPlanning."Floating Request Entry No.", 'No floating source.');
        AssertAreEqual('ORD-X', DayPlanning."Order Intake No.", 'Order intake copied.');
    end;

    [Test]
    procedure NewSequenceAlwaysTakesANewNumberForNonOverlappingPeriods()
    var
        SequenceMgt: Codeunit "Day Planning Sequence Mgt.";
    begin
        Initialize();
        AssertAreEqual(1, SequenceMgt.GenerateSequence(TestJobNo, TestTaskNo, CopyStr(SkillA, 1, 10), TemplateCode, D(11, 1, 2027), D(13, 1, 2027), '', ''), 'First batch.');
        AssertAreEqual(2, SequenceMgt.GenerateSequence(TestJobNo, TestTaskNo, CopyStr(SkillA, 1, 10), TemplateCode, D(8, 2, 2027), D(10, 2, 2027), '', ''), 'Other month.');
        AssertAreEqual(3, SequenceMgt.GenerateSequence(TestJobNo, TestTaskNo, CopyStr(SkillA, 1, 10), TemplateCode, D(18, 1, 2027), D(20, 1, 2027), '', ''), 'Third batch.');

        AssertSequenceLines(1, D(11, 1, 2027), D(13, 1, 2027));
        AssertSequenceLines(2, D(8, 2, 2027), D(10, 2, 2027));
        AssertSequenceLines(3, D(18, 1, 2027), D(20, 1, 2027));
    end;

    [Test]
    procedure NewSequenceSkipsNumberHeldByFloatingRequest()
    var
        SequenceMgt: Codeunit "Day Planning Sequence Mgt.";
        FloatingMgt: Codeunit "Floating Request Mgt.";
    begin
        Initialize();
        FloatingMgt.QuickCreate(TestJobNo, TestTaskNo, SkillA, 1, 3, 0D, D(31, 1, 2027), 0T, 0T);

        AssertAreEqual(2, SequenceMgt.GenerateSequence(TestJobNo, TestTaskNo, CopyStr(SkillA, 1, 10), TemplateCode, D(11, 1, 2027), D(13, 1, 2027), '', ''), 'Sequence 1 is held by the Floating Request.');
    end;

    [Test]
    procedure FloatingOnlySequenceListedUntilDayPlanningExists()
    var
        SequenceMgt: Codeunit "Day Planning Sequence Mgt.";
        FloatingMgt: Codeunit "Floating Request Mgt.";
        Entries: JsonArray;
        Entry: JsonToken;
        Value: JsonToken;
    begin
        Initialize();
        FloatingMgt.QuickCreate(TestJobNo, TestTaskNo, SkillA, 1, 3, 0D, D(31, 1, 2027), 0T, 0T);

        Entries.ReadFrom(SequenceMgt.BuildFloatingSequencesJson(TestJobNo, '', ''));
        AssertAreEqual(1, Entries.Count(), 'One Floating Request only sequence.');
        Entries.Get(0, Entry);
        Entry.AsObject().Get('sequenceNo', Value);
        AssertAreEqual(1, Value.AsValue().AsInteger(), 'Sequence number.');
        Entry.AsObject().Get('skill', Value);
        AssertAreEqual(SkillA, Value.AsValue().AsText(), 'Skill.');

        SequenceMgt.InsertRequestedSlot(TestJobNo, TestTaskNo, SkillA, 1, D(11, 1, 2027), 070000T, 160000T, 60, 8, '', 0, '');

        Clear(Entries);
        Entries.ReadFrom(SequenceMgt.BuildFloatingSequencesJson(TestJobNo, '', ''));
        AssertAreEqual(0, Entries.Count(), 'The number now has a Day Planning line.');
    end;

    local procedure AssertSequenceLines(SequenceNo: Integer; FromDate: Date; ToDate: Date)
    var
        DayPlanning: Record "Day Planning";
    begin
        DayPlanning.SetRange("Job No.", TestJobNo);
        DayPlanning.SetRange("Job Task No.", TestTaskNo);
        DayPlanning.SetRange(Skill, SkillA);
        DayPlanning.SetRange("Sequence No.", SequenceNo);
        AssertAreEqual(3, DayPlanning.Count(), StrSubstNo('Sequence %1 holds only its own lines.', SequenceNo));
        DayPlanning.SetRange("Plan Date", FromDate, ToDate);
        AssertAreEqual(3, DayPlanning.Count(), StrSubstNo('Sequence %1 lines are in its own period.', SequenceNo));
    end;

    // ---------------------------------------------------------------------------------------------------
    // Order-intake UI (smoke tests through TestPage)
    // ---------------------------------------------------------------------------------------------------

    [Test]
    procedure JobTaskCardShowsFloatingRequestsAndStatus()
    var
        JobTaskCard: TestPage "Opti Job Task Card";
        FloatingMgt: Codeunit "Floating Request Mgt.";
    begin
        Initialize();
        FloatingMgt.QuickCreate(TestJobNo, TestTaskNo, SkillA, 2, 3, 0D, D(31, 1, 2027), 0T, 0T);

        JobTaskCard.OpenView();
        JobTaskCard.Filter.SetFilter("Job No.", TestJobNo);
        JobTaskCard.Filter.SetFilter("Job Task No.", TestTaskNo);
        JobTaskCard.First();
        AssertAreEqual('Floating', JobTaskCard.FloatingPlanningStatus.Value, 'Status field on the card.');
        JobTaskCard.FloatingRequests.First();
        AssertAreEqual(SkillA, JobTaskCard.FloatingRequests.Skill.Value, 'Part shows the skill.');
        AssertAreEqual('Outstanding', JobTaskCard.FloatingRequests.Status.Value, 'Part shows the status.');
        JobTaskCard.Close();
    end;

    [Test]
    [HandlerFunctions('GeneratorDialogHandler')]
    procedure GeneratorDialogInFloatingModeProducesRelativeSlots()
    var
        FloatingRequest: Record "Floating Request";
        GenerateDialog: Page "Generate Pre DayPlannings";
        Buf: Record "Pre DayPlanning Request Buf.";
        FloatingMgt: Codeunit "Floating Request Mgt.";
    begin
        Initialize();
        GenerateDialog.SetFloatingContext(TestJobNo, TestTaskNo, 'Test');
        if GenerateDialog.RunModal() = Action::OK then begin
            GenerateDialog.GetRequestBuffer(Buf);
            AssertAreEqual(3, FloatingMgt.GenerateFromBuffer(Buf, TestJobNo, TestTaskNo), 'Three workdays generated from the dialog values.');
        end else
            Error('The dialog did not return OK.');
        FloatingRequest.SetRange("Job No.", TestJobNo);
        AssertAreEqual(3, FloatingRequest.Count(), 'Three slots.');
    end;

    [ModalPageHandler]
    procedure GeneratorDialogHandler(var GenerateDialog: TestPage "Generate Pre DayPlannings")
    begin
        GenerateDialog.fldNumberOfWorkdays.SetValue(3);
        GenerateDialog.fldSkill.SetValue(SkillA);
        GenerateDialog.OK().Invoke();
    end;

    [Test]
    procedure QuickRequestBufferCreatesOneSequencePerPerson()
    var
        FloatingRequest: Record "Floating Request";
        Buf: Record "Pre DayPlanning Request Buf." temporary;
        FloatingMgt: Codeunit "Floating Request Mgt.";
    begin
        Initialize();
        NewBuffer(Buf);
        Buf.Skill := SkillB;
        Buf."No. of Resources" := 2;
        Buf.Monday := true;
        Buf.Tuesday := true;
        Buf.Wednesday := true;
        Buf.Thursday := true;
        Buf.Friday := true;
        Buf."Start Date" := D(4, 1, 2027);
        Buf."End Date" := D(8, 1, 2027);
        Buf.Modify();

        AssertAreEqual(10, FloatingMgt.GenerateRecurring(Buf, TestJobNo, TestTaskNo), 'Five days for each of two people.');

        FloatingRequest.SetRange("Job No.", TestJobNo);
        FloatingRequest.SetRange(Skill, SkillB);
        FloatingRequest.SetRange("Sequence No.", 1);
        AssertAreEqual(5, FloatingRequest.Count(), 'Person 1 = sequence 1.');
        FloatingRequest.SetRange("Sequence No.", 2);
        AssertAreEqual(5, FloatingRequest.Count(), 'Person 2 = sequence 2.');
    end;

    // ---------------------------------------------------------------------------------------------------
    // JSON contract (pass 2)
    // ---------------------------------------------------------------------------------------------------

    [Test]
    procedure SlotsJsonUsesIdsIsoFormatsAndWarnings()
    var
        FloatingRequest: Record "Floating Request";
        FloatingJson: Codeunit "Floating Request CPO Json";
        Slots: JsonArray;
        Slot: JsonObject;
        Token: JsonToken;
        Warnings: JsonArray;
        Id: Integer;
    begin
        Initialize();
        Id := InsertPlacedFR(SkillA, 1, 2, D(9, 1, 2027), 100000T, 120000T);
        FloatingRequest.Get(Id);
        FloatingRequest."Earliest Date" := D(10, 1, 2027);
        FloatingRequest.Modify(true);

        Slots.ReadFrom(FloatingJson.BuildFloatingSlotsJson(TestJobNo, TestTaskNo, D(8, 1, 2027)));
        AssertAreEqual(1, Slots.Count(), 'One slot.');
        Slots.Get(0, Token);
        Slot := Token.AsObject();
        Slot.Get('id', Token);
        AssertAreEqual(Id, Token.AsValue().AsInteger(), 'id');
        Slot.Get('proposedDate', Token);
        AssertAreEqual('2027-01-09', Token.AsValue().AsText(), 'ISO date.');
        Slot.Get('proposedStart', Token);
        AssertAreEqual('10:00', Token.AsValue().AsText(), 'HH:mm time.');
        Slot.Get('mappedDate', Token);
        AssertAreEqual('2027-01-08', Token.AsValue().AsText(), 'Relative workday 1 for anchor Fri 8 Jan.');
        Slot.Get('status', Token);
        AssertAreEqual('Outstanding', Token.AsValue().AsText(), 'status');
        Slot.Get('warnings', Token);
        Warnings := Token.AsArray();
        AssertAreEqual(1, Warnings.Count(), 'DATE_WINDOW warning delivered with the slot.');
    end;

    [Test]
    procedure PlanningPayloadGetsFloatingKeys()
    var
        FloatingJson: Codeunit "Floating Request CPO Json";
        Root: JsonObject;
        Token: JsonToken;
        Payload: Text;
        Id: Integer;
    begin
        // CPO pass 2: the planning payload is extended (not re-parsed) with the floating keys the JS needs
        Initialize();
        Id := InsertPlacedFR(SkillA, 1, 2, D(11, 1, 2027), 080000T, 100000T);
        Payload := '{"startDate":"2027-01-08","dayPlanningLines":[]}';
        FloatingJson.AppendFloatingData(Payload, TestJobNo, TestTaskNo, D(8, 1, 2027), D(8, 1, 2027), D(31, 1, 2027));

        AssertIsTrue(Root.ReadFrom(Payload), 'The extended payload is valid JSON.');
        AssertIsTrue(Root.Get('startDate', Token), 'Existing keys are kept.');
        AssertIsTrue(Root.Get('floatingSlots', Token), 'floatingSlots is added.');
        AssertAreEqual(1, Token.AsArray().Count(), 'The slot of the task is delivered.');
        AssertIsTrue(Root.Get('floatingDaily', Token), 'floatingDaily is added.');
        AssertAreEqual(1, Token.AsArray().Count(), 'The proposed hours of the window are delivered.');
        Root.Get('anchorDate', Token);
        AssertAreEqual('2027-01-08', Token.AsValue().AsText(), 'anchorDate');
        Root.Get('anchorWorkday1', Token);
        AssertAreEqual('2027-01-08', Token.AsValue().AsText(), 'Workday 1 of Friday 8 Jan is that Friday.');

        // a non-working anchor (Saturday): Workday 1 is the next working day (Monday)
        Payload := '{}';
        FloatingJson.AppendFloatingData(Payload, TestJobNo, TestTaskNo, D(9, 1, 2027), D(9, 1, 2027), D(31, 1, 2027));
        AssertIsTrue(Root.ReadFrom(Payload), 'The extension of an empty object is valid JSON.');
        Root.Get('anchorWorkday1', Token);
        AssertAreEqual('2027-01-11', Token.AsValue().AsText(), 'Workday 1 = first working day on/after a Saturday anchor.');
        Root.Get('floatingSlots', Token);
    end;

    [Test]
    procedure UndatedRelativeSlotsAreMaterialisedBeforePreviewAndAccept()
    var
        FloatingRequest: Record "Floating Request";
        DayPlanning: Record "Day Planning";
        FloatingJson: Codeunit "Floating Request CPO Json";
        Result: JsonObject;
        Token: JsonToken;
        Id1: Integer;
        Id2: Integer;
        Id3: Integer;
        Version3: Integer;
        Payload: Text;
    begin
        // What the CPO shows (relative slots at the anchor mapping) is what gets accepted
        Initialize();
        Id1 := InsertFR(SkillA, 1, 8);
        Id2 := InsertFR(SkillA, 1, 8);
        FloatingRequest.Get(Id2);
        FloatingRequest."Relative Workday No." := 2;
        FloatingRequest.Modify(true);
        Id3 := InsertPlacedFR(SkillA, 2, 8, D(13, 1, 2027), 080000T, 160000T);

        FloatingRequest.Get(Id3);
        Version3 := FloatingRequest."Version No.";
        Payload := StrSubstNo('{"jobNo":"%1","taskNo":"%2","scope":"skill","skill":"%3"}', TestJobNo, TestTaskNo, SkillA);
        AssertAreEqual(2, FloatingJson.FillUndatedProposalsJson(Payload, D(8, 1, 2027)), 'Only the two undated slots are filled.');
        AssertAreEqual(0, FloatingJson.FillUndatedProposalsJson(Payload, D(8, 1, 2027)), 'Idempotent.');
        FloatingRequest.Get(Id1);
        AssertAreEqual(D(8, 1, 2027), FloatingRequest."Proposed Date", 'Workday 1 of the Friday anchor.');
        AssertIsTrue(FloatingRequest."Proposed Start Time" <> 0T, 'A proposed time is defaulted.');
        FloatingRequest.Get(Id2);
        AssertAreEqual(D(11, 1, 2027), FloatingRequest."Proposed Date", 'Workday 2 skips the weekend.');
        FloatingRequest.Get(Id3);
        AssertAreEqual(D(13, 1, 2027), FloatingRequest."Proposed Date", 'An existing proposed date is kept.');
        AssertAreEqual(Version3, FloatingRequest."Version No.", 'The version of an untouched slot is unchanged.');

        Result.ReadFrom(FloatingJson.PreviewAcceptanceJson(Payload));
        Result.Get('errors', Token);
        AssertAreEqual(0, Token.AsValue().AsInteger(), 'No NO_DATE/NO_TIME errors.');
        Result.ReadFrom(FloatingJson.AcceptJson(Payload));
        Result.Get('ok', Token);
        AssertIsTrue(Token.AsValue().AsBoolean(), 'Accepted.');
        DayPlanning.SetRange("Job No.", TestJobNo);
        AssertAreEqual(3, DayPlanning.Count(), 'Three Day Planning lines.');
        DayPlanning.SetRange("Plan Date", D(8, 1, 2027));
        AssertAreEqual(1, DayPlanning.Count(), 'A line on the mapped Workday 1.');
        DayPlanning.SetRange("Plan Date", D(11, 1, 2027));
        AssertAreEqual(1, DayPlanning.Count(), 'A line on the mapped Workday 2.');
        DayPlanning.SetRange("Plan Date", D(13, 1, 2027));
        AssertAreEqual(1, DayPlanning.Count(), 'The slot with its own date keeps it.');
    end;

    [Test]
    procedure PreviewAndAcceptJsonByScopeAndSelection()
    var
        FloatingRequest: Record "Floating Request";
        FloatingJson: Codeunit "Floating Request CPO Json";
        Result: JsonObject;
        Token: JsonToken;
        Id1: Integer;
        Id2: Integer;
    begin
        Initialize();
        Id1 := InsertPlacedFR(SkillA, 1, 2, D(11, 1, 2027), 080000T, 100000T);
        Id2 := InsertFR(SkillA, 2, 2);

        // preview of the whole skill: the undated slot is an error, nothing is written
        Result.ReadFrom(FloatingJson.PreviewAcceptanceJson(StrSubstNo('{"jobNo":"%1","taskNo":"%2","scope":"skill","skill":"%3"}', TestJobNo, TestTaskNo, SkillA)));
        Result.Get('ok', Token);
        AssertIsFalse(Token.AsValue().AsBoolean(), 'Undated slot blocks acceptance.');

        // accept the explicit, valid selection with its version
        FloatingRequest.Get(Id1);
        Result.ReadFrom(FloatingJson.AcceptJson(StrSubstNo('{"jobNo":"%1","taskNo":"%2","selection":[{"id":%3,"version":%4}]}', TestJobNo, TestTaskNo, Id1, FloatingRequest."Version No.")));
        Result.Get('ok', Token);
        AssertIsTrue(Token.AsValue().AsBoolean(), 'Accepted.');
        Result.Get('accepted', Token);
        AssertAreEqual(1, Token.AsValue().AsInteger(), 'accepted count');
        FloatingRequest.Get(Id1);
        AssertAreEqual(FloatingRequest.Status::Accepted, FloatingRequest.Status, 'Accepted via JSON.');
        FloatingRequest.Get(Id2);
        AssertAreEqual(FloatingRequest.Status::Outstanding, FloatingRequest.Status, 'Other slot untouched.');
    end;
}
