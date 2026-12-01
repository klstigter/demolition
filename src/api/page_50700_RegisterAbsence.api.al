page 50700 "RegisterAbsenceApi Opt"
{
    PageType = API;
    Caption = 'Register Absence API Optimization';
    APIPublisher = 'BC365Optimizer';
    APIGroup = 'Planning';
    APIVersion = 'v1.0';
    EntityName = 'RegisterAbsence';
    EntitySetName = 'RegisterAbsences';
    SourceTable = "Register Absence";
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
                field(lineNo_; Rec."Line No.")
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
                field(hours; Rec.Hours)
                {
                    Caption = 'Hours';
                    trigger OnValidate()
                    begin
                        SentFields.Add('hours');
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

    trigger OnNewRecord(BelowxRec: Boolean)
    begin
        Rec."Line No." := -1; // the API framework rejects a zero key before OnInsertRecord; replaced there when still untouched
    end;

    trigger OnModifyRecord(): Boolean
    var
        IncomingRequestLogger: Codeunit "Incoming Request Logger";
    begin
        // AL cannot tell PATCH from PUT; both are logged as PATCH/PUT.
        IncomingRequestLogger.LogRecordWithMap('PATCH/PUT', Page::"RegisterAbsenceApi Opt", 'RegisterAbsences', Rec, GetPayloadFieldMap(), SentFields);
        Clear(SentFields);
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
        APIKeyMgt: Codeunit "API Key Mgt Opt.";
    begin
        IncomingRequestLogger.LogRecordWithMap('POST', Page::"RegisterAbsenceApi Opt", 'RegisterAbsences', Rec, GetPayloadFieldMap(), SentFields);
        Clear(SentFields);
        if Rec."Line No." = -1 then
            Rec."Line No." := APIKeyMgt.GetNextAbsenceLineNo();
        IncomingRequestLogger.MarkCompleted(Page::"RegisterAbsenceApi Opt", 'POST');
        exit(true);
    end;

    var
        SentFields: List of [Text];

    procedure GetPayloadFieldMap() FieldMap: Dictionary of [Text, Text]
    begin
        FieldMap.Add('SystemId', 'systemId');
        FieldMap.Add('Line No.', 'lineNo_');
        FieldMap.Add('Resource No.', 'resourceNo_');
        FieldMap.Add('Date', 'date');
        FieldMap.Add('Absence Reason Code', 'absenceReasonCode');
        FieldMap.Add('Hours', 'hours');
        FieldMap.Add('Existing Capacity', 'existingCapacity');
    end;
}
