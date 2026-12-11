page 50658 CustomersOpt
{
    PageType = API;
    Caption = 'Job API Optimization';
    APIPublisher = 'BC365Optimizer';
    APIGroup = 'Planning';
    APIVersion = 'v1.0';
    EntityName = 'Customer';
    EntitySetName = 'Customers';
    SourceTable = "Customer";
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
                field(no; Rec."No.")
                {
                    Caption = 'No.';
                    trigger OnValidate()
                    begin
                        SentFields.Add('no');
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
                field(address; Rec.Address)
                {
                    Caption = 'Address';
                    trigger OnValidate()
                    begin
                        SentFields.Add('address');
                    end;
                }
                field(address2; Rec."Address 2")
                {
                    Caption = 'Address 2';
                    trigger OnValidate()
                    begin
                        SentFields.Add('address2');
                    end;
                }
                field(city; Rec.City)
                {
                    Caption = 'City';
                    trigger OnValidate()
                    begin
                        SentFields.Add('city');
                    end;
                }
                field(County; Rec.County)
                {
                    Caption = 'County';
                    trigger OnValidate()
                    begin
                        SentFields.Add('County');
                    end;
                }
                field(postCode; Rec."Post Code")
                {
                    Caption = 'Postal Code';
                    trigger OnValidate()
                    begin
                        SentFields.Add('postCode');
                    end;
                }
                field(countryRegionId; Rec."Country/Region Code")
                {
                    Caption = 'Country Region Code';
                    trigger OnValidate()
                    begin
                        SentFields.Add('countryRegionId');
                    end;
                }
                field(phoneNo; Rec."Phone No.")
                {
                    Caption = 'Phone No.';
                    trigger OnValidate()
                    begin
                        SentFields.Add('phoneNo');
                    end;
                }
                field(mobilePhoneNo; Rec."Mobile Phone No.")
                {
                    Caption = 'Mobile Phone No.';
                    trigger OnValidate()
                    begin
                        SentFields.Add('mobilePhoneNo');
                    end;
                }
                field(blocked; BlockedText)
                {
                    Caption = 'Blocked';

                    trigger OnValidate()
                    var
                        NewBlocked: Enum "Customer Blocked";
                    begin
                        if DelChr(BlockedText, '<>', ' ') = '' then
                            NewBlocked := NewBlocked::" "
                        else
                            Evaluate(NewBlocked, DelChr(BlockedText, '<>', ' '));
                        Rec.Validate(Blocked, NewBlocked);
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
            // Contacts linked via Contact Business Relation (company contact + its persons).
            // Nested EntitySetName must stay camelCase, otherwise BC only processes the first line
            part(contacts; "Contact Opt")
            {
                EntityName = 'contact';
                EntitySetName = 'contacts';
                SubPageLink = "Opt Customer No. Filter" = field("No.");
            }
        }
    }

    var
        BlockedText: Text;

    trigger OnAfterGetRecord()
    begin
        // Blank enum member " " would be serialized as "_x0020_"; expose it as text instead.
        BlockedText := DelChr(Format(Rec.Blocked), '<>', ' ');
        /*
            /// <summary>
            /// Indicates that the customer is not blocked and all transactions are allowed.
            /// </summary>
            value(0; " ") { Caption = ' '; }
            /// <summary>
            /// Indicates that the customer is blocked from shipping transactions only.
            /// </summary>
            value(1; "Ship") { Caption = 'Ship'; }
            /// <summary>
            /// Indicates that the customer is blocked from invoicing transactions only.
            /// </summary>
            value(2; "Invoice") { Caption = 'Invoice'; }
            /// <summary>
            /// Indicates that the customer is blocked from all sales transactions.
            /// </summary>
            value(3; "All") { Caption = 'All'; }
        */
    end;

    trigger OnInsertRecord(BelowxRec: Boolean): Boolean
    var
        IncomingRequestLogger: Codeunit "Incoming Request Logger";
    begin
        IncomingRequestLogger.LogRecordWithMap('POST', Page::"CustomersOpt", 'Customers', Rec, GetPayloadFieldMap(), SentFields);
        Clear(SentFields);
        IncomingRequestLogger.MarkCompleted(Page::"CustomersOpt", 'POST');
        exit(true);
    end;

    trigger OnModifyRecord(): Boolean
    var
        IncomingRequestLogger: Codeunit "Incoming Request Logger";
    begin
        // AL cannot tell PATCH from PUT; both are logged as PATCH/PUT.
        IncomingRequestLogger.LogRecordWithMap('PATCH/PUT', Page::"CustomersOpt", 'Customers', Rec, GetPayloadFieldMap(), SentFields);
        Clear(SentFields);
        IncomingRequestLogger.MarkCompleted(Page::"CustomersOpt", 'PATCH/PUT');
        exit(true);
    end;

    trigger OnDeleteRecord(): Boolean
    var
        IncomingRequestLogger: Codeunit "Incoming Request Logger";
    begin
        IncomingRequestLogger.LogRecordWithMap('DELETE', Page::"CustomersOpt", 'Customers', Rec, GetPayloadFieldMap(), SentFields);
        Clear(SentFields);
        IncomingRequestLogger.MarkCompleted(Page::"CustomersOpt", 'DELETE');
        exit(true);
    end;

    var
        SentFields: List of [Text];

    procedure GetPayloadFieldMap() FieldMap: Dictionary of [Text, Text]
    begin
        FieldMap.Add('SystemId', 'systemId');
        FieldMap.Add('No.', 'no');
        FieldMap.Add('Name', 'name');
        FieldMap.Add('Address', 'address');
        FieldMap.Add('Address 2', 'address2');
        FieldMap.Add('City', 'city');
        FieldMap.Add('County', 'County');
        FieldMap.Add('Post Code', 'postCode');
        FieldMap.Add('Country/Region Code', 'countryRegionId');
        FieldMap.Add('Phone No.', 'phoneNo');
        FieldMap.Add('Mobile Phone No.', 'mobilePhoneNo');
        FieldMap.Add('SystemCreatedAt', 'systemCreatedAt');
        FieldMap.Add('SystemModifiedAt', 'systemModifiedAt');
    end;
}
