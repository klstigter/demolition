page 50713 "Floating Request Card"
{
    Caption = 'Floating Request Card';
    PageType = Card;
    SourceTable = "Floating Request";
    InsertAllowed = false;
    DeleteAllowed = true;
    ApplicationArea = All;
    UsageCategory = None;
    DataCaptionFields = "Entry No.", Skill, "Sequence No.";

    layout
    {
        area(Content)
        {
            group(General)
            {
                Caption = 'General';
                field("Entry No."; Rec."Entry No.")
                {
                    ApplicationArea = All;
                    Editable = false;
                    ToolTip = 'Specifies the unique number of the floating request.';
                }
                field("Job No."; Rec."Job No.")
                {
                    ApplicationArea = All;
                    Editable = false;
                    ToolTip = 'Specifies the project of the requested slot.';
                }
                field("Job Task No."; Rec."Job Task No.")
                {
                    ApplicationArea = All;
                    Editable = false;
                    ToolTip = 'Specifies the project task of the requested slot.';
                }
                field(Skill; Rec.Skill)
                {
                    ApplicationArea = All;
                    Editable = false;
                    ToolTip = 'Specifies the skill of the requested slot.';
                }
                field("Sequence No."; Rec."Sequence No.")
                {
                    ApplicationArea = All;
                    Editable = false;
                    ToolTip = 'Specifies the sequence the slot belongs to.';
                }
                field(Description; Rec.Description)
                {
                    ApplicationArea = All;
                    Editable = RowEditable;
                    ToolTip = 'Specifies the description of the slot.';
                }
                field("Order Intake No."; Rec."Order Intake No.")
                {
                    ApplicationArea = All;
                    Editable = false;
                    ToolTip = 'Specifies the order intake the slot originates from.';
                }
                field("Requested Resource No."; Rec."Requested Resource No.")
                {
                    ApplicationArea = All;
                    Editable = RowEditable;
                }
                field(Status; Rec.Status)
                {
                    ApplicationArea = All;
                    Editable = false;
                    ToolTip = 'Specifies whether the slot is still outstanding or has been accepted into Day Planning.';
                }
            }
            group(CustomerRequest)
            {
                Caption = 'Customer Request';
                field("Relative Workday No."; Rec."Relative Workday No.")
                {
                    ApplicationArea = All;
                    Editable = RowEditable;
                }
                field("Requested Date"; Rec."Requested Date")
                {
                    ApplicationArea = All;
                    Editable = RowEditable;
                }
                field("Date Locked"; Rec."Date Locked")
                {
                    ApplicationArea = All;
                    Editable = RowEditable;
                }
                field("Earliest Date"; Rec."Earliest Date")
                {
                    ApplicationArea = All;
                    Editable = RowEditable;
                }
                field("Latest Date"; Rec."Latest Date")
                {
                    ApplicationArea = All;
                    Editable = RowEditable;
                }
                field("Requested Start Time"; Rec."Requested Start Time")
                {
                    ApplicationArea = All;
                    Editable = RowEditable;
                    ToolTip = 'Specifies the start time requested by the customer.';
                }
                field("Requested End Time"; Rec."Requested End Time")
                {
                    ApplicationArea = All;
                    Editable = RowEditable;
                    ToolTip = 'Specifies the end time requested by the customer.';
                }
                field("Start Time Locked"; Rec."Start Time Locked")
                {
                    ApplicationArea = All;
                    Editable = RowEditable;
                    ToolTip = 'Specifies that the requested start time is a fixed customer requirement.';
                }
                field("End Time Locked"; Rec."End Time Locked")
                {
                    ApplicationArea = All;
                    Editable = RowEditable;
                    ToolTip = 'Specifies that the requested end time is a fixed customer requirement.';
                }
                field("Window Start Time"; Rec."Window Start Time")
                {
                    ApplicationArea = All;
                    Editable = RowEditable;
                    ToolTip = 'Specifies the earliest time of day the work may start.';
                }
                field("Window End Time"; Rec."Window End Time")
                {
                    ApplicationArea = All;
                    Editable = RowEditable;
                    ToolTip = 'Specifies the latest time of day the work may end.';
                }
                field("Required Hours"; Rec."Required Hours")
                {
                    ApplicationArea = All;
                    Editable = RowEditable;
                }
                field("Idle Minutes"; Rec."Idle Minutes")
                {
                    ApplicationArea = All;
                    Editable = RowEditable;
                    ToolTip = 'Specifies the idle time in minutes within the slot.';
                }
            }
            group(ProposedPlacement)
            {
                Caption = 'Proposed Placement';
                field("Proposed Date"; Rec."Proposed Date")
                {
                    ApplicationArea = All;
                    Editable = RowEditable;
                    ToolTip = 'Specifies the tentative date chosen by the planner. It never overwrites the customer requirements.';
                }
                field("Proposed Start Time"; Rec."Proposed Start Time")
                {
                    ApplicationArea = All;
                    Editable = RowEditable;
                    ToolTip = 'Specifies the tentative start time chosen by the planner.';
                }
                field("Proposed End Time"; Rec."Proposed End Time")
                {
                    ApplicationArea = All;
                    Editable = RowEditable;
                    ToolTip = 'Specifies the tentative end time chosen by the planner.';
                }
                field("Proposed Hours"; Rec."Proposed Hours")
                {
                    ApplicationArea = All;
                    Editable = false;
                    ToolTip = 'Specifies the proposed time span minus the idle minutes.';
                }
            }
            group(Acceptance)
            {
                Caption = 'Acceptance';
                Visible = IsAccepted;
                field("Accepted Day Line No."; Rec."Accepted Day Line No.")
                {
                    ApplicationArea = All;
                    Editable = false;
                    ToolTip = 'Specifies the Day Planning line created from this request.';
                }
                field("Accepted At"; Rec."Accepted At")
                {
                    ApplicationArea = All;
                    Editable = false;
                    ToolTip = 'Specifies when the request was accepted.';
                }
                field("Accepted By"; Rec."Accepted By")
                {
                    ApplicationArea = All;
                    Editable = false;
                    ToolTip = 'Specifies who accepted the request.';
                }
            }
        }
    }

    var
        RowEditable: Boolean;
        IsAccepted: Boolean;

    trigger OnAfterGetCurrRecord()
    begin
        RowEditable := Rec.Status = Rec.Status::Outstanding;
        IsAccepted := Rec.Status = Rec.Status::Accepted;
    end;
}
