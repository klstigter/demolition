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
                }
                field(resourceNo; Rec."No.")
                {
                    Caption = 'Resource No.';
                }
                field(skillCode; Rec."Skill Code")
                {
                    Caption = 'Skill Code';
                }
                field(systemCreatedAt; Rec.SystemCreatedAt)
                {
                    Caption = 'Created At';
                }
                field(systemModifiedAt; Rec.SystemModifiedAt)
                {
                    Caption = 'Modified At';
                }
            }
        }
    }

    trigger OnModifyRecord(): Boolean
    var
        IncomingRequestLogger: Codeunit "Incoming Request Logger";
    begin
        // AL cannot tell PATCH from PUT; both are logged as PATCH/PUT.
        IncomingRequestLogger.LogRecord('PATCH/PUT', Page::"ResourceSkillApi Opt", 'ResourceSkills', Rec);
        exit(true);
    end;

    trigger OnDeleteRecord(): Boolean
    var
        IncomingRequestLogger: Codeunit "Incoming Request Logger";
    begin
        IncomingRequestLogger.LogRecord('DELETE', Page::"ResourceSkillApi Opt", 'ResourceSkills', Rec);
        exit(true);
    end;

    trigger OnInsertRecord(BelowxRec: Boolean): Boolean
    var
        IncomingRequestLogger: Codeunit "Incoming Request Logger";
    begin
        IncomingRequestLogger.LogRecord('POST', Page::"ResourceSkillApi Opt", 'ResourceSkills', Rec);
        Rec.TestField("No.");
        Rec.TestField("Skill Code");
        exit(true);
    end;
}
