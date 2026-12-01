page 50615 "Resource Group API Opt."
{
    PageType = API;
    Caption = 'Resource Group API Optimization';
    APIPublisher = 'BC365Optimizer';
    APIGroup = 'Planning';
    APIVersion = 'v1.0';
    EntityName = 'ResourceGroup';
    EntitySetName = 'ResourceGroups';
    SourceTable = "Resource Group";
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
                // field(dimension1Code; Rec."Global Dimension 1 Code")
                // {
                //     Caption = 'Global Dimension 1 Code';
                // }
                // field(dimension2Code; Rec."Global Dimension 2 Code")
                // {
                //     Caption = 'Global Dimension 2 Code';
                // }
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
        IncomingRequestLogger.LogRecord('POST', Page::"Resource Group API Opt.", 'ResourceGroups', Rec);
        exit(true);
    end;

    trigger OnModifyRecord(): Boolean
    var
        IncomingRequestLogger: Codeunit "Incoming Request Logger";
    begin
        // AL cannot tell PATCH from PUT; both are logged as PATCH/PUT.
        IncomingRequestLogger.LogRecord('PATCH/PUT', Page::"Resource Group API Opt.", 'ResourceGroups', Rec);
        exit(true);
    end;

    trigger OnDeleteRecord(): Boolean
    var
        IncomingRequestLogger: Codeunit "Incoming Request Logger";
    begin
        IncomingRequestLogger.LogRecord('DELETE', Page::"Resource Group API Opt.", 'ResourceGroups', Rec);
        exit(true);
    end;
}
