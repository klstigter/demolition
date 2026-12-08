codeunit 60039 "Sequence Skill Confirm Tests"
{
    // Codeunit 50695 ExecuteSequenceSelection ("Modify Sequence" > Execute).
    // Every test ends with RollbackTestData(), so no test record stays in the database.
    Subtype = Test;
    TestPermissions = Disabled;

    var
        SequenceMgt: Codeunit "Day Planning Sequence Mgt.";
        ConfirmCount: Integer;
        ConfirmAnswer: Boolean;
        JobNoTok: Label 'SSCT-JOB', Locked = true;
        TaskNoTok: Label '1000', Locked = true;
        SkillTok: Label 'SSCTSKL', Locked = true;
        OtherSkillTok: Label 'SSCTOTH', Locked = true;
        MatchResTok: Label 'SSCT-MATCH', Locked = true;
        OtherResTok: Label 'SSCT-OTHER', Locked = true;
        NoSkillResTok: Label 'SSCT-NONE', Locked = true;
        TemplateTok: Label 'SSCT-TMPL', Locked = true;

    [Test]
    [HandlerFunctions('ConfirmHandler')]
    procedure MismatchRequestedFiveLinesYesAsksOnceAndUpdatesAll()
    begin
        Initialize(false);
        ConfirmAnswer := true;

        Check(Execute('resource', false, OtherResTok), 'Execute must report success after Yes.');

        Check(ConfirmCount = 1, StrSubstNo('Expected 1 confirmation, got %1.', ConfirmCount));
        Check(CountRequested(OtherResTok) = 5, 'All 5 lines must get the requested resource.');
        Check(CountSequenceLines() = 5, 'The lines must keep the sequence skill.');
        RollbackTestData();
    end;

    [Test]
    [HandlerFunctions('ConfirmHandler')]
    procedure MismatchRequestedNoChangesNothing()
    begin
        Initialize(false);
        ConfirmAnswer := false;

        Check(not Execute('resource', false, OtherResTok), 'Execute must report cancelled after No.');

        Check(ConfirmCount = 1, StrSubstNo('Expected 1 confirmation, got %1.', ConfirmCount));
        Check(CountRequested('') = 5, 'No line may change after No.');
        RollbackTestData();
    end;

    [Test]
    [HandlerFunctions('ConfirmHandler')]
    procedure MismatchAssignedYesAsksOnceAndUpdatesAll()
    begin
        Initialize(false);
        ConfirmAnswer := true;

        Check(Execute('resource', true, OtherResTok), 'Execute must report success after Yes.');

        Check(ConfirmCount = 1, StrSubstNo('Expected 1 confirmation, got %1.', ConfirmCount));
        Check(CountAssigned(OtherResTok) = 5, 'All 5 lines must get the assigned resource.');
        Check(CountSequenceLines() = 5, 'The lines must keep the sequence skill.');
        RollbackTestData();
    end;

    [Test]
    [HandlerFunctions('ConfirmHandler')]
    procedure MismatchAssignedNoChangesNothing()
    begin
        Initialize(false);
        ConfirmAnswer := false;

        Check(not Execute('resource', true, OtherResTok), 'Execute must report cancelled after No.');

        Check(ConfirmCount = 1, StrSubstNo('Expected 1 confirmation, got %1.', ConfirmCount));
        Check(CountAssigned('') = 5, 'No line may change after No.');
        RollbackTestData();
    end;

    // No handler on the next tests: any popup makes them fail.
    [Test]
    procedure MatchingSkillUpdatesWithoutPopup()
    begin
        Initialize(false);

        Check(Execute('resource', false, MatchResTok), 'Execute must succeed.');

        Check(CountRequested(MatchResTok) = 5, 'All 5 lines must get the requested resource.');
        RollbackTestData();
    end;

    [Test]
    procedure SetupSwitchOnUpdatesWithoutPopup()
    begin
        Initialize(true);

        Check(Execute('resource', false, OtherResTok), 'Execute must succeed.');

        Check(CountRequested(OtherResTok) = 5, 'All 5 lines must get the requested resource.');
        RollbackTestData();
    end;

    [Test]
    procedure ResourceWithoutAnySkillStillRaisesError()
    begin
        Initialize(true);

        asserterror Execute('resource', false, NoSkillResTok);

        Check(StrPos(GetLastErrorText(), 'does not have a Skill assigned') > 0, GetLastErrorText());
    end;

    [Test]
    procedure ModifyTimeSlotsStillWorks()
    var
        DayPlanning: Record "Day Planning";
    begin
        Initialize(false);

        Check(Execute('times', false, ''), 'Execute must succeed.');

        FilterSequence(DayPlanning);
        DayPlanning.SetRange("Start Time Requested", 080000T);
        DayPlanning.SetRange("End Time Requested", 120000T);
        Check(DayPlanning.Count() = 5, 'All 5 lines must get the new times.');
        RollbackTestData();
    end;

    [Test]
    procedure DeleteTimeSlotsStillWorks()
    begin
        Initialize(false);

        Check(Execute('delete', false, ''), 'Execute must succeed.');

        Check(CountSequenceLines() = 0, 'All 5 lines must be deleted.');
        RollbackTestData();
    end;

    [Test]
    procedure AddTimeSlotsStillWorks()
    begin
        Initialize(false);

        Check(Execute('add', false, ''), 'Execute must succeed.');

        Check(CountSequenceLines() > 5, 'New lines must be added.');
        RollbackTestData();
    end;

    [ConfirmHandler]
    procedure ConfirmHandler(Question: Text[1024]; var Reply: Boolean)
    begin
        ConfirmCount += 1;
        Reply := ConfirmAnswer;
    end;

    local procedure Initialize(HideConfirm: Boolean)
    var
        Job: Record Job;
        JobTask: Record "Job Task";
        Setup: Record "Daily Optimizer Setup";
        WorkHourTemplate: Record "Work-Hour Template";
        DayPlanning: Record "Day Planning";
        LineNo: Integer;
    begin
        ConfirmCount := 0;

        if not Setup.Get() then begin
            Setup.Init();
            Setup.Insert();
        end;
        Setup."Do Not Show Skill Confirm" := HideConfirm;
        Setup.Modify();

        Job.Init();
        Job."No." := JobNoTok;
        Job.Insert();
        JobTask.Init();
        JobTask."Job No." := JobNoTok;
        JobTask."Job Task No." := TaskNoTok;
        JobTask."Job Task Type" := JobTask."Job Task Type"::Posting;
        JobTask.Insert();

        InsertSkill(SkillTok);
        InsertSkill(OtherSkillTok);
        InsertResource(MatchResTok, SkillTok);
        InsertResource(OtherResTok, OtherSkillTok);
        InsertResource(NoSkillResTok, '');

        WorkHourTemplate.Init();
        WorkHourTemplate.Code := TemplateTok;
        WorkHourTemplate.Monday := 8;
        WorkHourTemplate.Tuesday := 8;
        WorkHourTemplate.Wednesday := 8;
        WorkHourTemplate.Thursday := 8;
        WorkHourTemplate.Friday := 8;
        WorkHourTemplate.Insert();

        for LineNo := 1 to 5 do begin
            DayPlanning.Init();
            DayPlanning."Job No." := JobNoTok;
            DayPlanning."Job Task No." := TaskNoTok;
            DayPlanning."Day Line No." := LineNo * 10000;
            DayPlanning.Skill := SkillTok;
            DayPlanning."Sequence No." := 1;
            DayPlanning."Plan Date" := FirstMonday() + LineNo - 1;
            DayPlanning."Start Time Requested" := 070000T;
            DayPlanning."End Time Requested" := 160000T;
            DayPlanning.Insert(true);
        end;
    end;

    local procedure InsertSkill(SkillCode: Code[10])
    var
        Skill: Record "Skill Code";
    begin
        Skill.Init();
        Skill.Code := SkillCode;
        Skill.Insert();
    end;

    local procedure InsertResource(ResourceNo: Code[20]; SkillCode: Code[10])
    var
        Resource: Record Resource;
        ResourceSkill: Record "Resource Skill";
    begin
        Resource.Init();
        Resource."No." := ResourceNo;
        Resource.Insert();
        if SkillCode = '' then
            exit;
        ResourceSkill.Init();
        ResourceSkill.Type := ResourceSkill.Type::Resource;
        ResourceSkill."No." := ResourceNo;
        ResourceSkill."Skill Code" := SkillCode;
        ResourceSkill.Insert();
    end;

    local procedure Execute(ActionName: Text; AssignedSide: Boolean; ResourceNo: Text): Boolean
    var
        Payload: JsonObject;
        Lines: JsonObject;
        Pattern: JsonObject;
        DayPattern: JsonObject;
        Dates: JsonArray;
        LineNo: Integer;
        PayloadText: Text;
    begin
        for LineNo := 1 to 5 do begin
            Lines.Add(StrSubstNo('%1|%2|%3', JobNoTok, TaskNoTok, Format(LineNo * 10000, 0, 9)),
                Format(FirstMonday() + LineNo - 1, 0, 9));
            Clear(DayPattern);
            DayPattern.Add('start', '08:00:00');
            DayPattern.Add('end', '12:00:00');
            DayPattern.Add('idle', 0);
            Pattern.Add(Format(LineNo), DayPattern);
        end;
        // The week after the existing lines, for "add".
        for LineNo := 7 to 11 do
            Dates.Add(Format(FirstMonday() + LineNo, 0, 9));

        Payload.Add('action', ActionName);
        Payload.Add('assigned', AssignedSide);
        Payload.Add('section', SequenceMgt.BuildSectionId(JobNoTok, TaskNoTok, SkillTok, 1));
        Payload.Add('template', TemplateTok);
        Payload.Add('resource', ResourceNo);
        Payload.Add('dates', Dates);
        Payload.Add('lines', Lines);
        Payload.Add('pattern', Pattern);
        Payload.WriteTo(PayloadText);
        exit(SequenceMgt.ExecuteSequenceSelection(PayloadText, JobNoTok, TaskNoTok));
    end;

    local procedure FirstMonday(): Date
    begin
        exit(CalcDate('<CW+1D+4W>', Today()));
    end;

    local procedure FilterSequence(var DayPlanning: Record "Day Planning")
    begin
        DayPlanning.SetRange("Job No.", JobNoTok);
        DayPlanning.SetRange("Job Task No.", TaskNoTok);
        DayPlanning.SetRange(Skill, SkillTok);
    end;

    local procedure CountSequenceLines(): Integer
    var
        DayPlanning: Record "Day Planning";
    begin
        FilterSequence(DayPlanning);
        exit(DayPlanning.Count());
    end;

    local procedure CountRequested(ResourceNo: Code[20]): Integer
    var
        DayPlanning: Record "Day Planning";
    begin
        FilterSequence(DayPlanning);
        DayPlanning.SetRange("Requested Resource No.", ResourceNo);
        exit(DayPlanning.Count());
    end;

    local procedure CountAssigned(ResourceNo: Code[20]): Integer
    var
        DayPlanning: Record "Day Planning";
    begin
        FilterSequence(DayPlanning);
        DayPlanning.SetRange("Assigned Resource No.", ResourceNo);
        exit(DayPlanning.Count());
    end;

    local procedure Check(Condition: Boolean; FailureText: Text)
    begin
        if not Condition then
            Error(FailureText);
    end;

    local procedure RollbackTestData()
    begin
        asserterror Error('Rollback test data');
    end;
}
