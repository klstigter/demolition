page 50611 "Resource API Optimization"
{
    PageType = API;
    Caption = 'Resource API Optimization';
    APIPublisher = 'BC365Optimizer';
    APIGroup = 'Planning';
    APIVersion = 'v1.0';
    EntityName = 'Resource';
    EntitySetName = 'Resources';
    SourceTable = "Resource";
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
                field(name; Rec.Name)
                {
                    Caption = 'Name';
                    trigger OnValidate()
                    begin
                        SentFields.Add('name');
                    end;
                }
                field(resourceGroupNo_; Rec."Resource Group No.")
                {
                    Caption = 'Resource Group No.';
                    trigger OnValidate()
                    begin
                        SentFields.Add('resourceGroupNo_');
                    end;
                }
                field(poolResourceNo_; Rec."Pool Resource No.")
                {
                    Caption = 'Pool Resource No.';
                    trigger OnValidate()
                    begin
                        SentFields.Add('poolResourceNo_');
                    end;
                }
                field(isPool; Rec."Is Pool")
                {
                    Caption = 'Is Pool';
                    trigger OnValidate()
                    begin
                        SentFields.Add('isPool');
                    end;
                }
                field(isPoolMember; Rec."Is Pool Member")
                {
                    Caption = 'Is Pool Member';
                    trigger OnValidate()
                    begin
                        SentFields.Add('isPoolMember');
                    end;
                }
                field(isExternal; Rec."Is External")
                {
                    Caption = 'Is External';
                    trigger OnValidate()
                    begin
                        SentFields.Add('isExternal');
                    end;
                }
                field(isForeman; Rec."Is Foreman")
                {
                    Caption = 'Is External';
                    trigger OnValidate()
                    begin
                        SentFields.Add('isForeman');
                    end;
                }
                field(mandatorySchedulling; Rec."Mandatory Schedulling")
                {
                    Caption = 'Is External';
                    trigger OnValidate()
                    begin
                        SentFields.Add('mandatorySchedulling');
                    end;
                }
                field(vendorNo; Rec."Vendor No.")
                {
                    Caption = 'Vendor No.';
                    trigger OnValidate()
                    begin
                        SentFields.Add('vendorNo');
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
        IncomingRequestLogger.LogRecordWithMap('POST', Page::"Resource API Optimization", 'Resources', Rec, GetPayloadFieldMap(), SentFields);
        Clear(SentFields);
        IncomingRequestLogger.MarkCompleted(Page::"Resource API Optimization", 'POST');
        exit(true);
    end;

    trigger OnModifyRecord(): Boolean
    var
        IncomingRequestLogger: Codeunit "Incoming Request Logger";
    begin
        // AL cannot tell PATCH from PUT; both are logged as PATCH/PUT.
        IncomingRequestLogger.LogRecordWithMap('PATCH/PUT', Page::"Resource API Optimization", 'Resources', Rec, GetPayloadFieldMap(), SentFields);
        Clear(SentFields);
        IncomingRequestLogger.MarkCompleted(Page::"Resource API Optimization", 'PATCH/PUT');
        exit(true);
    end;

    trigger OnDeleteRecord(): Boolean
    var
        IncomingRequestLogger: Codeunit "Incoming Request Logger";
    begin
        IncomingRequestLogger.LogRecordWithMap('DELETE', Page::"Resource API Optimization", 'Resources', Rec, GetPayloadFieldMap(), SentFields);
        Clear(SentFields);
        IncomingRequestLogger.MarkCompleted(Page::"Resource API Optimization", 'DELETE');
        exit(true);
    end;

    var
        SentFields: List of [Text];

    procedure GetPayloadFieldMap() FieldMap: Dictionary of [Text, Text]
    begin
        FieldMap.Add('SystemId', 'systemId');
        FieldMap.Add('No.', 'no_');
        FieldMap.Add('Name', 'name');
        FieldMap.Add('Resource Group No.', 'resourceGroupNo_');
        FieldMap.Add('Pool Resource No.', 'poolResourceNo_');
        FieldMap.Add('Is Pool', 'isPool');
        FieldMap.Add('Is Pool Member', 'isPoolMember');
        FieldMap.Add('Vendor No.', 'vendorNo');
        FieldMap.Add('SystemCreatedAt', 'systemCreatedAt');
        FieldMap.Add('SystemModifiedAt', 'systemModifiedAt');
    end;
}
