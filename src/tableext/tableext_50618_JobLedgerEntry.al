tableextension 50618 "Opt. Job Ledger Entry" extends "Job Ledger Entry"
{
    // Day Planning traceability fields — populated during posting by EventSubs (codeunit 50603)
    // via the OnBeforeJobLedgEntryInsert integration event in "Job Jnl.-Post Line".
    fields
    {
        field(50600; Depth; Decimal)
        {
            Caption = 'Depth';
            DataClassification = CustomerContent;
        }
        field(50618; "Opt. DayPlanning Date"; Date)
        {
            Caption = 'Day Planning Date';
            DataClassification = CustomerContent;
            Editable = false;
        }

        field(50619; "Opt. DayPlanning Line No."; Integer)
        {
            Caption = 'Day Planning Line No.';
            DataClassification = CustomerContent;
            Editable = false;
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
        field(50623; "Opt. Planning Lines Linked"; Boolean)
        {
            Caption = 'Project Planning Lines Linked';
            FieldClass = FlowField;
            CalcFormula = exist("Job Usage Link" where("Job No." = field("Job No."), "Job Task No." = field("Job Task No."), "Entry No." = field("Entry No.")));
            Editable = false;
        }
    }
}
