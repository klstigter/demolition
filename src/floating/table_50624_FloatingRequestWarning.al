/// <summary>Temporary result list of the floating request checks (warnings and errors).</summary>
table 50624 "Floating Request Warning"
{
    Caption = 'Floating Request Warning';
    TableType = Temporary;
    DataClassification = SystemMetadata;

    fields
    {
        field(1; "Entry No."; Integer)
        {
            Caption = 'Entry No.';
        }
        field(2; "Floating Request Entry No."; Integer)
        {
            Caption = 'Floating Request Entry No.';
        }
        field(3; "Job No."; Code[20])
        {
            Caption = 'Job No.';
        }
        field(4; "Job Task No."; Code[20])
        {
            Caption = 'Job Task No.';
        }
        field(5; Severity; Option)
        {
            Caption = 'Severity';
            OptionMembers = Warning,Error;
            OptionCaption = 'Warning,Error';
        }
        field(6; "Code"; Code[20])
        {
            Caption = 'Code';
        }
        field(7; Message; Text[250])
        {
            Caption = 'Message';
        }
    }

    keys
    {
        key(PK; "Entry No.")
        {
            Clustered = true;
        }
    }
}
