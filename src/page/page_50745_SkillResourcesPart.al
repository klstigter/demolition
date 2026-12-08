page 50745 "Skill Resources Part"
{
    PageType = ListPart;
    SourceTable = "Resource Skill";
    Caption = 'Resources';
    Editable = false;

    layout
    {
        area(Content)
        {
            repeater(Resources)
            {
                field("No."; Rec."No.")
                {
                    ApplicationArea = All;
                    Caption = 'Resource No.';
                    ToolTip = 'Specifies the resource that has the skill.';

                    trigger OnDrillDown()
                    begin
                        Resource.SetRange("No.", Rec."No.");
                        Page.Run(Page::"Resource Card", Resource);
                    end;
                }
                field(ResourceName; Resource.Name)
                {
                    ApplicationArea = All;
                    Caption = 'Name';
                    ToolTip = 'Specifies the name of the resource.';
                }
                field(ResourceGroupNo; Resource."Resource Group No.")
                {
                    ApplicationArea = All;
                    Caption = 'Group';
                    ToolTip = 'Specifies the resource group of the resource.';
                }
            }
        }
    }

    trigger OnAfterGetRecord()
    begin
        Resource.Reset();
        if not Resource.Get(Rec."No.") then
            Clear(Resource);
    end;

    var
        Resource: Record Resource;
}
