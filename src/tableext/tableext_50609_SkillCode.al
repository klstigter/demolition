tableextension 50609 "Opt. Skill Code" extends "Skill Code"
{
    // Day-Planning-to-Invoice (Release 1): the Resource that billable Job Planning Lines
    // should be created against when summarizing posted usage for this Skill.
    // Invoice preparation (codeunit 50607) hard-stops if this is blank for a Skill
    // that is actually in use on posted, unlinked Job Ledger Entries.
    fields
    {
        field(50609; "Invoice Resource No."; Code[20])
        {
            Caption = 'Invoice Resource No.';
            DataClassification = CustomerContent;
            TableRelation = Resource."No.";
            ToolTip = 'Specifies the resource that billable planning lines for this skill are created against when preparing invoice lines from posted Day Planning usage.';
        }
        field(50603; "Date Filter"; Date)
        {
            Caption = 'Date Filter';
            FieldClass = FlowFilter;
        }
        field(50605; "Assigned Hours"; Decimal)
        {
            Caption = 'Assigned Hours';
            FieldClass = FlowField;
            CalcFormula = sum("Day Planning"."Assigned Hours" where(Skill = field(Code),
                                                                    "Plan Date" = field("Date Filter")));
            DecimalPlaces = 0 : 2;
            Editable = false;
            BlankZero = true;
        }
        field(50600; "Bar Color"; Text[50])
        {
            DataClassification = ToBeClassified;
        }
        field(50601; "Font Color"; Text[50])
        {
            DataClassification = ToBeClassified;
        }
        field(50602; "Border Color"; Text[50])
        {
            DataClassification = ToBeClassified;
        }
    }

    /// <summary>
    /// Total Res. Capacity Entry capacity of all resources holding this skill, within "Date Filter".
    /// Not a FlowField because CalcFormula cannot join Resource Skill to Res. Capacity Entry.
    /// </summary>
    procedure GetCapacity(): Decimal
    var
        ResourceSkill: Record "Resource Skill";
        ResCapacityEntry: Record "Res. Capacity Entry";
        Total: Decimal;
    begin
        ResourceSkill.SetRange(Type, ResourceSkill.Type::Resource);
        ResourceSkill.SetRange("Skill Code", Rec.Code);
        if ResourceSkill.FindSet() then
            repeat
                ResCapacityEntry.SetRange("Resource No.", ResourceSkill."No.");
                Rec.CopyFilter("Date Filter", ResCapacityEntry.Date);
                ResCapacityEntry.CalcSums(Capacity);
                Total += ResCapacityEntry.Capacity;
            until ResourceSkill.Next() = 0;
        exit(Total);
    end;

    /// <summary>
    /// Opens Res. Capacity Entries for the resources holding this skill, within "Date Filter".
    /// </summary>
    procedure DrillDownCapacity()
    var
        ResourceSkill: Record "Resource Skill";
        ResCapacityEntry: Record "Res. Capacity Entry";
        ResourceFilter: Text;
    begin
        ResourceSkill.SetRange(Type, ResourceSkill.Type::Resource);
        ResourceSkill.SetRange("Skill Code", Rec.Code);
        if ResourceSkill.FindSet() then
            repeat
                if ResourceFilter <> '' then
                    ResourceFilter += '|';
                ResourceFilter += ResourceSkill."No.";
            until ResourceSkill.Next() = 0;

        if ResourceFilter = '' then
            ResCapacityEntry.SetRange("Entry No.", 0) // no resource holds this skill: empty list
        else
            ResCapacityEntry.SetFilter("Resource No.", ResourceFilter);
        Rec.CopyFilter("Date Filter", ResCapacityEntry.Date);
        Page.Run(Page::"Res. Capacity Entries", ResCapacityEntry);
    end;
}
