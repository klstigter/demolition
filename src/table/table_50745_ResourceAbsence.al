table 50745 "Resource Absence"
{
    Caption = 'Resource Absence';
    DataClassification = CustomerContent;
    LookupPageId = "Resource Absence List";
    DrillDownPageId = "Resource Absence List";

    fields
    {
        field(1; "Entry No."; Integer)
        {
            Caption = 'Entry No.';
            DataClassification = SystemMetadata;
            AutoIncrement = true;
        }
        field(2; Date; Date)
        {
            Caption = 'Date';

            trigger OnValidate()
            begin
                // Start/End move along to the new date, keeping their times
                if Date = 0D then begin
                    "Start Datetime" := 0DT;
                    "End Datetime" := 0DT;
                end else begin
                    if "Start Datetime" <> 0DT then
                        "Start Datetime" := CreateDateTime(Date, DT2Time("Start Datetime"));
                    if "End Datetime" <> 0DT then
                        "End Datetime" := CreateDateTime(Date, DT2Time("End Datetime"));
                end;
                UpdateFullOneDay();
            end;
        }
        field(3; "Resource No."; Code[20])
        {
            Caption = 'Resource No.';
            TableRelation = Resource;
        }
        field(4; "Absence Reason Code"; Code[10])
        {
            Caption = 'Absence Reason Code';
            TableRelation = "Cause of Absence";
        }
        field(5; "Start Datetime"; DateTime)
        {
            Caption = 'Start Datetime';

            trigger OnValidate()
            begin
                if (Date = 0D) and ("Start Datetime" <> 0DT) then
                    Date := DT2Date("Start Datetime");
                UpdateFullOneDay();
            end;
        }
        field(6; "End Datetime"; DateTime)
        {
            Caption = 'End Datetime';

            trigger OnValidate()
            begin
                UpdateFullOneDay();
            end;
        }
        field(7; "Full One Day"; Boolean)
        {
            Caption = 'Full One Day';

            trigger OnValidate()
            begin
                if "Full One Day" then begin
                    TestField(Date);
                    "Start Datetime" := CreateDateTime(Date, 000000T);
                    "End Datetime" := CreateDateTime(Date, 235959T);
                end else
                    // only a full day range is cleared, so other times that arrive together with "No" are kept
                    if IsFullDayRange() then begin
                        "Start Datetime" := 0DT;
                        "End Datetime" := 0DT;
                    end;
                CalcHours();
            end;
        }
        field(8; Hours; Decimal)
        {
            Caption = 'Hours';
            DecimalPlaces = 0 : 2;
            BlankZero = true;
            Editable = false;
        }
        field(9; "Existing Capacity"; Decimal)
        {
            Caption = 'Existing Capacity';
            Editable = false;
            FieldClass = FlowField;
            CalcFormula = sum("Res. Capacity Entry".Capacity
                where("Resource No." = field("Resource No."),
                      Date = field(Date)));
            DecimalPlaces = 0 : 5;
            BlankZero = true;
        }
    }

    keys
    {
        key(PK; "Entry No.")
        {
            Clustered = true;
        }
        key(ResourceDate; "Resource No.", Date) { }
    }

    trigger OnInsert()
    begin
        CheckRecord();
    end;

    trigger OnModify()
    begin
        CheckRecord();
    end;

    procedure UpdateFullOneDay()
    begin
        "Full One Day" := IsFullDayRange();
        CalcHours();
    end;

    procedure CalcHours()
    begin
        if ("Start Datetime" = 0DT) or ("End Datetime" = 0DT) then
            Hours := 0
        else
            if "Full One Day" then
                Hours := 24
            else
                Hours := Round(("End Datetime" - "Start Datetime") / 3600000, 0.01);
    end;

    /// <summary>
    /// For callers that only know a number of hours (API): from 07:00, or ending 23:59:59 when that would pass
    /// midnight. 24 hours or more = full day.
    /// </summary>
    procedure SetTimesFromHours(NewHours: Decimal)
    var
        Length: Duration;
    begin
        if (Date <> 0D) and (NewHours >= 24) then begin
            Validate("Full One Day", true);
            exit;
        end;

        "Start Datetime" := 0DT;
        "End Datetime" := 0DT;
        if (Date <> 0D) and (NewHours > 0) then begin
            Length := Round(NewHours * 3600000, 1);
            "Start Datetime" := CreateDateTime(Date, 070000T);
            "End Datetime" := "Start Datetime" + Length;
            if "End Datetime" > CreateDateTime(Date, 235959T) then begin
                "End Datetime" := CreateDateTime(Date, 235959T);
                "Start Datetime" := "End Datetime" - Length;
            end;
        end;
        UpdateFullOneDay();
    end;

    local procedure IsFullDayRange(): Boolean
    begin
        if Date = 0D then
            exit(false);
        exit(("Start Datetime" = CreateDateTime(Date, 000000T)) and ("End Datetime" = CreateDateTime(Date, 235959T)));
    end;

    // Checked on save, not per field, so the order in which Date / Start / End arrive does not matter.
    procedure CheckRecord()
    begin
        TestField("Resource No.");
        TestField("Absence Reason Code");
        TestField(Date);
        TestField("Start Datetime");
        TestField("End Datetime");
        if "Full One Day" then
            exit; // times are set by the system
        if DT2Date("Start Datetime") <> Date then
            FieldError("Start Datetime", StrSubstNo(MustBeOnDateErr, Date));
        if DT2Date("End Datetime") <> Date then
            FieldError("End Datetime", StrSubstNo(MustBeOnDateErr, Date));
        if "End Datetime" <= "Start Datetime" then
            FieldError("End Datetime", MustBeAfterStartErr);
    end;

    var
        MustBeOnDateErr: Label 'must be on %1', Comment = '%1 = absence date';
        MustBeAfterStartErr: Label 'must be after Start Datetime';
}
