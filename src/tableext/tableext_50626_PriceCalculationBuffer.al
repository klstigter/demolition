tableextension 50626 "Opt. Price Calc. Buffer" extends "Price Calculation Buffer"
{
    fields
    {
        field(50600; Depth; Decimal)
        {
            Caption = 'Depth';
            DataClassification = CustomerContent;
            DecimalPlaces = 0 : 2;
        }
    }
}
