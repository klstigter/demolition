tableextension 50622 "Job Planning Line Opt." extends "Job Planning Line"
{
    fields
    {
        field(50600; "Day Planning Line No."; Integer)
        {
            DataClassification = CustomerContent;
            Caption = 'Day Planning Line No.';
            BlankZero = true;
            TableRelation = "Day Planning"."Day Line No." where("Job No." = field("Job No."), "Job Task No." = field("Job Task No."));
        }
        field(50601; Depth; Decimal)
        {
            DataClassification = CustomerContent;
            Caption = 'Depth';
            DecimalPlaces = 0 : 2;
        }
    }
}
