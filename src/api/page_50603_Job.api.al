page 50603 "JobApi Opt"
{
    PageType = API;
    Caption = 'Job API Optimization';
    APIPublisher = 'BC365Optimizer';
    APIGroup = 'Planning';
    APIVersion = 'v1.0';
    EntityName = 'Job';
    EntitySetName = 'Jobs';
    SourceTable = "Job";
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
                field(no_; Rec."No.")
                {
                    Caption = 'No.';
                    trigger OnValidate()
                    begin
                        SentFields.Add('no_');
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
                field(projectType; Rec."Project Type")
                {
                    Caption = 'Project Type';
                    trigger OnValidate()
                    begin
                        SentFields.Add('projectType');
                    end;
                }
                field(status; Rec.Status)
                {
                    Caption = 'Status';
                    trigger OnValidate()
                    begin
                        SentFields.Add('status');
                    end;
                }
                field(projectManager; Rec."Project Manager")
                {
                    Caption = 'Person Responsible';
                    trigger OnValidate()
                    begin
                        SentFields.Add('projectManager');
                    end;
                }
                field(projectManagerId; GetProjectManagerId())
                {
                    Caption = 'Person Responsible';
                }
                field(personResponsible; Rec."Person Responsible")
                {
                    Caption = 'Person Responsible';
                    trigger OnValidate()
                    begin
                        SentFields.Add('personResponsible');
                    end;
                }
                field(personResponsibleId; GetPersonResponsibleId())
                {
                    Caption = 'Person Responsible';
                }
                field(billtoCustomerNo; Rec."Bill-to Customer No.")
                {
                    Caption = 'Bill-to Customer No.';
                    trigger OnValidate()
                    begin
                        SentFields.Add('billtoCustomerNo');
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

    local procedure GetProjectManagerId(): Guid
    var
        UserSetup: Record "User Setup";
        EmptyGuid: Guid;
    begin
        if Rec."Project Manager" <> '' then
            if UserSetup.Get(Rec."Project Manager") then
                exit(UserSetup.SystemId);
        exit(EmptyGuid);
    end;

    trigger OnModifyRecord(): Boolean
    var
        IncomingRequestLogger: Codeunit "Incoming Request Logger";
    begin
        // AL cannot tell PATCH from PUT; both are logged as PATCH/PUT.
        IncomingRequestLogger.LogRecordWithMap('PATCH/PUT', Page::"JobApi Opt", 'Jobs', Rec, GetPayloadFieldMap(), SentFields);
        Clear(SentFields);
        IncomingRequestLogger.MarkCompleted(Page::"JobApi Opt", 'PATCH/PUT');
        exit(true);
    end;

    trigger OnDeleteRecord(): Boolean
    var
        IncomingRequestLogger: Codeunit "Incoming Request Logger";
    begin
        IncomingRequestLogger.LogRecordWithMap('DELETE', Page::"JobApi Opt", 'Jobs', Rec, GetPayloadFieldMap(), SentFields);
        Clear(SentFields);
        IncomingRequestLogger.MarkCompleted(Page::"JobApi Opt", 'DELETE');
        exit(true);
    end;

    trigger OnInsertRecord(BelowxRec: Boolean): Boolean
    var
        IncomingRequestLogger: Codeunit "Incoming Request Logger";
    begin
        IncomingRequestLogger.LogRecordWithMap('POST', Page::"JobApi Opt", 'Jobs', Rec, GetPayloadFieldMap(), SentFields);
        Clear(SentFields);
        Rec.TestField("Bill-to Customer No."); // mandatory: every Job Task of this Job requires a Bill-to customer
        IncomingRequestLogger.MarkCompleted(Page::"JobApi Opt", 'POST');
        exit(true);
    end;

    local procedure GetPersonResponsibleId(): Guid
    var
        Res: Record Resource;
        EmptyGuid: Guid;
    begin
        if Rec."Person Responsible" <> '' then
            if Res.Get(Rec."Person Responsible") then
                exit(Res.SystemId);
        exit(EmptyGuid);
    end;

    var
        SentFields: List of [Text];

    procedure GetPayloadFieldMap() FieldMap: Dictionary of [Text, Text]
    begin
        FieldMap.Add('SystemId', 'systemId');
        FieldMap.Add('No.', 'no_');
        FieldMap.Add('Description', 'description');
        FieldMap.Add('Project Type', 'projectType');
        FieldMap.Add('Status', 'status');
        FieldMap.Add('Project Manager', 'projectManager');
        FieldMap.Add('Person Responsible', 'personResponsible');
        FieldMap.Add('Bill-to Customer No.', 'billtoCustomerNo');
        FieldMap.Add('SystemCreatedAt', 'systemCreatedAt');
        FieldMap.Add('SystemModifiedAt', 'systemModifiedAt');
    end;
}
