pageextension 50626 "Skill Codes Opt." extends "Skill Codes"
{
    layout
    {
        addafter(Description)
        {
            field(CapacityHours; CapacityHours)
            {
                ApplicationArea = All;
                Caption = 'Capacity';
                ToolTip = 'Specifies the total capacity of the resources that hold this skill within the date filter.';
                DecimalPlaces = 0 : 2;
                BlankZero = true;
                Editable = false;

                trigger OnAssistEdit()
                begin
                    Rec.DrillDownCapacity();
                end;
            }
            field("Assigned Hours"; Rec."Assigned Hours")
            {
                ApplicationArea = All;
                ToolTip = 'Specifies the Day Planning hours assigned with this skill within the date filter.';
            }
            field("Invoice Resource No."; Rec."Invoice Resource No.")
            {
                ApplicationArea = All;
                ToolTip = 'Specifies the resource that should be used when invoicing usage recorded under this skill.';
            }
            field("Bar Color"; Rec."Bar Color")
            {
                ApplicationArea = All;
                ToolTip = 'Specifies the color of the bar that is used to represent this skill in the Bar chart.';

                trigger OnAssistEdit()
                var
                    ColorPickerPage: Page "Color Picker Lookup";
                begin
                    ColorPickerPage.SetInitialColor(Rec."Bar Color");
                    if ColorPickerPage.RunModal() = Action::OK then begin
                        Rec."Bar Color" := ColorPickerPage.GetSelectedColor();
                        Rec.Modify(true);
                        CurrPage.Update(false);
                    end;
                end;
            }
            field("Font Color"; Rec."Font Color")
            {
                ApplicationArea = All;
                ToolTip = 'Specifies the color of the font that is used to represent this skill in the Bar chart.';

                trigger OnAssistEdit()
                var
                    ColorPickerPage: Page "Color Picker Lookup";
                begin
                    ColorPickerPage.SetInitialColor(Rec."Font Color");
                    if ColorPickerPage.RunModal() = Action::OK then begin
                        Rec."Font Color" := ColorPickerPage.GetSelectedColor();
                        Rec.Modify(true);
                        CurrPage.Update(false);
                    end;
                end;
            }
            field("Border Color"; Rec."Border Color")
            {
                ApplicationArea = All;
                ToolTip = 'Specifies the color of the border that is used to represent this skill in the Bar chart.';

                trigger OnAssistEdit()
                var
                    ColorPickerPage: Page "Color Picker Lookup";
                begin
                    ColorPickerPage.SetInitialColor(Rec."Border Color");
                    if ColorPickerPage.RunModal() = Action::OK then begin
                        Rec."Border Color" := ColorPickerPage.GetSelectedColor();
                        Rec.Modify(true);
                        CurrPage.Update(false);
                    end;
                end;
            }

        }
        addfirst(FactBoxes)
        {
            part(SkillColorsPart; "Skill Colors Part")
            {
                ApplicationArea = All;
                Caption = 'Skill Colors';
                SubPageLink = Code = field(Code);
            }
            part(SkillResourcesPart; "Skill Resources Part")
            {
                ApplicationArea = All;
                Caption = 'Resources';
                SubPageLink = "Skill Code" = field(Code), Type = const(Resource);
            }
        }
    }

    trigger OnAfterGetRecord()
    begin
        CapacityHours := Rec.GetCapacity();
    end;

    var
        CapacityHours: Decimal;
}
