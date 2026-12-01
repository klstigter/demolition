page 50731 "JobTaskBatch Line Opt"
{
    // Nested API subpage of "JobTaskBatch Header Opt". Each submitted line inserts a real Job Task.
    PageType = API;
    APIPublisher = 'BC365Optimizer';
    APIGroup = 'Planning';
    APIVersion = 'v1.0';
    EntityName = 'jobTaskRecord';
    EntitySetName = 'jobTaskRecords';
    SourceTable = "Job Task";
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
                field(jobNo_; Rec."Job No.")
                {
                    Caption = 'Job No.';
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
        IncomingRequestLogger.LogRecordWithMap('PATCH/PUT', Page::"JobTaskBatch Line Opt", 'jobTaskRecords', Rec, GetPayloadFieldMap(), SentFields);
        Clear(SentFields);
        IncomingRequestLogger.MarkCompleted(Page::"JobTaskBatch Line Opt", 'PATCH/PUT');
        exit(true);
    end;

    trigger OnDeleteRecord(): Boolean
    var
        IncomingRequestLogger: Codeunit "Incoming Request Logger";
    begin
        IncomingRequestLogger.LogRecordWithMap('DELETE', Page::"JobTaskBatch Line Opt", 'jobTaskRecords', Rec, GetPayloadFieldMap(), SentFields);
        Clear(SentFields);
        IncomingRequestLogger.MarkCompleted(Page::"JobTaskBatch Line Opt", 'DELETE');
        exit(true);
    end;

    trigger OnInsertRecord(BelowxRec: Boolean): Boolean
    var
        IncomingRequestLogger: Codeunit "Incoming Request Logger";
        NewTask: Record "Job Task";
        ResultLine: JsonObject;
        GlobalSessionVar: Codeunit "Global Session Var Opt.";
        APIKeyMgt: Codeunit "API Key Mgt Opt.";
        InSystemId: Guid;
        InJobNo: Code[20];
        InTaskNo: Code[20];
        InTaskType: Enum "Job Task Type";
        InDescription: Text[100];
        InProjectManager: Code[50];
        InStart: Date;
        InEnd: Date;
        InAddress: Text[100];
        InAddress2: Text[50];
        InCity: Text[30];
        InCounty: Text[30];
        InRegion: Code[10];
        InBillTo: Code[20];
    begin
        IncomingRequestLogger.LogRecordWithMap('POST', Page::"JobTaskBatch Line Opt", 'jobTaskRecords', Rec, GetPayloadFieldMap(), SentFields);
        Clear(SentFields);
        // Snapshot incoming API data first, before Rec is touched
        InSystemId := Rec.SystemId;
        InJobNo := Rec."Job No.";
        InTaskNo := Rec."Job Task No.";
        InTaskType := Rec."Job Task Type";
        InDescription := Rec.Description;
        InProjectManager := Rec."Project Manager";
        InStart := Rec.VisualBarStartDate;
        InEnd := Rec.VisualBarEndDate;
        InAddress := Rec."Sell-to Address";
        InAddress2 := Rec."Sell-to Address 2";
        InCity := Rec."Sell-to City";
        InCounty := Rec."Sell-to County";
        InRegion := Rec."Sell-to Country/Region Code";
        InBillTo := Rec."Bill-to Customer No.";

        if GlobalSessionVar.IsHeaderInsertPending() then begin
            IncomingRequestLogger.MarkCompleted(Page::"JobTaskBatch Line Opt", 'POST');
            exit(false); // phantom pre-header bind of the first line - the real deep-insert pass follows
        end;

        if InJobNo = '' then
            Error(MandatoryFieldErr, 'jobNo_');
        if InDescription = '' then
            Error(MandatoryFieldErr, 'description');
        if InTaskNo = AutoKeyTok then
            InTaskNo := APIKeyMgt.GetNextJobTaskNo(InJobNo); // previous lines of this POST are already inserted below

        NewTask.Init();
        NewTask.SystemId := InSystemId; // keep the client-supplied systemId (InsertWithSystemId below)
        NewTask."Job No." := InJobNo;
        NewTask."Job Task No." := InTaskNo;
        NewTask.Insert(true, not IsNullGuid(InSystemId));
        NewTask.Validate("Job Task Type", InTaskType);
        NewTask.Validate(Description, InDescription);
        if InProjectManager <> '' then
            NewTask.Validate("Project Manager", InProjectManager);
        if InStart <> 0D then
            NewTask.Validate(VisualBarStartDate, InStart);
        if InEnd <> 0D then
            NewTask.Validate(VisualBarEndDate, InEnd);
        if InAddress <> '' then
            NewTask.Validate("Sell-to Address", InAddress);
        if InAddress2 <> '' then
            NewTask.Validate("Sell-to Address 2", InAddress2);
        if InCity <> '' then
            NewTask.Validate("Sell-to City", InCity);
        if InCounty <> '' then
            NewTask.Validate("Sell-to County", InCounty);
        if InRegion <> '' then
            NewTask.Validate("Sell-to Country/Region Code", InRegion);
        if InBillTo <> '' then
            NewTask.Validate("Bill-to Customer No.", InBillTo);
        NewTask.Modify(true);

        Rec."Job Task No." := NewTask."Job Task No."; // reflect the generated key in the POST response

        Clear(ResultLine);
        ResultLine.Add('systemId', NewTask.SystemId);
        ResultLine.Add('jobNo', NewTask."Job No.");
        ResultLine.Add('jobTaskNo', NewTask."Job Task No.");
        ResultLine.Add('description', NewTask.Description);
        GlobalSessionVar.AddPostResult(ResultLine);

        IncomingRequestLogger.MarkCompleted(Page::"JobTaskBatch Line Opt", 'POST');
        exit(false); // BC must NOT insert again
    end;

    var
        AutoKeyTok: Label '#AUTO#', Locked = true;
        MandatoryFieldErr: Label 'The field "%1" is mandatory and must have a value in every jobTaskRecords line.', Comment = '%1 = JSON field name';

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
    end;
}
