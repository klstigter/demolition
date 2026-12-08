tableextension 50606 "ResCapacityEntry Opt" extends "Res. Capacity Entry"
{
    fields
    {
        // Add changes to table fields here
        field(50600; "Start Time"; Time)
        {
            DataClassification = ToBeClassified;
        }
        field(50601; "End Time"; Time)
        {
            DataClassification = ToBeClassified;
        }
        field(50602; "Duplicate Id"; Integer)
        {
            DataClassification = ToBeClassified;
            InitValue = 1;
        }
        field(50603; "Assigned Hours"; Decimal)
        {
            Editable = false;
            fieldclass = FlowField;
            calcformula = sum("Day Planning"."Assigned Hours" where("Assigned Resource No." = field("Resource No."),
              "Plan Date" = field("Date")));
        }
        field(50604; "Requested Hours"; Decimal)
        {
            Editable = false;
            fieldclass = FlowField;
            calcformula = sum("Day Planning"."Requested Hours" where("Requested Resource No." = field("Resource No."),
              "Plan Date" = field("Date")));
        }
#pragma warning disable AL0432
        field(50605; Type; Enum "Res. Capacity Entry Type")
        {
            DataClassification = SystemMetadata;
            ObsoleteState = Pending;
            ObsoleteReason = 'Absence moved to table "Resource Absence". Kept only for the data migration in report "RepairData".';
        }
#pragma warning restore AL0432
        field(50606; "Absence Reason Code"; Code[10])
        {
            DataClassification = ToBeClassified;
            TableRelation = "Cause of Absence";
            ObsoleteState = Pending;
            ObsoleteReason = 'Absence moved to table "Resource Absence". Kept only for the data migration in report "RepairData".';
        }
    }


    keys
    {
        // Add changes to keys here
    }

    fieldgroups
    {
        // Add changes to field groups here
    }

    var
    //myInt: Integer;
}