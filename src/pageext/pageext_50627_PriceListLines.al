pageextension 50627 "Opt. Price List Lines" extends "Price List Lines"
{
    layout
    {
        addbefore("Minimum Quantity")
        {
            field(Depth; Rec.Depth)
            {
                ApplicationArea = All;
                ToolTip = 'Specifies the exact depth for which this price applies. Leave 0 for a normal price line.';
            }
        }
    }
}
