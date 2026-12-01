table 50705 "Incoming Request Log Entry"
{
    Caption = 'Incoming Request Log Entry';
    DataClassification = CustomerContent;

    fields
    {
        field(1; "Entry No."; Integer)
        {
            Caption = 'Entry No.';
            DataClassification = SystemMetadata;
            AutoIncrement = true;
        }
        field(2; "Request DateTime"; DateTime)
        {
            Caption = 'Request DateTime';
            DataClassification = SystemMetadata;
        }
        field(3; "User ID"; Code[50])
        {
            Caption = 'User ID';
            DataClassification = EndUserIdentifiableInformation;
        }
        field(4; Method; Text[10])
        {
            Caption = 'Method';
            DataClassification = SystemMetadata;
        }
        field(5; "API Page ID"; Integer)
        {
            Caption = 'API Page ID';
            DataClassification = SystemMetadata;
        }
        field(6; "API Page Name"; Text[100])
        {
            Caption = 'API Page Name';
            DataClassification = SystemMetadata;
        }
        field(7; "Record Key"; Text[250])
        {
            Caption = 'Record Key';
            DataClassification = CustomerContent;
        }
        field(9; Payload; Blob)
        {
            Caption = 'Payload';
            DataClassification = CustomerContent;
        }
        field(10; "Request ID"; Guid)
        {
            Caption = 'Request ID';
            DataClassification = SystemMetadata;
        }
    }

    keys
    {
        // The FIRST key is the primary key in AL: keep "Entry No." first.
        key(PK; "Entry No.")
        {
            Clustered = true;
        }
        key(RequestID; "Request ID")
        {
        }
        key(RequestDateTime; "Request DateTime")
        {
        }
        key(APIPage; "API Page ID", "Request DateTime")
        {
        }
    }

    procedure GetPayloadText(): Text
    var
        InStr: InStream;
        PayloadText: Text;
    begin
        Rec.CalcFields(Payload);
        if not Rec.Payload.HasValue() then
            exit('');
        Rec.Payload.CreateInStream(InStr, TextEncoding::UTF8);
        InStr.ReadText(PayloadText);
        exit(PayloadText);
    end;
}
