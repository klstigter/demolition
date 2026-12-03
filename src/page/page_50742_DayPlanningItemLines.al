page 50742 "Day Planning Item Lines Opt."
{
    PageType = ListPart;
    ApplicationArea = All;
    SourceTable = "Job Planning Line";
    SourceTableView = where(Type = const(Item));
    Caption = 'Project Planning Lines (Item Only)';
    DelayedInsert = true;

    layout
    {
        area(Content)
        {
            repeater(Lines)
            {
                field("Line Type"; Rec."Line Type")
                {
                }
                field("Planning Date"; Rec."Planning Date")
                {
                }
                field("Document No."; Rec."Document No.")
                {
                }
                field("No."; Rec."No.")
                {
                    ShowMandatory = true;
                }
                field(Description; Rec.Description)
                {
                }
                field("Variant Code"; Rec."Variant Code")
                {
                    Visible = false;
                }
                field("Location Code"; Rec."Location Code")
                {
                }
                field(Quantity; Rec.Quantity)
                {
                }
                field("Unit of Measure Code"; Rec."Unit of Measure Code")
                {
                }
                field("Unit Cost"; Rec."Unit Cost")
                {
                }
                field("Unit Price"; Rec."Unit Price")
                {
                }
                field("Line Amount"; Rec."Line Amount")
                {
                }
                field("Job Ledger Entry No."; Rec."Job Ledger Entry No.")
                {
                    Editable = false;
                    BlankZero = true;
                }
            }
        }
    }

    trigger OnNewRecord(BelowxRec: Boolean)
    var
        DayPlanning: Record "Day Planning";
    begin
        // SetUpNewLine needs the project: take the linked values from the SubPageLink filters if not filled yet.
        Rec.FilterGroup(4);
        if (Rec."Job No." = '') and (Rec.GetFilter("Job No.") <> '') then
            Rec."Job No." := Rec.GetRangeMin("Job No.");
        if (Rec."Job Task No." = '') and (Rec.GetFilter("Job Task No.") <> '') then
            Rec."Job Task No." := Rec.GetRangeMin("Job Task No.");
        if (Rec."Day Planning Line No." = 0) and (Rec.GetFilter("Day Planning Line No.") <> '') then
            Rec."Day Planning Line No." := Rec.GetRangeMin("Day Planning Line No.");
        Rec.FilterGroup(0);
        if Rec."Job No." = '' then
            exit;

        Rec.SetUpNewLine(xRec);
        Rec.Type := Rec.Type::Item;
        // Planned items are Budget lines: posting creates the billable line itself.
        Rec.Validate("Line Type", Rec."Line Type"::Budget);
        Rec."Line No." := GetNextLineNo();
        if DayPlanning.Get(Rec."Job No.", Rec."Job Task No.", Rec."Day Planning Line No.") then
            if DayPlanning."Plan Date" <> 0D then
                Rec.Validate("Planning Date", DayPlanning."Plan Date");
    end;

    trigger OnInsertRecord(BelowxRec: Boolean): Boolean
    var
        ExistingLine: Record "Job Planning Line";
    begin
        Rec.TestField("Day Planning Line No.");
        // The line number may have been taken since the new line was opened.
        if ExistingLine.Get(Rec."Job No.", Rec."Job Task No.", Rec."Line No.") then
            Rec."Line No." := GetNextLineNo();
        exit(true);
    end;

    // The part only shows the item lines of one Day Planning, so AutoSplitKey cannot be used:
    // the next number must be taken from all lines of the project task.
    local procedure GetNextLineNo(): Integer
    var
        JobPlanningLine: Record "Job Planning Line";
    begin
        JobPlanningLine.SetRange("Job No.", Rec."Job No.");
        JobPlanningLine.SetRange("Job Task No.", Rec."Job Task No.");
        if JobPlanningLine.FindLast() then
            exit(JobPlanningLine."Line No." + 10000);
        exit(10000);
    end;
}
