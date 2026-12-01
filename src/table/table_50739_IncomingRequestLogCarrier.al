table 50739 "Incoming Request Log Carrier"
{
    // Transport-only table: it is NEVER inserted. A record variable of this table is filled in the request session
    // and handed to StartSession (codeunit 50739); only the field values of the record cross the session boundary
    // (verified on NL_Test: Blob fields do NOT transfer, plain Text fields do), so the JSON payload is carried as
    // 8 x Text[2048] chunks (16 KB) and re-assembled into the Payload blob of the log row in the new session.
    Caption = 'Incoming Request Log Carrier';
    DataClassification = CustomerContent;
    Access = Internal;

    fields
    {
        field(1; "Entry No."; Integer)
        {
            Caption = 'Entry No.';
            DataClassification = SystemMetadata;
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
        field(7; "Request ID"; Guid)
        {
            Caption = 'Request ID';
            DataClassification = SystemMetadata;
        }
        field(8; "Log ID"; Guid)
        {
            Caption = 'Log ID';
            DataClassification = SystemMetadata;
        }
        field(9; "Success HTTP Code"; Integer)
        {
            Caption = 'Success HTTP Code';
            DataClassification = SystemMetadata;
        }
        field(10; "Error Text"; Text[2048])
        {
            Caption = 'Error Text';
            DataClassification = CustomerContent;
        }
        // 0 = insert the log row, 1 = mark the row Completed, 2 = store the error text on the row
        field(19; Operation; Integer)
        {
            Caption = 'Operation';
            DataClassification = SystemMetadata;
        }
        field(11; "Payload Chunk 1"; Text[2048])
        {
            Caption = 'Payload Chunk 1';
            DataClassification = CustomerContent;
        }
        field(12; "Payload Chunk 2"; Text[2048])
        {
            Caption = 'Payload Chunk 2';
            DataClassification = CustomerContent;
        }
        field(13; "Payload Chunk 3"; Text[2048])
        {
            Caption = 'Payload Chunk 3';
            DataClassification = CustomerContent;
        }
        field(14; "Payload Chunk 4"; Text[2048])
        {
            Caption = 'Payload Chunk 4';
            DataClassification = CustomerContent;
        }
        field(15; "Payload Chunk 5"; Text[2048])
        {
            Caption = 'Payload Chunk 5';
            DataClassification = CustomerContent;
        }
        field(16; "Payload Chunk 6"; Text[2048])
        {
            Caption = 'Payload Chunk 6';
            DataClassification = CustomerContent;
        }
        field(17; "Payload Chunk 7"; Text[2048])
        {
            Caption = 'Payload Chunk 7';
            DataClassification = CustomerContent;
        }
        field(18; "Payload Chunk 8"; Text[2048])
        {
            Caption = 'Payload Chunk 8';
            DataClassification = CustomerContent;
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
