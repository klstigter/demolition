page 50729 "JobBatch Line Opt"
{
    // Nested API subpage of "JobBatch Header Opt". Each submitted line inserts a real Job.
    PageType = API;
    APIPublisher = 'BC365Optimizer';
    APIGroup = 'Planning';
    APIVersion = 'v1.0';
    EntityName = 'jobRecord';
    EntitySetName = 'jobRecords';
    SourceTable = Job;
    ODataKeyFields = SystemId;
    DelayedInsert = true;

    layout
    {
        area(Content)
        {
            repeater(GroupName)
            {
                field(systemId; Rec.SystemId)
                {
                    Caption = 'System Id';
                    Editable = false;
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
                    Caption = 'Project Manager';
                    trigger OnValidate()
                    begin
                        SentFields.Add('projectManager');
                    end;
                }
                field(personResponsible; Rec."Person Responsible")
                {
                    Caption = 'Person Responsible';
                    trigger OnValidate()
                    begin
                        SentFields.Add('personResponsible');
                    end;
                }
                field(billtoCustomerNo; Rec."Bill-to Customer No.")
                {
                    Caption = 'Bill-to Customer No.';
                    trigger OnValidate()
                    begin
                        SentFields.Add('billtoCustomerNo');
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
        IncomingRequestLogger.LogRecordWithMap('PATCH/PUT', Page::"JobBatch Line Opt", 'jobRecords', Rec, GetPayloadFieldMap(), SentFields);
        Clear(SentFields);
        IncomingRequestLogger.MarkCompleted(Page::"JobBatch Line Opt", 'PATCH/PUT');
        exit(true);
    end;

    trigger OnDeleteRecord(): Boolean
    var
        IncomingRequestLogger: Codeunit "Incoming Request Logger";
    begin
        IncomingRequestLogger.LogRecordWithMap('DELETE', Page::"JobBatch Line Opt", 'jobRecords', Rec, GetPayloadFieldMap(), SentFields);
        Clear(SentFields);
        IncomingRequestLogger.MarkCompleted(Page::"JobBatch Line Opt", 'DELETE');
        exit(true);
    end;

    trigger OnInsertRecord(BelowxRec: Boolean): Boolean
    var
        IncomingRequestLogger: Codeunit "Incoming Request Logger";
        NewJob: Record Job;
        ResultLine: JsonObject;
        GlobalSessionVar: Codeunit "Global Session Var Opt.";
        InSystemId: Guid;
        InNo: Code[20];
        InDescription: Text[100];
        InProjectType: Code[20];
        InStatus: Enum "Job Status";
        InProjectManager: Code[50];
        InPersonResponsible: Code[20];
        InBillTo: Code[20];
    begin
        IncomingRequestLogger.LogRecordWithMap('POST', Page::"JobBatch Line Opt", 'jobRecords', Rec, GetPayloadFieldMap(), SentFields);
        Clear(SentFields);
        // Snapshot incoming API data first, before Rec is touched
        InSystemId := Rec.SystemId;
        InNo := Rec."No.";
        InDescription := Rec.Description;
        InProjectType := Rec."Project Type";
        InStatus := Rec.Status;
        InProjectManager := Rec."Project Manager";
        InPersonResponsible := Rec."Person Responsible";
        InBillTo := Rec."Bill-to Customer No.";

        if GlobalSessionVar.IsHeaderInsertPending() then begin
            IncomingRequestLogger.MarkCompleted(Page::"JobBatch Line Opt", 'POST');
            exit(false); // phantom pre-header bind of the first line - the real deep-insert pass follows
        end;

        if InDescription = '' then
            Error(MandatoryFieldErr, 'description');

        if InBillTo = '' then
            Error(MandatoryFieldErr, 'billtoCustomerNo');

        NewJob.Init();
        NewJob.SystemId := InSystemId; // keep the client-supplied systemId (InsertWithSystemId below)
        NewJob."No." := InNo;
        NewJob."Project Manager" := InProjectManager; // set before Insert so the default Project Manager is not applied over a supplied one
        NewJob.Insert(true, not IsNullGuid(InSystemId));
        if InDescription <> '' then
            NewJob.Validate(Description, InDescription);
        if InProjectType <> '' then
            NewJob.Validate("Project Type", InProjectType);
        NewJob.Validate(Status, InStatus);
        if InProjectManager <> '' then
            NewJob.Validate("Project Manager", InProjectManager);
        if InPersonResponsible <> '' then
            NewJob.Validate("Person Responsible", InPersonResponsible);
        if InBillTo <> '' then
            NewJob.Validate("Bill-to Customer No.", InBillTo);
        NewJob.Modify(true);

        Rec."No." := NewJob."No."; // reflect the No. Series generated key in the POST response

        Clear(ResultLine);
        ResultLine.Add('systemId', NewJob.SystemId);
        ResultLine.Add('no', NewJob."No.");
        ResultLine.Add('description', NewJob.Description);
        GlobalSessionVar.AddPostResult(ResultLine);

        IncomingRequestLogger.MarkCompleted(Page::"JobBatch Line Opt", 'POST');
        exit(false); // BC must NOT insert again
    end;

    var
        MandatoryFieldErr: Label 'The field "%1" is mandatory and must have a value in every jobRecords line.', Comment = '%1 = JSON field name';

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
    end;
}
