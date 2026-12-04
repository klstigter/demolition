// Filters per "API Record Exposed" row: only records that match all of them are written to the Update and Delete Log.
table 50744 "API Record Exposed Filter Opti"
{
    Caption = 'API Record Exposed Filter';
    DataClassification = SystemMetadata;
    LookupPageId = "API Record Exposed Filters";
    DrillDownPageId = "API Record Exposed Filters";

    fields
    {
        field(1; "API Page No."; Integer)
        {
            Caption = 'API Page No.';
            TableRelation = "API Record Exposed Opti"."API Page No.";
            NotBlank = true;
        }
        field(2; "Field No."; Integer)
        {
            Caption = 'Field ID';
            BlankZero = true;
            NotBlank = true;

            trigger OnValidate()
            var
                RecRef: RecordRef;
            begin
                if "Field No." <> xRec."Field No." then
                    "Field Filter" := '';
                InitTableID();
                TestField("Table ID");
                RecRef.Open("Table ID");
                if not IsFilterableField(RecRef, "Field No.") then
                    Error(FieldNotFilterableErr, "Field No.", "Table ID");
                CalcFields("Field Name", "Field Caption");
            end;

            trigger OnLookup()
            var
                Field: Record Field;
                FieldSelection: Codeunit "Field Selection";
            begin
                InitTableID();
                TestField("Table ID");
                Field.SetRange(TableNo, "Table ID");
                Field.SetRange(Class, Field.Class::Normal);
                Field.SetFilter(Type, '<>%1&<>%2&<>%3', Field.Type::BLOB, Field.Type::Media, Field.Type::MediaSet);
                Field.SetFilter(ObsoleteState, '<>%1', Field.ObsoleteState::Removed);
                if FieldSelection.Open(Field) then
                    Validate("Field No.", Field."No.");
            end;
        }
        field(3; "Table ID"; Integer)
        {
            Caption = 'Table ID';
            Editable = false;
        }
        field(10; "Field Name"; Text[30])
        {
            Caption = 'Field Name';
            FieldClass = FlowField;
            CalcFormula = lookup(Field.FieldName where(TableNo = field("Table ID"), "No." = field("Field No.")));
            Editable = false;
        }
        field(11; "Field Caption"; Text[80])
        {
            Caption = 'Field Caption';
            FieldClass = FlowField;
            CalcFormula = lookup(Field."Field Caption" where(TableNo = field("Table ID"), "No." = field("Field No.")));
            Editable = false;
        }
        field(20; "Field Filter"; Text[250])
        {
            Caption = 'Field Filter';
            DataClassification = CustomerContent;

            // An invalid filter must fail here, never while a user saves a record.
            trigger OnValidate()
            var
                RecRef: RecordRef;
                FldRef: FieldRef;
            begin
                if "Field Filter" = '' then
                    exit;
                TestField("Field No.");
                TestField("Table ID");
                RecRef.Open("Table ID");
                if not IsFilterableField(RecRef, "Field No.") then
                    Error(FieldNotFilterableErr, "Field No.", "Table ID");
                FldRef := RecRef.Field("Field No.");
                FldRef.SetFilter("Field Filter");
            end;
        }
    }

    keys
    {
        key(PK; "API Page No.", "Field No.")
        {
            Clustered = true;
        }
    }

    trigger OnInsert()
    begin
        TestField("Field No.");
        InitTableID();
    end;

    var
        FieldNotFilterableErr: Label 'Field %1 of table %2 cannot be filtered. Select an existing normal field that is not a Blob or Media field.', Comment = '%1 = field number, %2 = table number';

    // The table always follows the parent "API Record Exposed" row.
    procedure InitTableID()
    var
        APIRecordExposed: Record "API Record Exposed Opti";
    begin
        if APIRecordExposed.Get("API Page No.") then
            "Table ID" := APIRecordExposed."Table ID";
    end;

    procedure IsFilterableField(RecRef: RecordRef; FieldNo: Integer): Boolean
    var
        FldRef: FieldRef;
    begin
        if not RecRef.FieldExist(FieldNo) then
            exit(false);
        FldRef := RecRef.Field(FieldNo);
        exit(FldRef.Active() and (FldRef.Class() = FieldClass::Normal) and
            not (FldRef.Type() in [FieldType::Blob, FieldType::Media, FieldType::MediaSet]));
    end;
}
