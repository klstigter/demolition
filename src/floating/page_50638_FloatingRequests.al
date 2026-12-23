page 50638 "Floating Requests"
{
    Caption = 'Floating Requests';
    PageType = ListPart;
    SourceTable = "Floating Request";
    InsertAllowed = false;
    DeleteAllowed = true;
    ModifyAllowed = true;
    ApplicationArea = All;
    UsageCategory = None;

    layout
    {
        area(Content)
        {
            repeater(Lines)
            {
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
                field("Relative Workday No."; Rec."Relative Workday No.")
                {
                    ApplicationArea = All;
                    Editable = RowEditable;
                }
                field("Required Hours"; Rec."Required Hours")
                {
                    ApplicationArea = All;
                    Editable = RowEditable;
                    ToolTip = 'Specifies the demand quantity of the slot.';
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
                field("Proposed Date"; Rec."Proposed Date")
                {
                    ApplicationArea = All;
                    Editable = RowEditable;
                    ToolTip = 'Specifies the tentative date chosen by the planner. It never overwrites the customer requirements.';
                }
                field(Status; Rec.Status)
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies whether the slot is still outstanding or has been accepted into Day Planning.';
                }
                field("Requested Date"; Rec."Requested Date")
                {
                    ApplicationArea = All;
                    Visible = ShowAdvanced;
                    Editable = RowEditable;
                }
                field("Date Locked"; Rec."Date Locked")
                {
                    ApplicationArea = All;
                    Visible = ShowAdvanced;
                    Editable = RowEditable;
                }
                field("Requested Start Time"; Rec."Requested Start Time")
                {
                    ApplicationArea = All;
                    Visible = ShowAdvanced;
                    Editable = RowEditable;
                }
                field("Requested End Time"; Rec."Requested End Time")
                {
                    ApplicationArea = All;
                    Visible = ShowAdvanced;
                    Editable = RowEditable;
                }
                field("Start Time Locked"; Rec."Start Time Locked")
                {
                    ApplicationArea = All;
                    Visible = ShowAdvanced;
                    Editable = RowEditable;
                }
                field("End Time Locked"; Rec."End Time Locked")
                {
                    ApplicationArea = All;
                    Visible = ShowAdvanced;
                    Editable = RowEditable;
                }
                field("Window Start Time"; Rec."Window Start Time")
                {
                    ApplicationArea = All;
                    Visible = ShowAdvanced;
                    Editable = RowEditable;
                }
                field("Window End Time"; Rec."Window End Time")
                {
                    ApplicationArea = All;
                    Visible = ShowAdvanced;
                    Editable = RowEditable;
                }
                field("Proposed Start Time"; Rec."Proposed Start Time")
                {
                    ApplicationArea = All;
                    Visible = ShowAdvanced;
                    Editable = RowEditable;
                }
                field("Proposed End Time"; Rec."Proposed End Time")
                {
                    ApplicationArea = All;
                    Visible = ShowAdvanced;
                    Editable = RowEditable;
                }
                field("Idle Minutes"; Rec."Idle Minutes")
                {
                    ApplicationArea = All;
                    Visible = ShowAdvanced;
                    Editable = RowEditable;
                }
                field("Requested Resource No."; Rec."Requested Resource No.")
                {
                    ApplicationArea = All;
                    Visible = ShowAdvanced;
                    Editable = RowEditable;
                }
                field(Description; Rec.Description)
                {
                    ApplicationArea = All;
                    Visible = ShowAdvanced;
                    Editable = RowEditable;
                }
            }
        }
    }

    actions
    {
        area(Processing)
        {
            action(ToggleAdvanced)
            {
                ApplicationArea = All;
                Caption = 'Show/Hide Advanced Columns';
                Image = ShowList;
                ToolTip = 'Shows or hides the date/time locks, requested times, time window and resource restriction columns.';

                trigger OnAction()
                begin
                    ShowAdvanced := not ShowAdvanced;
                end;
            }
        }
    }

    var
        ShowAdvanced: Boolean;
        RowEditable: Boolean;

    trigger OnAfterGetRecord()
    begin
        SetRowEditable();
    end;

    trigger OnNewRecord(BelowxRec: Boolean)
    begin
        SetRowEditable();
    end;

    local procedure SetRowEditable()
    begin
        RowEditable := Rec.Status = Rec.Status::Outstanding;
    end;

    /// <summary>Entry numbers of the rows the user selected (the current row when nothing else is selected).</summary>
    procedure GetSelectedEntryNos(var EntryNos: List of [Integer])
    var
        FloatingRequest: Record "Floating Request";
    begin
        CurrPage.SetSelectionFilter(FloatingRequest);
        if FloatingRequest.FindSet() then
            repeat
                if FloatingRequest.Status = FloatingRequest.Status::Outstanding then
                    EntryNos.Add(FloatingRequest."Entry No.");
            until FloatingRequest.Next() = 0;
    end;
}
