page 50737 "ItemApi Opt"
{
    PageType = API;
    Caption = 'Item API';
    APIPublisher = 'BC365Optimizer';
    APIGroup = 'Planning';
    APIVersion = 'v1.0';
    EntityName = 'item';
    EntitySetName = 'items';
    SourceTable = Item;
    ODataKeyFields = SystemId;
    Editable = false;
    InsertAllowed = false;
    ModifyAllowed = false;
    DeleteAllowed = false;

    layout
    {
        area(Content)
        {
            repeater(GroupName)
            {
                field(id; Rec.SystemId)
                {
                    Caption = 'Id';
                }
                field(number; Rec."No.")
                {
                    Caption = 'No.';
                }
                field(description; Rec.Description)
                {
                    Caption = 'Description';
                }
            }
        }
    }

    trigger OnOpenPage()
    var
        DailyOptimizerSetup: Record "Daily Optimizer Setup";
    begin
        if not DailyOptimizerSetup.Get() then
            Clear(DailyOptimizerSetup);

        Rec.FilterGroup(2);
        if DailyOptimizerSetup."Item Category Exposed" = '' then
            Rec.SetRange("No.", '') // blank setup: no item has a blank No., so nothing is returned
        else
            Rec.SetFilter("Item Category Code",DailyOptimizerSetup."Item Category Exposed");
        Rec.FilterGroup(0);
    end;
}
