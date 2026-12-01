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
                }
                field(no_; Rec."No.")
                {
                    Caption = 'No.';
                }
                field(name; Rec.Name)
                {
                    Caption = 'Name';
                }
                field(resourceGroupNo_; Rec."Resource Group No.")
                {
                    Caption = 'Resource Group No.';
                }
                field(poolResourceNo_; Rec."Pool Resource No.")
                {
                    Caption = 'Pool Resource No.';
                }
                field(isPool; Rec."Is Pool")
                {
                    Caption = 'Is Pool';
                }
                field(isPoolMember; Rec."Is Pool Member")
                {
                    Caption = 'Is Pool Member';
                }
                field(vendorNo; Rec."Vendor No.")
                {
                    Caption = 'Vendor No.';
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

    trigger OnInsertRecord(BelowxRec: Boolean): Boolean
    var
        IncomingRequestLogger: Codeunit "Incoming Request Logger";
    begin
        IncomingRequestLogger.LogRecord('POST', Page::"Resource API Optimization", 'Resources', Rec);
        exit(true);
    end;

    trigger OnModifyRecord(): Boolean
    var
        IncomingRequestLogger: Codeunit "Incoming Request Logger";
    begin
        // AL cannot tell PATCH from PUT; both are logged as PATCH/PUT.
        IncomingRequestLogger.LogRecord('PATCH/PUT', Page::"Resource API Optimization", 'Resources', Rec);
        exit(true);
    end;

    trigger OnDeleteRecord(): Boolean
    var
        IncomingRequestLogger: Codeunit "Incoming Request Logger";
    begin
        IncomingRequestLogger.LogRecord('DELETE', Page::"Resource API Optimization", 'Resources', Rec);
        exit(true);
    end;
}
