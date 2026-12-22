/// <summary>
/// In-memory (temporary) buffer that holds all user-defined parameters for
/// a single "Generate pre DayPlannings" request.  One record per invocation.
/// </summary>
table 50609 "Pre DayPlanning Request Buf."
{
    TableType = Temporary;
    Caption = 'Pre DayPlanning Request Buffer';
    DataClassification = CustomerContent;

    fields
    {
        /// <summary>Surrogate PK. Always 1 — one buffer record per dialog session.</summary>
        field(1; "Entry No."; Integer)
        {
            Caption = 'Entry No.';
            DataClassification = CustomerContent;
        }

        /// <summary>The Order Intake header document number this request targets.</summary>
        field(5; "Document No."; Code[20])
        {
            Caption = 'Document No.';
            DataClassification = CustomerContent;
        }

        // ── General ────────────────────────────────────────────────────────────

        /// <summary>Default description copied to each generated line.</summary>
        field(10; Description; Text[100])
        {
            Caption = 'Description';
            DataClassification = CustomerContent;
        }

        /// <summary>How many planning lines to create per scheduled date
        /// (one per resource slot).</summary>
        field(20; "No. of Resources"; Integer)
        {
            Caption = 'No. of Resources';
            DataClassification = CustomerContent;
            InitValue = 1;
            MinValue = 1;
        }

        /// <summary>Skill requirement applied to every generated line.</summary>
        field(25; Skill; Code[20])
        {
            Caption = 'Skill';
            DataClassification = CustomerContent;
            TableRelation = "Skill Code";
        }

        // ── Date range ─────────────────────────────────────────────────────────

        /// <summary>Start of the date range (From Date).</summary>
        field(40; "Start Date"; Date)
        {
            Caption = 'From Date';
            DataClassification = CustomerContent;
        }

        /// <summary>End of the date range (To Date, inclusive).</summary>
        field(41; "End Date"; Date)
        {
            Caption = 'To Date';
            DataClassification = CustomerContent;
        }

        // ── Recurrence ─────────────────────────────────────────────────────────

        /// <summary>The recurrence pattern applied to the date range.</summary>
        field(50; Recurrence; Enum "Pre DayPlanning Recurrence")
        {
            Caption = 'Recurrence';
            DataClassification = CustomerContent;
        }

        /// <summary>Interval multiplier for the recurrence pattern.
        /// 1 = every occurrence, 2 = every 2nd occurrence, etc.</summary>
        field(51; "Recurrence Interval"; Integer)
        {
            Caption = 'Recurrence Interval';
            DataClassification = CustomerContent;
            InitValue = 1;
            MinValue = 1;
        }

        // ── Weekday selection ──────────────────────────────────────────────────

        field(60; Monday; Boolean)
        {
            Caption = 'Monday';
            DataClassification = CustomerContent;
            InitValue = true;
        }
        field(61; Tuesday; Boolean)
        {
            Caption = 'Tuesday';
            DataClassification = CustomerContent;
            InitValue = true;
        }
        field(62; Wednesday; Boolean)
        {
            Caption = 'Wednesday';
            DataClassification = CustomerContent;
            InitValue = true;
        }
        field(63; Thursday; Boolean)
        {
            Caption = 'Thursday';
            DataClassification = CustomerContent;
            InitValue = true;
        }
        field(64; Friday; Boolean)
        {
            Caption = 'Friday';
            DataClassification = CustomerContent;
            InitValue = true;
        }
        field(65; Saturday; Boolean)
        {
            Caption = 'Saturday';
            DataClassification = CustomerContent;
        }
        field(66; Sunday; Boolean)
        {
            Caption = 'Sunday';
            DataClassification = CustomerContent;
        }

        // ── Work hours & calendar ──────────────────────────────────────────────

        /// <summary>Work-Hour Template to derive default start/end times.
        /// Validates automatically and populates DayPlanning Start/End.</summary>
        field(70; "Work-Hour Template"; Code[10])
        {
            Caption = 'Work-Hour Template';
            DataClassification = CustomerContent;
            TableRelation = "Work-Hour Template";

            trigger OnValidate()
            var
                WHTemplate: Record "Work-Hour Template";
            begin
                // Populate start/end time defaults from the selected template
                if WHTemplate.Get(Rec."Work-Hour Template") then begin
                    Rec."DayPlanning Start" := WHTemplate."Default Start Time";
                    Rec."DayPlanning End" := WHTemplate."Default End Time";
                end else begin
                    Rec."DayPlanning Start" := 0T;
                    Rec."DayPlanning End" := 0T;
                end;
            end;
        }

        /// <summary>Base Calendar used for non-working day and holiday validation.</summary>
        field(71; "Base Calendar"; Code[10])
        {
            Caption = 'Base Calendar';
            DataClassification = CustomerContent;
            TableRelation = "Base Calendar";
        }

        /// <summary>Planned start time for each generated line.
        /// Pre-populated from the Work-Hour Template.</summary>
        field(75; "DayPlanning Start"; Time)
        {
            Caption = 'Start Time';
            DataClassification = CustomerContent;
        }

        /// <summary>Planned end time for each generated line.
        /// Pre-populated from the Work-Hour Template.</summary>
        field(76; "DayPlanning End"; Time)
        {
            Caption = 'End Time';
            DataClassification = CustomerContent;
        }

        /// <summary>When true, any date identified as non-working by the Base Calendar
        /// is silently skipped rather than included.</summary>
        field(80; "Skip Non-Working Days"; Boolean)
        {
            Caption = 'Skip Non-Working Days';
            DataClassification = CustomerContent;
            InitValue = true;
        }

        // ── Floating requests (page 50657 in Floating mode, page 50666) ───────

        field(100; Target; Option)
        {
            Caption = 'Target';
            DataClassification = CustomerContent;
            OptionMembers = "Day Planning",Floating;
            OptionCaption = 'Day Planning,Floating';
        }
        field(101; "Floating Mode"; Option)
        {
            Caption = 'Floating Mode';
            DataClassification = CustomerContent;
            OptionMembers = Workdays,Recurring;
            OptionCaption = 'Number of workdays,Recurring weekdays';
        }
        field(102; "Number of Workdays"; Integer)
        {
            Caption = 'Number of Workdays';
            DataClassification = CustomerContent;
            MinValue = 0;
        }
        field(103; "Number of Occurrences"; Integer)
        {
            Caption = 'Number of Occurrences';
            DataClassification = CustomerContent;
            MinValue = 0;
        }
        field(104; "Floating Earliest Date"; Date)
        {
            Caption = 'Earliest Date';
            DataClassification = CustomerContent;
        }
        field(105; "Floating Latest Date"; Date)
        {
            Caption = 'Latest Date';
            DataClassification = CustomerContent;
        }
        field(106; "Window Start"; Time)
        {
            Caption = 'Window Start';
            DataClassification = CustomerContent;
        }
        field(107; "Window End"; Time)
        {
            Caption = 'Window End';
            DataClassification = CustomerContent;
        }
        field(108; "Start Time Locked"; Boolean)
        {
            Caption = 'Start Time Locked';
            DataClassification = CustomerContent;
        }
        field(109; "End Time Locked"; Boolean)
        {
            Caption = 'End Time Locked';
            DataClassification = CustomerContent;
        }
        field(110; "Date Locked"; Boolean)
        {
            Caption = 'Date Locked';
            DataClassification = CustomerContent;
        }
        field(111; "Required Hours"; Decimal)
        {
            Caption = 'Required Hours';
            DataClassification = CustomerContent;
            DecimalPlaces = 0 : 2;
            MinValue = 0;
        }
    }

    keys
    {
        key(Key1; "Entry No.")
        {
            Clustered = true;
        }
    }
}
