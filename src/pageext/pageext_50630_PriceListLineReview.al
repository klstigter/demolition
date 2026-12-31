pageextension 50630 "Opt. Price List Line Review" extends "Price List Line Review"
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
