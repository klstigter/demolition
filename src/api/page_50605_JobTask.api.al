page 50605 "JobTaskApi Opt"
{
    PageType = API;
    Caption = 'Job Task API Optimization';
    APIPublisher = 'BC365Optimizer';
    APIGroup = 'Planning';
    APIVersion = 'v1.0';
    EntityName = 'jobTask';
    EntitySetName = 'jobTasks';
    SourceTable = "Job Task";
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
                field(jobNo_; Rec."Job No.")
                {
                    Caption = 'No.';
                    trigger OnValidate()
                    begin
                        SentFields.Add('jobNo_');
                    end;
                }
                field(jobTaskNo_; Rec."Job Task No.")
                {
                    Caption = 'Task No.';
                    trigger OnValidate()
                    begin
                        SentFields.Add('jobTaskNo_');
                    end;
                }
                field(taskType; Rec."Job Task Type")
                {
                    Caption = 'Task Type';
                    trigger OnValidate()
                    begin
                        SentFields.Add('taskType');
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
                field(projectManager; Rec."Project Manager")
                {
                    Caption = 'Project Manager';
                    trigger OnValidate()
                    begin
                        SentFields.Add('projectManager');
                    end;
                }
                field(plannedStartDate; Rec.VisualBarStartDate)
                {
                    Caption = 'Planned Start Date';
                    trigger OnValidate()
                    begin
                        SentFields.Add('plannedStartDate');
                    end;
                }
                field(plannedEndDate; Rec.VisualBarEndDate)
                {
                    Caption = 'Planned End Date';
                    trigger OnValidate()
                    begin
                        SentFields.Add('plannedEndDate');
                    end;
                }
                field(address; Rec."Sell-to Address")
                {
                    Caption = 'Sell-to Address';
                    trigger OnValidate()
                    begin
                        SentFields.Add('address');
                    end;
                }
                field(address2; Rec."Sell-to Address 2")
                {
                    Caption = 'Sell-to Address 2';
                    trigger OnValidate()
                    begin
                        SentFields.Add('address2');
                    end;
                }
                field(city; Rec."Sell-to City")
                {
                    Caption = 'Sell-to City';
                    trigger OnValidate()
                    begin
                        SentFields.Add('city');
                    end;
                }
                field(county; Rec."Sell-to County")
                {
                    Caption = 'Sell-to County';
                    trigger OnValidate()
                    begin
                        SentFields.Add('county');
                    end;
                }
                field(regionCode; Rec."Sell-to Country/Region Code")
                {
                    Caption = 'Sell-to Country/Region Code';
                    trigger OnValidate()
                    begin
                        SentFields.Add('regionCode');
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

    trigger OnNewRecord(BelowxRec: Boolean)
    begin
        Rec."Job Task No." := AutoKeyTok; // the API framework rejects a blank key before OnInsertRecord; replaced there when still untouched
    end;

    trigger OnModifyRecord(): Boolean
    var
        IncomingRequestLogger: Codeunit "Incoming Request Logger";
    begin
        // AL cannot tell PATCH from PUT; both are logged as PATCH/PUT.
        IncomingRequestLogger.LogRecordWithMap('PATCH/PUT', Page::"JobTaskApi Opt", 'jobTasks', Rec, GetPayloadFieldMap(), SentFields);
        Clear(SentFields);
        IncomingRequestLogger.MarkCompleted(Page::"JobTaskApi Opt", 'PATCH/PUT');
        exit(true);
    end;

    trigger OnDeleteRecord(): Boolean
    var
        IncomingRequestLogger: Codeunit "Incoming Request Logger";
    begin
        IncomingRequestLogger.LogRecordWithMap('DELETE', Page::"JobTaskApi Opt", 'jobTasks', Rec, GetPayloadFieldMap(), SentFields);
        Clear(SentFields);
        IncomingRequestLogger.MarkCompleted(Page::"JobTaskApi Opt", 'DELETE');
        exit(true);
    end;

    trigger OnInsertRecord(BelowxRec: Boolean): Boolean
    var
        IncomingRequestLogger: Codeunit "Incoming Request Logger";
        APIKeyMgt: Codeunit "API Key Mgt Opt.";
    begin
        IncomingRequestLogger.LogRecordWithMap('POST', Page::"JobTaskApi Opt", 'jobTasks', Rec, GetPayloadFieldMap(), SentFields);
        Clear(SentFields);
        if Rec."Job Task No." = AutoKeyTok then begin
            Rec.TestField("Job No.");
            Rec."Job Task No." := APIKeyMgt.GetNextJobTaskNo(Rec."Job No.");
        end;
        IncomingRequestLogger.MarkCompleted(Page::"JobTaskApi Opt", 'POST');
        exit(true);
    end;

    var
        AutoKeyTok: Label '#AUTO#', Locked = true;

    var
        SentFields: List of [Text];

    procedure GetPayloadFieldMap() FieldMap: Dictionary of [Text, Text]
    begin
        FieldMap.Add('SystemId', 'systemId');
        FieldMap.Add('Job No.', 'jobNo_');
        FieldMap.Add('Job Task No.', 'jobTaskNo_');
        FieldMap.Add('Job Task Type', 'taskType');
        FieldMap.Add('Description', 'description');
        FieldMap.Add('Project Manager', 'projectManager');
        FieldMap.Add('VisualBarStartDate', 'plannedStartDate');
        FieldMap.Add('VisualBarEndDate', 'plannedEndDate');
        FieldMap.Add('Sell-to Address', 'address');
        FieldMap.Add('Sell-to Address 2', 'address2');
        FieldMap.Add('Sell-to City', 'city');
        FieldMap.Add('Sell-to County', 'county');
        FieldMap.Add('Sell-to Country/Region Code', 'regionCode');
        FieldMap.Add('Bill-to Customer No.', 'billtoCustomerNo');
        FieldMap.Add('SystemCreatedAt', 'systemCreatedAt');
        FieldMap.Add('SystemModifiedAt', 'systemModifiedAt');
    end;
}
