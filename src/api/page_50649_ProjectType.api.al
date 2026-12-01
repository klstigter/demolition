page 50649 ApiProjectTypeOpt
{
    PageType = API;
    Caption = 'Project Type API Optimization';
    APIPublisher = 'BC365Optimizer';
    APIGroup = 'Planning';
    APIVersion = 'v1.0';
    EntityName = 'projectType';
    EntitySetName = 'projectTypes';
    SourceTable = "Project Type Opt.";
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
                field(code; Rec."Code")
                {
                    Caption = 'Code';
                    trigger OnValidate()
                    begin
                        SentFields.Add('code');
                    end;
                }
                field(description; Rec.Description)
                {
                    Caption = 'Description';
                    trigger OnValidate()
                    begin
                        SentFields.Add('description');
                    end;
                }
                field(systemCreatedAt; Rec.SystemCreatedAt)
                {
                    Caption = 'Created At';
                    trigger OnValidate()
                    begin
                        SentFields.Add('systemCreatedAt');
                    end;
                }
                field(systemModifiedAt; Rec.SystemModifiedAt)
                {
                    Caption = 'Modified At';
                    trigger OnValidate()
                    begin
                        SentFields.Add('systemModifiedAt');
                    end;
                }
            }
        }
    }

    trigger OnInsertRecord(BelowxRec: Boolean): Boolean
    var
        IncomingRequestLogger: Codeunit "Incoming Request Logger";
    begin
        IncomingRequestLogger.LogRecordWithMap('POST', Page::"ApiProjectTypeOpt", 'projectTypes', Rec, GetPayloadFieldMap(), SentFields);
        Clear(SentFields);
        IncomingRequestLogger.MarkCompleted(Page::"ApiProjectTypeOpt", 'POST');
        exit(true);
    end;

    trigger OnModifyRecord(): Boolean
    var
        IncomingRequestLogger: Codeunit "Incoming Request Logger";
    begin
        // AL cannot tell PATCH from PUT; both are logged as PATCH/PUT.
        IncomingRequestLogger.LogRecordWithMap('PATCH/PUT', Page::"ApiProjectTypeOpt", 'projectTypes', Rec, GetPayloadFieldMap(), SentFields);
        Clear(SentFields);
        IncomingRequestLogger.MarkCompleted(Page::"ApiProjectTypeOpt", 'PATCH/PUT');
        exit(true);
    end;

    trigger OnDeleteRecord(): Boolean
    var
        IncomingRequestLogger: Codeunit "Incoming Request Logger";
    begin
        IncomingRequestLogger.LogRecordWithMap('DELETE', Page::"ApiProjectTypeOpt", 'projectTypes', Rec, GetPayloadFieldMap(), SentFields);
        Clear(SentFields);
        IncomingRequestLogger.MarkCompleted(Page::"ApiProjectTypeOpt", 'DELETE');
        exit(true);
    end;

    var
        SentFields: List of [Text];

    procedure GetPayloadFieldMap() FieldMap: Dictionary of [Text, Text]
    begin
        FieldMap.Add('SystemId', 'systemId');
        FieldMap.Add('Code', 'code');
        FieldMap.Add('Description', 'description');
        FieldMap.Add('SystemCreatedAt', 'systemCreatedAt');
        FieldMap.Add('SystemModifiedAt', 'systemModifiedAt');
    end;
}
