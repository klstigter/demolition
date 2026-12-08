page 50700 "RegisterAbsenceApi Opt"
{
    PageType = API;
    Caption = 'Register Absence API Optimization';
    APIPublisher = 'BC365Optimizer';
    APIGroup = 'Planning';
    APIVersion = 'v1.0';
    EntityName = 'RegisterAbsence';
    EntitySetName = 'RegisterAbsences';
    SourceTable = "Resource Absence";
    DelayedInsert = true;
    ODataKeyFields = SystemId;

    layout
    {
        area(Content)
        {
            repeater(GroupName)
            {
                field(systemId; Rec.SystemId)
                {
                    Caption = 'System Id';
                    trigger OnValidate()
                    begin
                        SentFields.Add('systemId');
                    end;
                }
                field(lineNo_; Rec."Entry No.")
                {
                    Caption = 'Line No.';
                    trigger OnValidate()
                    begin
                        SentFields.Add('lineNo_');
                    end;
                }
                field(resourceNo_; Rec."Resource No.")
                {
                    Caption = 'Resource No.';
                    trigger OnValidate()
                    begin
                        SentFields.Add('resourceNo_');
                    end;
                }
                field(date; Rec.Date)
                {
                    Caption = 'Date';
                    trigger OnValidate()
                    begin
                        SentFields.Add('date');
                    end;
                }
                field(absenceReasonCode; Rec."Absence Reason Code")
                {
                    Caption = 'Absence Reason Code';
                    trigger OnValidate()
                    begin
                        SentFields.Add('absenceReasonCode');
                    end;
                }
                field(startDatetime; Rec."Start Datetime")
                {
                    Caption = 'Start Datetime';
                    trigger OnValidate()
                    begin
                        SentFields.Add('startDatetime');
                    end;
                }
                field(endDatetime; Rec."End Datetime")
                {
                    Caption = 'End Datetime';
                    trigger OnValidate()
                    begin
                        SentFields.Add('endDatetime');
                    end;
                }
                // Page variables for fullOneDay / hours: applied on insert/modify, after all other properties,
                // so the order of the properties in the request does not matter.
                field(fullOneDay; FullOneDayValue)
                {
                    Caption = 'Full One Day';
                    trigger OnValidate()
                    begin
                        SentFields.Add('fullOneDay');
                        SentFullOneDay := FullOneDayValue;
                    end;
                }
                field(hours; HoursValue)
                {
                    Caption = 'Hours';
                    DecimalPlaces = 0 : 2;
                    trigger OnValidate()
                    begin
                        SentFields.Add('hours');
                        SentHours := HoursValue;
                    end;
                }
                field(existingCapacity; Rec."Existing Capacity")
                {
                    Caption = 'Existing Capacity';
                    trigger OnValidate()
                    begin
                        SentFields.Add('existingCapacity');
                    end;
                }
            }
        }
    }

    trigger OnAfterGetRecord()
    begin
        SetPageValues();
    end;

    trigger OnNewRecord(BelowxRec: Boolean)
    begin
        Rec."Entry No." := -1; // the API framework rejects a zero key before OnInsertRecord; replaced there when still untouched
        SetPageValues();
    end;

    trigger OnModifyRecord(): Boolean
    var
        IncomingRequestLogger: Codeunit "Incoming Request Logger";
    begin
        // AL cannot tell PATCH from PUT; both are logged as PATCH/PUT.
        CopySentValuesToRec();
        IncomingRequestLogger.LogRecordWithMap('PATCH/PUT', Page::"RegisterAbsenceApi Opt", 'RegisterAbsences', Rec, GetPayloadFieldMap(), SentFields);
        ApplySentValues();
        Rec.CheckRecord(); // before MarkCompleted, so a rejected request stays 'Received' in the log
        IncomingRequestLogger.MarkCompleted(Page::"RegisterAbsenceApi Opt", 'PATCH/PUT');
        exit(true);
    end;

    trigger OnDeleteRecord(): Boolean
    var
        IncomingRequestLogger: Codeunit "Incoming Request Logger";
    begin
        IncomingRequestLogger.LogRecordWithMap('DELETE', Page::"RegisterAbsenceApi Opt", 'RegisterAbsences', Rec, GetPayloadFieldMap(), SentFields);
        Clear(SentFields);
        IncomingRequestLogger.MarkCompleted(Page::"RegisterAbsenceApi Opt", 'DELETE');
        exit(true);
    end;

    trigger OnInsertRecord(BelowxRec: Boolean): Boolean
    var
        IncomingRequestLogger: Codeunit "Incoming Request Logger";
    begin
        CopySentValuesToRec();
        IncomingRequestLogger.LogRecordWithMap('POST', Page::"RegisterAbsenceApi Opt", 'RegisterAbsences', Rec, GetPayloadFieldMap(), SentFields);
        if Rec."Entry No." = -1 then
            Rec."Entry No." := 0; // AutoIncrement
        ApplySentValues();
        Rec.CheckRecord(); // before MarkCompleted, so a rejected request stays 'Received' in the log
        IncomingRequestLogger.MarkCompleted(Page::"RegisterAbsenceApi Opt", 'POST');
        exit(true);
    end;

    // so the log holds the values as sent
    local procedure CopySentValuesToRec()
    begin
        if SentFields.Contains('fullOneDay') then
            Rec."Full One Day" := SentFullOneDay;
        if SentFields.Contains('hours') then
            Rec.Hours := SentHours;
    end;

    // fullOneDay / start / end win over hours; a request with only hours (older integrations) gets times from the hours.
    local procedure ApplySentValues()
    var
        TimesSent: Boolean;
    begin
        TimesSent := SentFields.Contains('startDatetime') or SentFields.Contains('endDatetime');
        case true of
            SentFields.Contains('fullOneDay'):
                if SentFullOneDay or not TimesSent then
                    Rec.Validate("Full One Day", SentFullOneDay)
                else
                    Rec.UpdateFullOneDay();
            SentFields.Contains('hours') and not TimesSent:
                Rec.SetTimesFromHours(SentHours);
        end;
        Rec.CalcHours();
        SetPageValues();
        Clear(SentFields);
    end;

    local procedure SetPageValues()
    begin
        FullOneDayValue := Rec."Full One Day";
        HoursValue := Rec.Hours;
    end;

    var
        SentFields: List of [Text];
        FullOneDayValue: Boolean;
        SentFullOneDay: Boolean;
        HoursValue: Decimal;
        SentHours: Decimal;

    procedure GetPayloadFieldMap() FieldMap: Dictionary of [Text, Text]
    begin
        FieldMap.Add('SystemId', 'systemId');
        FieldMap.Add('Entry No.', 'lineNo_');
        FieldMap.Add('Resource No.', 'resourceNo_');
        FieldMap.Add('Date', 'date');
        FieldMap.Add('Absence Reason Code', 'absenceReasonCode');
        FieldMap.Add('Start Datetime', 'startDatetime');
        FieldMap.Add('End Datetime', 'endDatetime');
        FieldMap.Add('Full One Day', 'fullOneDay');
        FieldMap.Add('Hours', 'hours');
        FieldMap.Add('Existing Capacity', 'existingCapacity');
    end;
}
