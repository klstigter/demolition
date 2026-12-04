// API Integeration for Exposing API Pages
table 50614 "API Record Exposed Opti"
{
    DataClassification = ToBeClassified;

    fields
    {
        field(1; "API Page No."; Integer)
        {
            DataClassification = ToBeClassified;
            tableRelation = "Page Metadata" where(PageType = const(API));
            blankzero = true;
            NotBlank = true;

            trigger OnValidate()
            var
                PageMetadata: Record "Page Metadata";
            begin
                Rec."Table ID" := 0;
                Rec."Blob Field Exposed 1" := 0;
                if Rec."API Page No." <> 0 then begin
                    if not PageMetadata.Get("API Page No.") then
                        Error('The API page %1 does not exist.', Rec."API Page No.");
                    Rec."Table ID" := PageMetadata.SourceTable;
                end;
            end;
        }
        field(2; "Table ID"; Integer)
        {
            DataClassification = ToBeClassified;
            editable = false;
        }
        field(10; "API Page Name"; Text[100])
        {
            fieldClass = FlowField;
            CalcFormula = Lookup("Page Metadata".Name WHERE(ID = FIELD("API Page No.")));
            Editable = false;
        }
        field(20; "Table Name"; Text[100])
        {
            fieldClass = FlowField;
            CalcFormula = Lookup("Table Metadata".Name WHERE(ID = FIELD("Table ID")));
            Editable = false;
        }
        // Blob content cannot be detected from the API page, so the blob to log is configured here.
        field(30; "Blob Field Exposed 1"; Integer)
        {
            DataClassification = SystemMetadata;
            Caption = 'Blob Field Exposed 1';
            BlankZero = true;
            TableRelation = Field."No." where(TableNo = field("Table ID"), Type = const(BLOB));

            trigger OnLookup()
            var
                Field: Record Field;
                FieldSelection: Codeunit "Field Selection";
            begin
                Rec.TestField("Table ID");
                Field.SetRange(TableNo, Rec."Table ID");
                Field.SetRange(Type, Field.Type::BLOB);
                if FieldSelection.Open(Field) then
                    Rec.Validate("Blob Field Exposed 1", Field."No.");
            end;
        }
        field(31; "Blob Field Name 1"; Text[30])
        {
            Caption = 'Blob Field Name 1';
            FieldClass = FlowField;
            CalcFormula = lookup(Field.FieldName where(TableNo = field("Table ID"), "No." = field("Blob Field Exposed 1")));
            Editable = false;
        }
        field(40; "Filter"; Boolean)
        {
            Caption = 'Filter';
            FieldClass = FlowField;
            CalcFormula = exist("API Record Exposed Filter Opti" where("API Page No." = field("API Page No.")));
            Editable = false;
        }
    }

    keys
    {
        key(Key1; "API Page No.")
        {
            Clustered = true;
        }
    }

    fieldgroups
    {
        // Add changes to field groups here
    }

    var
        myInt: Integer;

    trigger OnInsert()
    begin
    end;

    trigger OnModify()
    begin
    end;

    trigger OnDelete()
    begin
        DeleteFilters("API Page No.");
    end;

    // The filters belong to the old API page (and its table), so they do not move along.
    trigger OnRename()
    begin
        DeleteFilters(xRec."API Page No.");
    end;

    local procedure DeleteFilters(APIPageNo: Integer)
    var
        APIRecordExposedFilter: Record "API Record Exposed Filter Opti";
    begin
        APIRecordExposedFilter.SetRange("API Page No.", APIPageNo);
        APIRecordExposedFilter.DeleteAll();
    end;
}