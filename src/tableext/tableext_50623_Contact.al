tableextension 50623 "Contact Opt." extends Contact
{
    fields
    {
        // FlowFilters used only as SubPageLink targets for the nested 'contacts' API part
        // on CustomersOpt (50658) / VendorOpt (50659). Page "Contact Opt" (50746) translates
        // them to a "Company No." filter via Contact Business Relation.
        field(50600; "Opt Customer No. Filter"; Code[20])
        {
            Caption = 'Customer No. Filter';
            FieldClass = FlowFilter;
            TableRelation = Customer;
        }
        field(50601; "Opt Vendor No. Filter"; Code[20])
        {
            Caption = 'Vendor No. Filter';
            FieldClass = FlowFilter;
            TableRelation = Vendor;
        }
    }
}
