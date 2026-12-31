tableextension 50622 "Job Planning Line Opt." extends "Job Planning Line"
{
    fields
    {
        field(50600; "Day Planning Line No."; Integer)
        {
            DataClassification = CustomerContent;
            Caption = 'Day Planning Line No.';
            BlankZero = true;
            TableRelation = "Day Planning"."Day Line No." where("Job No." = field("Job No."), "Job Task No." = field("Job Task No."));
        }
        field(50601; Depth; Decimal)
        {
            DataClassification = CustomerContent;
            Caption = 'Depth';
            DecimalPlaces = 0 : 2;

            trigger OnValidate()
            begin
                if Depth <> xRec.Depth then
                    UpdatePriceByDepth();
            end;
        }
    }

    // Looks the sales price up again for the current depth. Unit cost is not touched.
    procedure UpdatePriceByDepth()
    var
        DepthPricingMgt: Codeunit "Depth Pricing Mgt.";
    begin
        if not DepthPricingMgt.IsEnabled() then
            exit;
        // API pages validate field by field on incomplete records: pricing would raise errors there
        if (Type <> Type::Item) or ("No." = '') or ("Job No." = '') or ("Job Task No." = '') or ("Qty. per Unit of Measure" = 0) then
            exit;
        CalcFields("Qty. Transferred to Invoice");
        if "Qty. Transferred to Invoice" <> 0 then
            exit;
        ApplyPrice("Price Type"::Sale, FieldNo(Depth));
        RevalidateUnitPrice("Unit Price");
    end;

    // Without GUI, BC compares the amounts with the saved line and would read a difference as a manual amount
    procedure AlignAmountsWithSaved()
    var
        SavedLine: Record "Job Planning Line";
    begin
        if not GuiAllowed() then
            if SavedLine.Get(RecordId()) then begin
                "Line Amount" := SavedLine."Line Amount";
                "Line Discount Amount" := SavedLine."Line Discount Amount";
            end;
    end;

    // Validate("Unit Price") that keeps "Line Discount %" on a line with unsaved changes
    procedure RevalidateUnitPrice(NewUnitPrice: Decimal)
    begin
        AlignAmountsWithSaved();
        "Total Price" := 0; // forces the discount and line amount to be recalculated
        Validate("Unit Price", NewUnitPrice);
    end;
}
