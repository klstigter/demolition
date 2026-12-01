page 50698 "OrderIntakeHeaderApi Opt"
{
    PageType = API;
    Caption = 'Order Intake Header API Optimization';
    APIPublisher = 'BC365Optimizer';
    APIGroup = 'Planning';
    APIVersion = 'v1.0';
    EntityName = 'OrderIntakeHeader';
    EntitySetName = 'OrderIntakeHeaders';
    SourceTable = "Order Intake Header Opt.";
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
                field(orderDate; Rec."Order Date")
                {
                    Caption = 'Order Date';
                    trigger OnValidate()
                    begin
                        SentFields.Add('orderDate');
                    end;
                }
                field(customerNo_; Rec."Customer No.")
                {
                    Caption = 'Customer No.';
                    trigger OnValidate()
                    begin
                        SentFields.Add('customerNo_');
                    end;
                }
                field(customerName; Rec."Customer Name")
                {
                    Caption = 'Customer Name';
                    trigger OnValidate()
                    begin
                        SentFields.Add('customerName');
                    end;
                }
                field(contactNo_; Rec."Contact No.")
                {
                    Caption = 'Contact No.';
                    trigger OnValidate()
                    begin
                        SentFields.Add('contactNo_');
                    end;
                }
                field(shortDescription; Rec."Short Description")
                {
                    Caption = 'Short Description';
                    trigger OnValidate()
                    begin
                        SentFields.Add('shortDescription');
                    end;
                }
                field(description; Rec.GetDescription())
                {
                    Caption = 'Description';
                }
                field(status; Rec.Status)
                {
                    Caption = 'Status';
                    trigger OnValidate()
                    begin
                        SentFields.Add('status');
                    end;
                }
                field(noSeries; Rec."No. Series")
                {
                    Caption = 'No. Series';
                    trigger OnValidate()
                    begin
                        SentFields.Add('noSeries');
                    end;
                }
            }
        }
    }

    trigger OnInsertRecord(BelowxRec: Boolean): Boolean
    var
        IncomingRequestLogger: Codeunit "Incoming Request Logger";
    begin
        IncomingRequestLogger.LogRecordWithMap('POST', Page::"OrderIntakeHeaderApi Opt", 'OrderIntakeHeaders', Rec, GetPayloadFieldMap(), SentFields);
        Clear(SentFields);
        IncomingRequestLogger.MarkCompleted(Page::"OrderIntakeHeaderApi Opt", 'POST');
        exit(true);
    end;

    trigger OnModifyRecord(): Boolean
    var
        IncomingRequestLogger: Codeunit "Incoming Request Logger";
    begin
        // AL cannot tell PATCH from PUT; both are logged as PATCH/PUT.
        IncomingRequestLogger.LogRecordWithMap('PATCH/PUT', Page::"OrderIntakeHeaderApi Opt", 'OrderIntakeHeaders', Rec, GetPayloadFieldMap(), SentFields);
        Clear(SentFields);
        IncomingRequestLogger.MarkCompleted(Page::"OrderIntakeHeaderApi Opt", 'PATCH/PUT');
        exit(true);
    end;

    trigger OnDeleteRecord(): Boolean
    var
        IncomingRequestLogger: Codeunit "Incoming Request Logger";
    begin
        IncomingRequestLogger.LogRecordWithMap('DELETE', Page::"OrderIntakeHeaderApi Opt", 'OrderIntakeHeaders', Rec, GetPayloadFieldMap(), SentFields);
        Clear(SentFields);
        IncomingRequestLogger.MarkCompleted(Page::"OrderIntakeHeaderApi Opt", 'DELETE');
        exit(true);
    end;

    var
        SentFields: List of [Text];

    procedure GetPayloadFieldMap() FieldMap: Dictionary of [Text, Text]
    begin
        FieldMap.Add('SystemId', 'systemId');
        FieldMap.Add('No.', 'no_');
        FieldMap.Add('Order Date', 'orderDate');
        FieldMap.Add('Customer No.', 'customerNo_');
        FieldMap.Add('Customer Name', 'customerName');
        FieldMap.Add('Contact No.', 'contactNo_');
        FieldMap.Add('Short Description', 'shortDescription');
        FieldMap.Add('Status', 'status');
        FieldMap.Add('No. Series', 'noSeries');
    end;
}
