/// <summary>
/// One record per individual requested time slot that is still "floating" (not necessarily dated).
/// Identity is the immutable Entry No.; sequence identity is the same composite as Day Planning
/// (Job No., Job Task No., Skill, Sequence No.). Accepted rows are kept as the traceable source of
/// the Day Planning line created from them and are then read-only.
/// </summary>
table 50623 "Floating Request"
{
    Caption = 'Floating Request';
    DataClassification = CustomerContent;
    LookupPageId = "Floating Requests";
    DrillDownPageId = "Floating Requests";

    fields
    {
        field(1; "Entry No."; Integer)
        {
            Caption = 'Entry No.';
            AutoIncrement = true;
            Editable = false;
        }
        field(2; "Job No."; Code[20])
        {
            Caption = 'Job No.';
            NotBlank = true;
            TableRelation = Job;
        }
        field(3; "Job Task No."; Code[20])
        {
            Caption = 'Job Task No.';
            NotBlank = true;
            TableRelation = "Job Task"."Job Task No." where("Job No." = field("Job No."));
        }
        field(4; Skill; Code[20])
        {
            Caption = 'Skill';
            TableRelation = "Skill Code";
        }
        field(5; "Sequence No."; Integer)
        {
            Caption = 'Sequence No.';
        }
        field(6; "Order Intake No."; Code[20])
        {
            Caption = 'Order Intake No.';
        }
        field(7; Description; Text[100])
        {
            Caption = 'Description';
        }
        field(8; "Relative Workday No."; Integer)
        {
            Caption = 'Relative Workday No.';
            MinValue = 0;
            ToolTip = 'Specifies the position in the work pattern: 1 is the first workday of the pattern. 0 means no relative position.';
        }
        field(10; "Requested Date"; Date)
        {
            Caption = 'Requested Date';
            ToolTip = 'Specifies the customer date for this slot. It is a fixed appointment only when Date Locked is on.';
        }
        field(11; "Date Locked"; Boolean)
        {
            Caption = 'Date Locked';
            ToolTip = 'Specifies that the Requested Date is a fixed customer requirement.';
        }
        field(12; "Earliest Date"; Date)
        {
            Caption = 'Earliest Date';
            ToolTip = 'Specifies the earliest allowed date (inclusive). Blank means no restriction.';
        }
        field(13; "Latest Date"; Date)
        {
            Caption = 'Latest Date';
            ToolTip = 'Specifies the latest allowed date (inclusive). Blank means no restriction.';
        }
        field(20; "Requested Start Time"; Time)
        {
            Caption = 'Requested Start Time';
        }
        field(21; "Requested End Time"; Time)
        {
            Caption = 'Requested End Time';
        }
        field(22; "Start Time Locked"; Boolean)
        {
            Caption = 'Start Time Locked';
        }
        field(23; "End Time Locked"; Boolean)
        {
            Caption = 'End Time Locked';
        }
        field(24; "Required Hours"; Decimal)
        {
            Caption = 'Required Hours';
            DecimalPlaces = 0 : 2;
            ToolTip = 'Specifies the demand quantity of this slot. It is never derived from the time window.';
        }
        field(25; "Idle Minutes"; Integer)
        {
            Caption = 'Idle Minutes';
            MinValue = 0;
        }
        field(30; "Window Start Time"; Time)
        {
            Caption = 'Window Start Time';
        }
        field(31; "Window End Time"; Time)
        {
            Caption = 'Window End Time';
        }
        field(40; "Proposed Date"; Date)
        {
            Caption = 'Proposed Date';
        }
        field(41; "Proposed Start Time"; Time)
        {
            Caption = 'Proposed Start Time';
        }
        field(42; "Proposed End Time"; Time)
        {
            Caption = 'Proposed End Time';
        }
        field(43; "Proposed Hours"; Decimal)
        {
            Caption = 'Proposed Hours';
            DecimalPlaces = 0 : 2;
            Editable = false;
        }
        field(50; Status; Enum "Floating Request Status")
        {
            Caption = 'Status';
            Editable = false;
        }
        field(51; "Accepted Day Line No."; Integer)
        {
            Caption = 'Accepted Day Line No.';
            Editable = false;
        }
        field(52; "Accepted At"; DateTime)
        {
            Caption = 'Accepted At';
            Editable = false;
        }
        field(53; "Accepted By"; Code[50])
        {
            Caption = 'Accepted By';
            Editable = false;
        }
        field(60; "Version No."; Integer)
        {
            Caption = 'Version No.';
            Editable = false;
        }
        field(70; "Requested Resource No."; Code[20])
        {
            Caption = 'Requested Resource No.';
            TableRelation = Resource;
            ToolTip = 'Specifies an optional same/named-person restriction for later assignment. It is not an assignment.';
        }
    }

    keys
    {
        key(PK; "Entry No.")
        {
            Clustered = true;
        }
        key(TaskKey; "Job No.", "Job Task No.", Skill, "Sequence No.", "Relative Workday No.")
        {
        }
        key(OutstandingKey; Status, "Job No.", "Job Task No.")
        {
        }
        key(OverlayKey; Status, "Proposed Date", Skill)
        {
            SumIndexFields = "Required Hours";
        }
    }

    var
        AcceptanceMode: Boolean;
        AcceptedLockedErr: Label 'Floating Request %1 is accepted and can no longer be changed.', Comment = '%1=Entry No.';
        AcceptedDeleteErr: Label 'Floating Request %1 is accepted and cannot be deleted.', Comment = '%1=Entry No.';

    trigger OnInsert()
    begin
        if Rec."Version No." = 0 then
            Rec."Version No." := 1;
        ValidateStructure();
    end;

    trigger OnModify()
    begin
        if (xRec.Status = xRec.Status::Accepted) and (not AcceptanceMode) then
            Error(AcceptedLockedErr, xRec."Entry No.");
        Rec."Version No." := xRec."Version No." + 1;
        ValidateStructure();
    end;

    trigger OnDelete()
    begin
        if Rec.Status = Rec.Status::Accepted then
            Error(AcceptedDeleteErr, Rec."Entry No.");
    end;

    /// <summary>
    /// Structural integrity (errors). Conflicting customer constraints (e.g. Earliest after Latest)
    /// are NOT errors here; they are scheduling warnings produced by codeunit 50619.
    /// </summary>
    procedure ValidateStructure()
    var
        SkillCode: Record "Skill Code";
        JobTask: Record "Job Task";
        MissingErr: Label '%1 must have a value in Floating Request %2.', Comment = '%1=Field caption, %2=Entry No.';
        HoursErr: Label 'Required Hours must be greater than 0 in Floating Request %1.', Comment = '%1=Entry No.';
        SkillErr: Label 'Skill %1 does not exist in Skill Codes.', Comment = '%1=Skill';
        TaskErr: Label 'Job Task %1 %2 does not exist.', Comment = '%1=Job No., %2=Job Task No.';
        IntervalErr: Label '%1 must be later than %2 in Floating Request %3.', Comment = '%1=End caption, %2=Start caption, %3=Entry No.';
    begin
        if Rec."Job No." = '' then
            Error(MissingErr, Rec.FieldCaption("Job No."), Rec."Entry No.");
        if Rec."Job Task No." = '' then
            Error(MissingErr, Rec.FieldCaption("Job Task No."), Rec."Entry No.");
        if not JobTask.Get(Rec."Job No.", Rec."Job Task No.") then
            Error(TaskErr, Rec."Job No.", Rec."Job Task No.");
        if Rec.Skill = '' then
            Error(MissingErr, Rec.FieldCaption(Skill), Rec."Entry No.");
        // AL does not short-circuit: check the length before Get(), which errors on an over-long key.
        if StrLen(Rec.Skill) > MaxStrLen(SkillCode.Code) then
            Error(SkillErr, Rec.Skill);
        if not SkillCode.Get(Rec.Skill) then
            Error(SkillErr, Rec.Skill);
        if Rec."Required Hours" <= 0 then
            Error(HoursErr, Rec."Entry No.");
        if (Rec."Requested Start Time" <> 0T) and (Rec."Requested End Time" <> 0T) then
            if Rec."Requested End Time" <= Rec."Requested Start Time" then
                Error(IntervalErr, Rec.FieldCaption("Requested End Time"), Rec.FieldCaption("Requested Start Time"), Rec."Entry No.");
        if (Rec."Window Start Time" <> 0T) and (Rec."Window End Time" <> 0T) then
            if Rec."Window End Time" <= Rec."Window Start Time" then
                Error(IntervalErr, Rec.FieldCaption("Window End Time"), Rec.FieldCaption("Window Start Time"), Rec."Entry No.");
        if (Rec."Proposed Start Time" <> 0T) and (Rec."Proposed End Time" <> 0T) then
            if Rec."Proposed End Time" <= Rec."Proposed Start Time" then
                Error(IntervalErr, Rec.FieldCaption("Proposed End Time"), Rec.FieldCaption("Proposed Start Time"), Rec."Entry No.");
        CalcProposedHours();
    end;

    /// <summary>Proposed Hours = proposed span minus idle minutes; 0 while the proposed times are not both set.</summary>
    procedure CalcProposedHours()
    begin
        if (Rec."Proposed Start Time" <> 0T) and (Rec."Proposed End Time" <> 0T) then
            Rec."Proposed Hours" := ((Rec."Proposed End Time" - Rec."Proposed Start Time") div 60000 - Rec."Idle Minutes") / 60
        else
            Rec."Proposed Hours" := 0;
    end;

    /// <summary>
    /// Written only by codeunit 50620 "Floating Request Acceptance", inside the same transaction as
    /// the Day Planning insert.
    /// </summary>
    procedure MarkAccepted(DayLineNo: Integer)
    begin
        Rec.Status := Rec.Status::Accepted;
        Rec."Accepted Day Line No." := DayLineNo;
        Rec."Accepted At" := CurrentDateTime();
        Rec."Accepted By" := CopyStr(UserId(), 1, MaxStrLen(Rec."Accepted By"));
        AcceptanceMode := true;
        Rec.Modify(true);
        AcceptanceMode := false;
    end;
}
