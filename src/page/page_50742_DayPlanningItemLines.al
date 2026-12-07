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

                    trigger OnLookup(var Text: Text): Boolean
                    begin
                        exit(LookupExposedItem(Text));
                    end;
                }
                field(Description; Rec.Description)
                {
                }
                field(Quantity; Rec.Quantity)
                {
                }
                field(depth; Rec.Depth)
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
                field(SystemId; Rec.SystemId)
                {
                    Editable = false;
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

    // Offers only items of the categories in "Daily Optimizer Setup"."Item Category Exposed" (same rule as the Item API:
    // a blank setup offers no items). Done on this page only, so native lookups on "Job Planning Line" stay unchanged.
    local procedure LookupExposedItem(var Text: Text): Boolean
    var
        DailyOptimizerSetup: Record "Daily Optimizer Setup";
        Item: Record Item;
    begin
        DailyOptimizerSetup.SetLoadFields("Item Category Exposed");
        if not DailyOptimizerSetup.Get() then
            DailyOptimizerSetup.Init();

        Item.FilterGroup(2);
        if DailyOptimizerSetup."Item Category Exposed" = '' then
            Item.SetRange("No.", '') // no item has a blank No.
        else
            Item.SetFilter("Item Category Code", DailyOptimizerSetup."Item Category Exposed");
        Item.FilterGroup(0);

        if Item.Get(Rec."No.") then; // start on the current item
        if Page.RunModal(Page::"Item List", Item) <> Action::LookupOK then
            exit(false);
        Text := Item."No.";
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
