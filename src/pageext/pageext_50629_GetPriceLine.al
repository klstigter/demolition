pageextension 50629 "Opt. Get Price Line" extends "Get Price Line"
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
