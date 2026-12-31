tableextension 50625 "Opt. Price Worksheet Line" extends "Price Worksheet Line"
{
    fields
    {
        // Same id and type on Price List Line and Price Worksheet Line: BC copies them with TransferFields
        field(50600; Depth; Decimal)
        {
            Caption = 'Depth';
            DataClassification = CustomerContent;
            DecimalPlaces = 0 : 2;
            MinValue = 0;
        }
    }
}
