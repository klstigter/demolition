tableextension 50617 "Opt. Job Journal Line" extends "Job Journal Line"
{
    // Field 50617 : API-only signal — triggers batch posting from the last JSON line.
    // Fields 50618-50619 : Day Planning traceability — carried forward to Job Ledger Entry
    //                      and Res. Ledger Entry during posting via EventSubs (codeunit 50603).
    fields
    {
        field(50600; Depth; Decimal)
        {
            Caption = 'Depth';
            DataClassification = CustomerContent;

            trigger OnValidate()
            begin
                if Depth <> xRec.Depth then
                    UpdatePriceByDepth();
            end;
        }
        field(50618; "Opt. DayPlanning Date"; Date)
        {
            Caption = 'Day Planning Date';
            DataClassification = CustomerContent;

            trigger OnValidate()
            begin
                if ("Opt. DayPlanning Date" <> 0D) then begin
                    TestField("Job No.");
                    TestField("Job Task No.");
                end;
                // Reset line no. whenever the date changes
                "Opt. DayPlanning Line No." := 0;
            end;
        }

        field(50619; "Opt. DayPlanning Line No."; Integer)
        {
            Caption = 'Day Planning Line No.';
            DataClassification = CustomerContent;

            trigger OnValidate()
            begin
                if ("Opt. DayPlanning Line No." <> 0) then begin
                    TestField("Job No.");
                    TestField("Job Task No.");
                    TestField("Opt. DayPlanning Date");
                end;
            end;
        }
        field(50620; Skill; Code[10])
        {
            DataClassification = ToBeClassified;
            tableRelation = "Skill Code";
        }
        field(50621; "Invoice Resource No."; Code[20])
        {
            Caption = 'Invoice Resource No.';
            DataClassification = ToBeClassified;
        }
        field(50622; "Approved Project Manager"; Code[50])
        {
            Caption = 'Approved Project Manager';
            DataClassification = ToBeClassified;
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
        ApplyPrice("Price Type"::Sale, FieldNo(Depth));
        RevalidateUnitPrice("Unit Price");
    end;

    // Without GUI, BC compares the amounts with the saved line and would read a difference as a manual amount
    procedure AlignAmountsWithSaved()
    var
        SavedLine: Record "Job Journal Line";
    begin
        if not GuiAllowed() then
            if SavedLine.Get(RecordId()) then begin
                "Line Amount" := SavedLine."Line Amount";
                "Line Discount Amount" := SavedLine."Line Discount Amount";
                "Line Amount (LCY)" := SavedLine."Line Amount (LCY)";
                "Line Discount Amount (LCY)" := SavedLine."Line Discount Amount (LCY)";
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
