page 50673 "CapacityApi Opt"
{
    PageType = API;
    Caption = 'Capacity API Optimization';
    APIPublisher = 'BC365Optimizer';
    APIGroup = 'Planning';
    APIVersion = 'v1.0';
    EntityName = 'Capacity';
    EntitySetName = 'Capacities';
    SourceTable = "Res. Capacity Entry";
    SourceTableTemporary = true;
    DelayedInsert = true;
    ODataKeyFields = SystemId;

    layout
    {
        area(Content)
        {
            repeater(GroupName)
            {
                field(maxSystemId; Rec.SystemId)
                {
                    Caption = 'System Id';
                    trigger OnValidate()
                    begin
                        SentFields.Add('maxSystemId');
                    end;
                }
                field(maxEntryNo; Rec."Entry No.")
                {
                    Caption = 'Entry No.';
                    trigger OnValidate()
                    begin
                        SentFields.Add('maxEntryNo');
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
                field(resourceNo; Rec."Resource No.")
                {
                    Caption = 'Resource No.';
                    trigger OnValidate()
                    begin
                        SentFields.Add('resourceNo');
                    end;
                }
                field(duplicateId; Rec."Duplicate Id")
                {
                    Caption = 'Duplicate Id';
                    trigger OnValidate()
                    begin
                        SentFields.Add('duplicateId');
                    end;
                }
                field(capacity; Rec.Capacity)
                {
                    Caption = 'Capacity';
                    trigger OnValidate()
                    begin
                        SentFields.Add('capacity');
                    end;
                }
                field(startTime; Rec."Start Time")
                {
                    Caption = 'Start Time';
                    trigger OnValidate()
                    begin
                        SentFields.Add('startTime');
                    end;
                }
                field(endTime; Rec."End Time")
                {
                    Caption = 'End Time';
                    trigger OnValidate()
                    begin
                        SentFields.Add('endTime');
                    end;
                }
                field(maxSystemCreatedAt; Rec.SystemCreatedAt)
                {
                    Caption = 'Created At';
                    trigger OnValidate()
                    begin
                        SentFields.Add('maxSystemCreatedAt');
                    end;
                }
                field(maxSystemModifiedAt; Rec.SystemModifiedAt)
                {
                    Caption = 'Modified At';
                    trigger OnValidate()
                    begin
                        SentFields.Add('maxSystemModifiedAt');
                    end;
                }
            }
        }
    }

    trigger OnOpenPage()
    var
        Capacity: Record "Res. Capacity Entry";
        CapacityPerDayPerResource: Query "Capacity Per Day Per Resource";
    begin
        if Rec.GetFilter(Date) <> '' then
            CapacityPerDayPerResource.SetFilter(Date_Filter, Rec.GetFilter(Date));
        if Rec.GetFilter("Resource No.") <> '' then
            CapacityPerDayPerResource.SetFilter(Resource_No__Filter, Rec.GetFilter("Resource No."));
        CapacityPerDayPerResource.Open();
        while CapacityPerDayPerResource.Read() do begin
            Capacity.Get(CapacityPerDayPerResource.Entry_No);
            Rec.SystemId := Capacity.SystemId;
            Rec.SystemCreatedAt := Capacity.SystemCreatedAt;
            Rec.SystemModifiedAt := Capacity.SystemModifiedAt;
            Rec."Entry No." := CapacityPerDayPerResource.Entry_No;
            Rec.Date := CapacityPerDayPerResource.Date;
            Rec."Resource No." := CapacityPerDayPerResource.Resource_No_;
            Rec."Duplicate Id" := CapacityPerDayPerResource.Duplicate_Id;
            Rec.Capacity := CapacityPerDayPerResource.Capacity;
            Rec."Start Time" := Capacity."Start Time";
            Rec."End Time" := Capacity."End Time";
            Rec.Insert();
        end;
        CapacityPerDayPerResource.Close();
    end;

    trigger OnInsertRecord(BelowxRec: Boolean): Boolean
    var
        IncomingRequestLogger: Codeunit "Incoming Request Logger";
    begin
        IncomingRequestLogger.LogRecordWithMap('POST', Page::"CapacityApi Opt", 'Capacities', Rec, GetPayloadFieldMap(), SentFields);
        Clear(SentFields);
        IncomingRequestLogger.MarkCompleted(Page::"CapacityApi Opt", 'POST');
        exit(true);
    end;

    trigger OnModifyRecord(): Boolean
    var
        IncomingRequestLogger: Codeunit "Incoming Request Logger";
    begin
        // AL cannot tell PATCH from PUT; both are logged as PATCH/PUT.
        IncomingRequestLogger.LogRecordWithMap('PATCH/PUT', Page::"CapacityApi Opt", 'Capacities', Rec, GetPayloadFieldMap(), SentFields);
        Clear(SentFields);
        IncomingRequestLogger.MarkCompleted(Page::"CapacityApi Opt", 'PATCH/PUT');
        exit(true);
    end;

    trigger OnDeleteRecord(): Boolean
    var
        IncomingRequestLogger: Codeunit "Incoming Request Logger";
    begin
        IncomingRequestLogger.LogRecordWithMap('DELETE', Page::"CapacityApi Opt", 'Capacities', Rec, GetPayloadFieldMap(), SentFields);
        Clear(SentFields);
        IncomingRequestLogger.MarkCompleted(Page::"CapacityApi Opt", 'DELETE');
        exit(true);
    end;

    var
        SentFields: List of [Text];

    procedure GetPayloadFieldMap() FieldMap: Dictionary of [Text, Text]
    begin
        FieldMap.Add('SystemId', 'maxSystemId');
        FieldMap.Add('Entry No.', 'maxEntryNo');
        FieldMap.Add('Date', 'date');
        FieldMap.Add('Resource No.', 'resourceNo');
        FieldMap.Add('Duplicate Id', 'duplicateId');
        FieldMap.Add('Capacity', 'capacity');
        FieldMap.Add('Start Time', 'startTime');
        FieldMap.Add('End Time', 'endTime');
        FieldMap.Add('SystemCreatedAt', 'maxSystemCreatedAt');
        FieldMap.Add('SystemModifiedAt', 'maxSystemModifiedAt');
    end;
}
