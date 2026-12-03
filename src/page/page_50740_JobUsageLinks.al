page 50740 "Job Usage Links Opt."
{
    PageType = List;
    ApplicationArea = All;
    UsageCategory = Lists;
    SourceTable = "Job Usage Link";
    Caption = 'Job Usage Link';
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
                field("Line No."; Rec."Line No.")
                {
                    ToolTip = 'Specifies the line number of the project planning line.';
                }
                field("Entry No."; Rec."Entry No.")
                {
                    ToolTip = 'Specifies the entry number of the linked project ledger entry.';
                }
                field("External Id"; Rec."External Id")
                {
                    ToolTip = 'Specifies the external ID of the link.';
                    Visible = false;
                }
            }
        }
    }
}
