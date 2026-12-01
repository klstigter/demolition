page 50672 "ResourceSkillApi Opt"
{
    PageType = API;
    Caption = 'Resource Skill API Optimization';
    APIPublisher = 'BC365Optimizer';
    APIGroup = 'Planning';
    APIVersion = 'v1.0';
    EntityName = 'ResourceSkill';
    EntitySetName = 'ResourceSkills';
    SourceTable = "Resource Skill";
    SourceTableView = where(Type = Const(Resource));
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
                field(resourceNo; Rec."No.")
                {
                    Caption = 'Resource No.';
                    trigger OnValidate()
                    begin
                        SentFields.Add('resourceNo');
                    end;
                }
                field(skillCode; Rec."Skill Code")
                {
                    Caption = 'Skill Code';
                    trigger OnValidate()
                    begin
                        SentFields.Add('skillCode');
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

    trigger OnModifyRecord(): Boolean
    var
        IncomingRequestLogger: Codeunit "Incoming Request Logger";
    begin
        // AL cannot tell PATCH from PUT; both are logged as PATCH/PUT.
        IncomingRequestLogger.LogRecordWithMap('PATCH/PUT', Page::"ResourceSkillApi Opt", 'ResourceSkills', Rec, GetPayloadFieldMap(), SentFields);
        Clear(SentFields);
        IncomingRequestLogger.MarkCompleted(Page::"ResourceSkillApi Opt", 'PATCH/PUT');
        exit(true);
    end;

    trigger OnDeleteRecord(): Boolean
    var
        IncomingRequestLogger: Codeunit "Incoming Request Logger";
    begin
        IncomingRequestLogger.LogRecordWithMap('DELETE', Page::"ResourceSkillApi Opt", 'ResourceSkills', Rec, GetPayloadFieldMap(), SentFields);
        Clear(SentFields);
        IncomingRequestLogger.MarkCompleted(Page::"ResourceSkillApi Opt", 'DELETE');
        exit(true);
    end;

    trigger OnInsertRecord(BelowxRec: Boolean): Boolean
    var
        IncomingRequestLogger: Codeunit "Incoming Request Logger";
    begin
        IncomingRequestLogger.LogRecordWithMap('POST', Page::"ResourceSkillApi Opt", 'ResourceSkills', Rec, GetPayloadFieldMap(), SentFields);
        Clear(SentFields);
        Rec.TestField("No.");
        Rec.TestField("Skill Code");
        IncomingRequestLogger.MarkCompleted(Page::"ResourceSkillApi Opt", 'POST');
        exit(true);
    end;

    var
        SentFields: List of [Text];

    procedure GetPayloadFieldMap() FieldMap: Dictionary of [Text, Text]
    begin
        FieldMap.Add('SystemId', 'systemId');
        FieldMap.Add('No.', 'resourceNo');
        FieldMap.Add('Skill Code', 'skillCode');
        FieldMap.Add('SystemCreatedAt', 'systemCreatedAt');
        FieldMap.Add('SystemModifiedAt', 'systemModifiedAt');
    end;
}
