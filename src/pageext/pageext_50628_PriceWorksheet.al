pageextension 50628 "Opt. Price Worksheet" extends "Price Worksheet"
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
