/// <summary>Quick request dialog: skill, number of people, hours and an optional deadline/window. No date, no resource.</summary>
page 50666 "Floating Quick Request"
{
    PageType = StandardDialog;
    Caption = 'New Quick Request';
    SourceTable = "Pre DayPlanning Request Buf.";
    SourceTableTemporary = true;
    InsertAllowed = false;
    DeleteAllowed = false;

    layout
    {
        area(Content)
        {
            group(General)
            {
                Caption = 'Request';

                field(Skill; Rec.Skill)
                {
                    ApplicationArea = All;
                    ShowMandatory = true;
                    ToolTip = 'Specifies the skill that is needed.';
                }
                field("No. of Resources"; Rec."No. of Resources")
                {
                    ApplicationArea = All;
                    Caption = 'Number of people';
                    ToolTip = 'Specifies how many people are needed. One slot is created per person.';
                }
                field("Required Hours"; Rec."Required Hours")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the amount of work per person in hours. Leave 0 to use the full day of the Work-Hour Template.';
                }
            }
            group(Limits)
            {
                Caption = 'Deadline and time window (optional)';

                field("Earliest Date"; Rec."Floating Earliest Date")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the earliest date the work may be done.';
                }
                field("Latest Date"; Rec."Floating Latest Date")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the deadline: the latest date the work may be done.';
                }
                field("Window Start"; Rec."Window Start")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the start of the period of the day in which the work must be done.';
                }
                field("Window End"; Rec."Window End")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the end of the period of the day in which the work must be done.';
                }
            }
        }
    }

    trigger OnOpenPage()
    var
        DailyOptimizerSetup: Record "Daily Optimizer Setup";
    begin
        Rec.Init();
        Rec."Entry No." := 1;
        Rec."No. of Resources" := 1;
        if DailyOptimizerSetup.Get() then
            Rec.Skill := DailyOptimizerSetup."Default Skill";
        Rec.Insert();
    end;

    procedure GetRequestBuffer(var RequestBuf: Record "Pre DayPlanning Request Buf.")
    begin
        RequestBuf := Rec;
    end;
}
