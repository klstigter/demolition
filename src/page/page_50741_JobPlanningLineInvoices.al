page 50741 "Job Planning Line Invoices Opt"
{
    PageType = List;
    ApplicationArea = All;
    UsageCategory = Lists;
    SourceTable = "Job Planning Line Invoice";
    Caption = 'Job Planning Line Invoice';
    Editable = false;
    InsertAllowed = false;
    ModifyAllowed = false;
    DeleteAllowed = false;

    layout
    {
        area(Content)
        {
            repeater(Lines)
            {
                field("Job No."; Rec."Job No.")
                {
                    ToolTip = 'Specifies the project number.';
                }
                field("Job Task No."; Rec."Job Task No.")
                {
                    ToolTip = 'Specifies the project task number.';
                }
                field("Job Planning Line No."; Rec."Job Planning Line No.")
                {
                    ToolTip = 'Specifies the line number of the project planning line.';
                }
                field("Document Type"; Rec."Document Type")
                {
                }
                field("Document No."; Rec."Document No.")
                {
                }
                field("Line No."; Rec."Line No.")
                {
                }
                field("Quantity Transferred"; Rec."Quantity Transferred")
                {
                }
                field("Transferred Date"; Rec."Transferred Date")
                {
                }
                field("Invoiced Date"; Rec."Invoiced Date")
                {
                }
                field("Invoiced Amount (LCY)"; Rec."Invoiced Amount (LCY)")
                {
                    ToolTip = 'Specifies the invoiced amount in local currency.';
                }
                field("Invoiced Cost Amount (LCY)"; Rec."Invoiced Cost Amount (LCY)")
                {
                    ToolTip = 'Specifies the invoiced cost amount in local currency.';
                }
                field("Job Ledger Entry No."; Rec."Job Ledger Entry No.")
                {
                }
            }
        }
    }
}
