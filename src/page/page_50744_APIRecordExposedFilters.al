page 50744 "API Record Exposed Filters"
{
    Caption = 'API Record Exposed Filters';
    PageType = List;
    ApplicationArea = All;
    SourceTable = "API Record Exposed Filter Opti";
    DelayedInsert = true;

    layout
    {
        area(Content)
        {
            repeater(Filters)
            {
                field("Field No."; Rec."Field No.")
                {
                    ToolTip = 'Specifies the number of the field to filter on.';
                }
                field("Field Name"; Rec."Field Name")
                {
                    ToolTip = 'Specifies the name of the field.';
                }
                field("Field Caption"; Rec."Field Caption")
                {
                    ToolTip = 'Specifies the caption of the field.';
                }
                field("Field Filter"; Rec."Field Filter")
                {
                    ToolTip = 'Specifies the filter that a record must match to be written to the Update and Delete Log.';
                }
            }
        }
    }

    trigger OnNewRecord(BelowxRec: Boolean)
    begin
        Rec.InitTableID();
    end;
}
