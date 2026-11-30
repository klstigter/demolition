page 50735 "Register Absence List"
{
    Caption = 'Register Absence Lines';
    PageType = List;
    SourceTable = "Register Absence";
    UsageCategory = None;
    ApplicationArea = All;
    Editable = false;
    CardPageId = "Register Absence";

    layout
    {
        area(content)
        {
            repeater(General)
            {
                field("Line No."; Rec."Line No.")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the line number.';
                }
                field("Resource No."; Rec."Resource No.")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the resource this absence line applies to.';
                }
                field(Date; Rec.Date)
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the absence date.';
                }
                field("Absence Reason Code"; Rec."Absence Reason Code")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the reason for the absence.';
                }
                field(Hours; Rec.Hours)
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the number of hours the resource is absent.';
                }
            }
        }
    }
}
