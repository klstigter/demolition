codeunit 60042 "Day Planning Plan Status Tests"
{
    // Table 50610 "Day Planning".AssignedCheck(): "Plan Status" follows Assigned (Gantt bar colour).
    // In-memory records only, nothing is inserted.
    Subtype = Test;
    TestPermissions = Disabled;

    [Test]
    procedure FullyAssignedInRequestBecomesInProgress()
    var
        DayPlanning: Record "Day Planning";
    begin
        SetAssignment(DayPlanning);
        DayPlanning."Plan Status" := DayPlanning."Plan Status"::"In Request";

        DayPlanning.AssignedCheck();

        AssertAreEqual(true, DayPlanning.Assigned, 'Assigned');
        AssertAreEqual(DayPlanning."Plan Status"::"In Progress", DayPlanning."Plan Status", 'Plan Status');
    end;

    [Test]
    procedure UnassignedInProgressBecomesInRequest()
    var
        DayPlanning: Record "Day Planning";
    begin
        SetAssignment(DayPlanning);
        DayPlanning.Assigned := true;
        DayPlanning."Plan Status" := DayPlanning."Plan Status"::"In Progress";
        DayPlanning."Assigned Resource No." := '';

        DayPlanning.AssignedCheck();

        AssertAreEqual(false, DayPlanning.Assigned, 'Assigned');
        AssertAreEqual(DayPlanning."Plan Status"::"In Request", DayPlanning."Plan Status", 'Plan Status');
    end;

    [Test]
    procedure AcceptedAndRejectedAreNotChanged()
    var
        DayPlanning: Record "Day Planning";
    begin
        SetAssignment(DayPlanning);
        DayPlanning."Plan Status" := DayPlanning."Plan Status"::Accepted;
        DayPlanning.AssignedCheck();
        AssertAreEqual(DayPlanning."Plan Status"::Accepted, DayPlanning."Plan Status", 'Accepted');

        DayPlanning."Plan Status" := DayPlanning."Plan Status"::Rejected;
        DayPlanning.AssignedCheck();
        AssertAreEqual(DayPlanning."Plan Status"::Rejected, DayPlanning."Plan Status", 'Rejected');
    end;

    [Test]
    procedure NeverAssignedInRequestStaysInRequest()
    var
        DayPlanning: Record "Day Planning";
    begin
        DayPlanning."Plan Status" := DayPlanning."Plan Status"::"In Request";

        DayPlanning.AssignedCheck();

        AssertAreEqual(false, DayPlanning.Assigned, 'Assigned');
        AssertAreEqual(DayPlanning."Plan Status"::"In Request", DayPlanning."Plan Status", 'Plan Status');
    end;

    [Test]
    procedure KeepPlanStatusLeavesInRequest()
    var
        DayPlanning: Record "Day Planning";
    begin
        SetAssignment(DayPlanning);
        DayPlanning."Plan Status" := DayPlanning."Plan Status"::"In Request";
        DayPlanning.SetKeepPlanStatus(true);

        DayPlanning.AssignedCheck();

        AssertAreEqual(true, DayPlanning.Assigned, 'Assigned');
        AssertAreEqual(DayPlanning."Plan Status"::"In Request", DayPlanning."Plan Status", 'Plan Status');
    end;

    [Test]
    procedure KeepPlanStatusResetAppliesRuleAgain()
    var
        DayPlanning: Record "Day Planning";
    begin
        SetAssignment(DayPlanning);
        DayPlanning."Plan Status" := DayPlanning."Plan Status"::"In Request";
        DayPlanning.SetKeepPlanStatus(true);
        DayPlanning.SetKeepPlanStatus(false);

        DayPlanning.AssignedCheck();

        AssertAreEqual(DayPlanning."Plan Status"::"In Progress", DayPlanning."Plan Status", 'Plan Status');
    end;

    [Test]
    procedure HoursWithoutResourceIsNotFullyAssigned()
    var
        DayPlanning: Record "Day Planning";
    begin
        // OnInsert/OnModify set In Progress only when IsFullyAssigned()
        SetAssignment(DayPlanning);
        AssertAreEqual(true, DayPlanning.IsFullyAssigned(), 'All fields filled');

        DayPlanning."Assigned Resource No." := '';
        AssertAreEqual(false, DayPlanning.IsFullyAssigned(), 'No resource');
    end;

    local procedure SetAssignment(var DayPlanning: Record "Day Planning")
    begin
        DayPlanning."Plan Date" := DMY2Date(5, 1, 2026);
        DayPlanning."Assigned Resource No." := 'DPPS-RES';
        DayPlanning."Start Time Assigned" := 080000T;
        DayPlanning."End Time Assigned" := 160000T;
        DayPlanning."Assigned Hours" := 8;
    end;

    local procedure AssertAreEqual(Expected: Variant; Actual: Variant; ErrMsg: Text)
    begin
        if Format(Expected) <> Format(Actual) then
            Error('%1: expected %2, got %3', ErrMsg, Expected, Actual);
    end;
}
