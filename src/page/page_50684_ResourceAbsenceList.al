page 50684 "Resource Absence List"
{
    Caption = 'Resource Absence List';
    PageType = List;
    SourceTable = "Resource Absence";
    UsageCategory = Lists;
    ApplicationArea = All;
    DelayedInsert = true;

    layout
    {
        area(content)
        {
            repeater(General)
            {
                field(Date; Rec.Date)
                {
                    ApplicationArea = All;
                    ShowMandatory = true;
                    ToolTip = 'Specifies the date of the absence.';
                }
                field("Resource No."; Rec."Resource No.")
                {
                    ApplicationArea = All;
                    ShowMandatory = true;
                    ToolTip = 'Specifies the resource this absence applies to.';
                }
                field("Absence Reason Code"; Rec."Absence Reason Code")
                {
                    ApplicationArea = All;
                    ShowMandatory = true;
                    ToolTip = 'Specifies the reason for the absence.';
                }
                field("Full One Day"; Rec."Full One Day")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies that the resource is absent the whole day (00:00:00 - 23:59:59).';
                }
                field("Start Datetime"; Rec."Start Datetime")
                {
                    ApplicationArea = All;
                    ShowMandatory = true;
                    ToolTip = 'Specifies when the absence starts.';
                }
                field("End Datetime"; Rec."End Datetime")
                {
                    ApplicationArea = All;
                    ShowMandatory = true;
                    ToolTip = 'Specifies when the absence ends.';
                }
                field(Hours; Rec.Hours)
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the number of absence hours, calculated from the start and end.';
                }
            }
        }
    }

    trigger OnNewRecord(BelowxRec: Boolean)
    begin
        // The caller's RunPageLink does not fill a non-key field on a new line by itself
        if Rec."Resource No." = '' then
            Rec."Resource No." := GetResourceNoFilter();
    end;

    local procedure GetResourceNoFilter() Result: Code[20]
    var
        Resource: Record Resource;
        FilterTxt: Text;
        FilterGroupNo: Integer;
    begin
        for FilterGroupNo := 0 to 4 do begin
            Rec.FilterGroup(FilterGroupNo);
            FilterTxt := Rec.GetFilter("Resource No.");
            if (FilterTxt <> '') and (StrLen(FilterTxt) <= MaxStrLen(Resource."No.")) then
                if Resource.Get(FilterTxt) then
                    Result := Resource."No.";
        end;
        Rec.FilterGroup(0);
    end;
}
