page 50746 "Contact Opt"
{
    // Nested API subpage 'contacts' under CustomersOpt (50658) and VendorOpt (50659).
    // The parent part links via a FlowFilter ("Opt Customer No. Filter" / "Opt Vendor No. Filter");
    // this page resolves the company contact through Contact Business Relation and shows
    // every contact with that "Company No." (the company contact itself + its persons).
    PageType = API;
    Caption = 'Contact API';
    APIPublisher = 'BC365Optimizer';
    APIGroup = 'Planning';
    APIVersion = 'v1.0';
    EntityName = 'contact';
    EntitySetName = 'contacts';
    SourceTable = Contact;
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

    trigger OnFindRecord(Which: Text): Boolean
    var
        CompanyContactNo: Code[20];
        NoParentErr: Label 'Contacts can only be accessed through a customer or vendor, e.g. Customers(id)/contacts or Vendors(id)/contacts.';
    begin
        if ParentNo() = '' then
            Error(NoParentErr);
        // Re-resolved on every find: with $expand the parent filter changes per customer/vendor.
        if not ResolveCompanyContact(CompanyContactNo) then
            exit(false);
        Rec.SetRange("Company No.", CompanyContactNo);
        exit(Rec.Find(Which));
    end;

    trigger OnInsertRecord(BelowxRec: Boolean): Boolean
    var
        IncomingRequestLogger: Codeunit "Incoming Request Logger";
        SentValues: Record Contact;
        CompanyContactNo: Code[20];
        NoCompanyContactErr: Label '%1 %2 has no company contact (Contact Business Relation). Create the contact for the %1 first.', Comment = '%1 = Customer/Vendor, %2 = No.';
    begin
        IncomingRequestLogger.LogRecordWithMap('POST', Page::"Contact Opt", 'contacts', Rec, GetPayloadFieldMap(), SentFields);
        if not ResolveCompanyContact(CompanyContactNo) then begin
            // Deep insert: BC binds the first nested line once BEFORE the parent exists - skip that pass.
            if not ParentExists() then begin
                Clear(SentFields);
                IncomingRequestLogger.MarkCompleted(Page::"Contact Opt", 'POST');
                exit(false);
            end;
            Error(NoCompanyContactErr, ParentTableCaption(), ParentNo());
        end;

        // Insert first (assigns No. from the series), then link to the company.
        SentValues := Rec;
        Rec.Validate(Type, Rec.Type::Person);
        Rec.Insert(true);
        Rec.Validate("Company No.", CompanyContactNo);
        RestoreSentAddress(SentValues); // linking to the company may inherit the company address
        Rec.Modify(true);

        Clear(SentFields);
        IncomingRequestLogger.MarkCompleted(Page::"Contact Opt", 'POST');
        exit(false); // already inserted
    end;

    trigger OnModifyRecord(): Boolean
    var
        IncomingRequestLogger: Codeunit "Incoming Request Logger";
    begin
        // AL cannot tell PATCH from PUT; both are logged as PATCH/PUT.
        IncomingRequestLogger.LogRecordWithMap('PATCH/PUT', Page::"Contact Opt", 'contacts', Rec, GetPayloadFieldMap(), SentFields);
        Clear(SentFields);
        IncomingRequestLogger.MarkCompleted(Page::"Contact Opt", 'PATCH/PUT');
        exit(true);
    end;

    trigger OnDeleteRecord(): Boolean
    var
        IncomingRequestLogger: Codeunit "Incoming Request Logger";
    begin
        IncomingRequestLogger.LogRecordWithMap('DELETE', Page::"Contact Opt", 'contacts', Rec, GetPayloadFieldMap(), SentFields);
        Clear(SentFields);
        IncomingRequestLogger.MarkCompleted(Page::"Contact Opt", 'DELETE');
        exit(true);
    end;

    var
        SentFields: List of [Text];

    local procedure ResolveCompanyContact(var CompanyContactNo: Code[20]): Boolean
    var
        ContactBusinessRelation: Record "Contact Business Relation";
    begin
        CompanyContactNo := '';
        if ParentNo() = '' then
            exit(false);
        ContactBusinessRelation.SetRange("No.", ParentNo());
        if GetLinkFilter(Rec.FieldNo("Opt Customer No. Filter")) <> '' then
            ContactBusinessRelation.SetRange("Link to Table", ContactBusinessRelation."Link to Table"::Customer)
        else
            ContactBusinessRelation.SetRange("Link to Table", ContactBusinessRelation."Link to Table"::Vendor);
        if not ContactBusinessRelation.FindFirst() then
            exit(false);
        CompanyContactNo := ContactBusinessRelation."Contact No.";
        exit(CompanyContactNo <> '');
    end;

    local procedure ParentNo(): Code[20]
    var
        CustomerNo: Code[20];
    begin
        CustomerNo := CopyStr(GetLinkFilter(Rec.FieldNo("Opt Customer No. Filter")), 1, MaxStrLen(CustomerNo));
        if CustomerNo <> '' then
            exit(CustomerNo);
        exit(CopyStr(GetLinkFilter(Rec.FieldNo("Opt Vendor No. Filter")), 1, 20));
    end;

    local procedure ParentExists(): Boolean
    var
        Customer: Record Customer;
        Vendor: Record Vendor;
    begin
        if ParentNo() = '' then
            exit(false);
        if GetLinkFilter(Rec.FieldNo("Opt Customer No. Filter")) <> '' then
            exit(Customer.Get(ParentNo()));
        exit(Vendor.Get(ParentNo()));
    end;

    local procedure ParentTableCaption(): Text
    var
        Customer: Record Customer;
        Vendor: Record Vendor;
    begin
        if GetLinkFilter(Rec.FieldNo("Opt Customer No. Filter")) <> '' then
            exit(Customer.TableCaption());
        exit(Vendor.TableCaption());
    end;

    // Reads the SubPageLink value of a FlowFilter field, whichever filter group BC put it in.
    local procedure GetLinkFilter(FieldNo: Integer): Text
    var
        RecRef: RecordRef;
        FldRef: FieldRef;
        FilterGroupNo: Integer;
    begin
        RecRef.GetTable(Rec);
        FldRef := RecRef.Field(FieldNo);
        for FilterGroupNo := 0 to 6 do begin
            RecRef.FilterGroup(FilterGroupNo);
            if FldRef.GetFilter() <> '' then
                exit(Format(FldRef.GetRangeMin()));
        end;
        exit('');
    end;

    local procedure RestoreSentAddress(SentValues: Record Contact)
    begin
        if SentFields.Contains('address') then
            Rec.Address := SentValues.Address;
        if SentFields.Contains('address2') then
            Rec."Address 2" := SentValues."Address 2";
        if SentFields.Contains('city') then
            Rec.City := SentValues.City;
        if SentFields.Contains('County') then
            Rec.County := SentValues.County;
        if SentFields.Contains('postCode') then
            Rec."Post Code" := SentValues."Post Code";
        if SentFields.Contains('countryRegionId') then
            Rec."Country/Region Code" := SentValues."Country/Region Code";
        if SentFields.Contains('phoneNo') then
            Rec."Phone No." := SentValues."Phone No.";
        if SentFields.Contains('mobilePhoneNo') then
            Rec."Mobile Phone No." := SentValues."Mobile Phone No.";
    end;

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
