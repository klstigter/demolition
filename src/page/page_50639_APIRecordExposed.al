// API Integeration for Exposing API Pages
page 50639 "API Record Exposed Opti"
{
    PageType = List;
    ApplicationArea = All;
    UsageCategory = Administration;
    SourceTable = "API Record Exposed Opti";

    layout
    {
        area(Content)
        {
            repeater(GroupName)
            {
                field("API Page No."; Rec."API Page No.")
                {
                    ApplicationArea = All;
                }
                field("API Page Name"; Rec."API Page Name")
                {
                    ApplicationArea = All;
                }
                field("Table ID"; Rec."Table ID")
                {
                    ApplicationArea = All;
                }
                field("Table Name"; Rec."Table Name")
                {
                    ApplicationArea = All;
                }
                field("Blob Field Exposed 1"; Rec."Blob Field Exposed 1")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the blob field of the table whose changes are written to the Update and Delete Log.';

                    trigger OnValidate()
                    begin
                        Rec.CalcFields("Blob Field Name 1");
                    end;
                }
                field("Blob Field Name 1"; Rec."Blob Field Name 1")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the name of the selected blob field.';
                }
            }
        }
        area(Factboxes)
        {

        }
    }

    actions
    {
        area(Processing)
        {
            action(ActionName)
            {

                trigger OnAction()
                begin
                end;
            }
        }
    }
}