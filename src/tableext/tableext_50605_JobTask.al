tableextension 50605 "Job Task ext" extends "Job Task"
{
    fields
    {
        field(50500; "Project Manager"; Code[50])
        {
            DataClassification = ToBeClassified;
            Caption = 'Project Manager';
            ToolTip = 'Specifies the person who is assigned to manage the project task.';
            tableRelation = "User Setup";
        }

        field(50505; "Work Hour Template"; Code[20])
        {
            DataClassification = ToBeClassified;
            Caption = 'Work Hour Template';
            TableRelation = "Work-Hour Template";
        }

        #region Transfer from Work Order

        field(50509; "Long Description"; blob)
        {
            Caption = 'Long Description';
            DataClassification = CustomerContent;
        }

        field(50511; "Deadline Date"; Date) //Transfer from Work Order
        {
            Caption = 'Deadline Date';
            DataClassification = CustomerContent;
        }

        field(50512; "Placeholder Date"; Date) //Transfer from Work Order
        {
            Caption = 'Placeholder Date';
            DataClassification = CustomerContent;
        }

        field(50513; Closed; Boolean) //Transfer from Work Order
        {
            Caption = 'Closed';
            DataClassification = CustomerContent;
        }

        field(50514; "Closed Date"; Date) //Transfer from Work Order
        {
            Caption = 'Closed Date';
            DataClassification = CustomerContent;
        }

        field(50515; "Closed Reason Code"; Code[20]) //Transfer from Work Order
        {
            Caption = 'Closed Reason Code';
            DataClassification = CustomerContent;
        }

        #endregion

        field(50521; VisualBarStartDate; Date)
        {
            DataClassification = ToBeClassified;
            Caption = 'Visual Bar Start Date';
            ToolTip = 'Specifies the start date for the project task. The date is based on the date on the related project planning line.';
            trigger OnValidate()
            begin
                CalculateDuration();
                // Deliberately NOT wired to DayPlanningPeriodSyncMgt.HandleJobTaskPeriodChange here.
                // "Visual Bar Start Date"/"Visual Bar End Date" are Editable = false on page 50618 "Opti
                // Job Task Card" — the only user-facing way to change them from the Card is the
                // AssistEdit action, which runs report 50601 "Job Task Visual Bar Date Updater". That
                // report already calls DayPlanningPeriodSyncMgt.ShowPreview() itself on OnPostReport
                // and assigns the new dates via direct field assignment (not Validate()), so the
                // Job Task Card period-change path is already fully wired without this trigger.
                // Re-enabling this call would ALSO fire for the two other call sites that DO call
                // .Validate(VisualBarEndDate/VisualBarStartDate, ...) directly: the former demo data generator
                // (bulk/unattended generation) and codeunit_50610_DayPlanningMgt's own
                // CreateDayPlanning (pattern-driven Job Task end-date sync, called right after the
                // Day Planning lines it derives dates from were just generated) — both would then
                // unexpectedly pop up the blocking preview dialog for what are internal housekeeping
                // updates, not a user-initiated period change. Leave commented out.
                // if not DayPlanningPeriodSyncMgt.HandleJobTaskPeriodChange(Rec, xRec.VisualBarStartDate, xRec.PlannedEndDate, true) then begin
                //     Rec.VisualBarStartDate := xRec.VisualBarStartDate;
                //     Rec.Duration := xRec.Duration;
                // end;
            end;
        }
        field(50522; VisualBarEndDate; Date)
        {
            DataClassification = ToBeClassified;
            Caption = 'Visual Bar End Date';
            ToolTip = 'Specifies the end date for the project task. The date is based on the date on the related project planning line.';
            trigger OnValidate()
            begin
                CalculateDuration();
                // See the matching comment on VisualBarStartDate's OnValidate above — same reasoning.
                // if not DayPlanningPeriodSyncMgt.HandleJobTaskPeriodChange(Rec, xRec.VisualBarStartDate, xRec.VisualBarEndDate, true) then begin
                //     Rec.VisualBarEndDate := xRec.VisualBarEndDate;
                //     Rec.Duration := xRec.Duration;
                //     if GuiAllowed then
                //         Message('Period change was cancelled. Visual Bar Start and End Date reverted to %1 - %2', Rec.VisualBarStartDate, Rec.VisualBarEndDate);
                // end;
            end;
        }
        field(50523; "Start Time"; Time)
        {
            DataClassification = ToBeClassified;

            trigger OnValidate()
            begin
                CheckOverlap();
                //CalculateNonWorkingHours();
            end;
        }
        field(50524; "End Time"; Time)
        {
            DataClassification = ToBeClassified;

            trigger OnValidate()
            begin
                CheckOverlap();
                //CalculateNonWorkingHours();
            end;
        }

        field(50025; "Scheduling Type"; Enum "SchedulingType")
        {
            DataClassification = ToBeClassified;
            Caption = 'Scheduling Type';
            ToolTip = 'Specifies the scheduling type for the project task. The scheduling type is based on the scheduling type on the related project planning line.';
        }
        field(50530; "Estimated Hours"; Integer)
        {
            DataClassification = ToBeClassified;
            Caption = 'Estimated Hours';
        }

        field(50531; "Duration"; Integer)
        {
            DataClassification = ToBeClassified;
            Caption = 'Duration';
            MinValue = 0;

            trigger OnValidate()
            var
                durationTxt: Text;
                durationLbl: Label '<%1D>';
            begin
                if (VisualBarStartDate <> 0D) and (Duration >= 1) then begin
                    if Duration = 1 then
                        VisualBarEndDate := VisualBarStartDate
                    else begin
                        durationTxt := StrSubstNo(durationLbl, Duration - 1);
                        VisualBarEndDate := CalcDate(durationTxt, VisualBarStartDate);
                    end;
                end else
                    Duration := 0;
            end;
        }

        field(50601; Progress; Integer)
        {
            DataClassification = ToBeClassified;
            Caption = 'Progress (%)';
            MinValue = 0;
            MaxValue = 100;
        }

        field(50603; "Non Active"; Boolean)
        {
            DataClassification = ToBeClassified;
        }

        field(50620; "Constraint Type"; Enum "Job Task Constraint Type")
        {
            DataClassification = CustomerContent;
            Caption = 'Planning Constraint Type';
            ToolTip = 'Specifies the scheduling constraint (ASAP, ALAP, SNET, SNLT, etc.) for the planning engine.';
            InitValue = ASAP;

            trigger OnValidate()
            begin
                UpdateConstraintCalcDates();
            end;
        }
        field(50621; "Constraint Date"; Date)
        {
            DataClassification = CustomerContent;
            Caption = 'Planning Constraint Date';
            ToolTip = 'Specifies the date associated with the selected planning constraint type.';

            trigger OnValidate()
            begin
                UpdateConstraintCalcDates();
            end;
        }
        field(50622; "Max Duration"; Integer)
        {
            DataClassification = CustomerContent;
            Caption = 'Max Duration (Days)';
            ToolTip = 'Specifies the maximum duration for the project task.';

            trigger OnValidate()
            begin
                UpdateConstraintCalcDates();
            end;
        }
        field(50625; "Earliest Start Date"; Date)
        {
            DataClassification = CustomerContent;
            Caption = 'Earliest Start Date';
            ToolTip = 'Specifies the earliest date work on the whole task may start. It applies together with the planning constraint.';
        }
        field(50626; "Latest Finish Date"; Date)
        {
            DataClassification = CustomerContent;
            Caption = 'Latest Finish Date';
            ToolTip = 'Specifies the latest date work on the whole task may finish. It applies together with the planning constraint.';
        }
        field(50627; "Floating Outstanding Count"; Integer)
        {
            Caption = 'Floating Outstanding Count';
            FieldClass = FlowField;
            CalcFormula = count("Floating Request" where("Job No." = field("Job No."), "Job Task No." = field("Job Task No."), Status = const(Outstanding)));
            Editable = false;
        }
        field(50628; "Floating Accepted Count"; Integer)
        {
            Caption = 'Floating Accepted Count';
            FieldClass = FlowField;
            CalcFormula = count("Floating Request" where("Job No." = field("Job No."), "Job Task No." = field("Job Task No."), Status = const(Accepted)));
            Editable = false;
        }
        field(50623; "Constraint Calc. - Start Date"; Date)
        {
            DataClassification = CustomerContent;
        }
        field(50624; "Constraint Calc. - End Date"; Date)
        {
            DataClassification = CustomerContent;
        }

        field(50660; Depth; Decimal)
        {
            DataClassification = ToBeClassified;
        }
        field(50670; IsBoor; Boolean)
        {
            DataClassification = ToBeClassified;
        }

        field(50680; "Job View Type"; Enum "Job View Type")
        {
            FieldClass = FlowField;
            CalcFormula = lookup("Job"."Job View Type" where("No." = Field("Job No.")));
            Editable = false;
        }

        field(50690; "Total Assigned Hours"; Decimal)
        {
            FieldClass = FlowField;
            CalcFormula = sum("Day Planning"."Assigned Hours" where("Job No." = field("Job No."), "Job Task No." = field("Job Task No."), "Plan Date" = field("Planning Date Filter")));
            BlankNumbers = BlankZero;
            Editable = false;
        }
        field(50691; "Total Requested Hours"; Decimal)
        {
            FieldClass = FlowField;
            CalcFormula = sum("Day Planning"."Requested Hours" where("Job No." = field("Job No."), "Job Task No." = field("Job Task No."), "Plan Date" = field("Planning Date Filter")));
            BlankNumbers = BlankZero;
            Editable = false;
        }
        field(50692; "Total Realized Hours"; Decimal)
        {
            FieldClass = FlowField;
            CalcFormula = sum("Day Planning"."Realized Hours" where("Job No." = field("Job No."), "Job Task No." = field("Job Task No."), "Plan Date" = field("Planning Date Filter")));
            BlankNumbers = BlankZero;
            Editable = false;
        }
        field(50700; "Total Day Plannings"; Integer)
        {
            FieldClass = FlowField;
            CalcFormula = count("Day Planning" where("Job No." = field("Job No."), "Job Task No." = field("Job Task No."), "Plan Date" = field("Planning Date Filter")));
            BlankNumbers = BlankZero;
            Editable = false;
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

    trigger OnAfterInsert()
    var
        Job: Record Job;
    begin
        if Job.Get(Rec."Job No.") then begin
            Rec."Job View Type" := Job."Job View Type";
            Rec.Modify();
        end;
    end;

    var
        DayPlanningMgt: Codeunit "Day Plannings Mgt.";
        // DayPlanningPeriodSyncMgt: Codeunit "DayPlanning Period Sync Mgt.";
        Job: Record Job;

    /// <summary>
    /// Recalculates "Duration" as the inclusive calendar-day count between PlannedStartDate and
    /// PlannedEndDate. This intentionally applies to every "Scheduling Type" value - the case
    /// statement this replaced only had FixedDuration/FixedWork branches, both with byte-for-byte
    /// identical bodies, and no fallback - so any other value (e.g. FixedUnits, which has never
    /// been implemented here or in codeunit 50613's GetSchedulingTypeText) silently left Duration
    /// stale (never recalculated) instead of erroring or defaulting. That was a real stale-data
    /// bug, not just a missing feature: report 50600's RepairJobTaskPlannedPeriodOnAllJobTasks
    /// widened a Job Task's PlannedEndDate but Duration never moved, because that Job Task's
    /// Scheduling Type fell through this case with no matching branch. If a future Scheduling Type
    /// genuinely needs different Duration semantics, branch on "Scheduling Type" here explicitly -
    /// but don't reintroduce a case with no fallback, since that's exactly how this bug happened.
    /// </summary>
    /// <summary>Derived only from the Floating Request records of this task; unrelated Day Planning work does not count.</summary>
    procedure GetFloatingPlanningStatus(): Enum "Floating Planning Status"
    begin
        Rec.CalcFields("Floating Outstanding Count", "Floating Accepted Count");
        case true of
            (Rec."Floating Outstanding Count" > 0) and (Rec."Floating Accepted Count" > 0):
                exit("Floating Planning Status"::"Partially Accepted");
            Rec."Floating Outstanding Count" > 0:
                exit("Floating Planning Status"::Floating);
            Rec."Floating Accepted Count" > 0:
                exit("Floating Planning Status"::Accepted);
        end;
        exit("Floating Planning Status"::" ");
    end;

    procedure CalculateDuration()
    begin
        if (VisualBarStartDate = 0D) or (VisualBarEndDate = 0D) then begin
            rec.Duration := 0;
            exit;
        end;
        if VisualBarEndDate < VisualBarStartDate then
            error('Planned End Date cannot be before Planned Start Date!');

        rec.Duration := VisualBarEndDate - VisualBarStartDate + 1;
        if rec.Duration < 0 then
            error('Duration cannot be negative!');
    end;

    /// <summary>
    /// Recalculates and persists "Constraint Calc. - Start Date"/"Constraint Calc. - End Date"
    /// from "Constraint Type"/"Constraint Date"/"Max Duration" - called from each of those three
    /// fields' OnValidate trigger so the calc fields never go stale relative to their inputs.
    /// Finish-anchored types (ALAP, FNET, FNLT, MFO) anchor on Finish = Constraint Date and compute
    /// Start backward; start-anchored types (ASAP, SNET, SNLT, MSO) anchor on Start = Constraint
    /// Date and compute Finish forward. Left blank (0D/0D) when Constraint Date or Max Duration
    /// isn't populated - "Constraint Type" always has a value (InitValue = ASAP), so it's not a
    /// reliable "is a constraint populated" signal on its own.
    /// </summary>
    local procedure UpdateConstraintCalcDates()
    begin
        Rec."Constraint Calc. - Start Date" := 0D;
        Rec."Constraint Calc. - End Date" := 0D;
        if (Rec."Constraint Date" = 0D) or (Rec."Max Duration" <= 0) then
            exit;
        case Rec."Constraint Type" of
            Rec."Constraint Type"::ALAP,
            Rec."Constraint Type"::FNET,
            Rec."Constraint Type"::FNLT,
            Rec."Constraint Type"::MFO:
                begin
                    Rec."Constraint Calc. - End Date" := Rec."Constraint Date";
                    Rec."Constraint Calc. - Start Date" := CalcDate(StrSubstNo('<-%1D>', Rec."Max Duration" - 1), Rec."Constraint Calc. - End Date");
                end;
            Rec."Constraint Type"::ASAP,
            Rec."Constraint Type"::SNET,
            Rec."Constraint Type"::SNLT,
            Rec."Constraint Type"::MSO:
                begin
                    Rec."Constraint Calc. - Start Date" := Rec."Constraint Date";
                    Rec."Constraint Calc. - End Date" := CalcDate(StrSubstNo('<+%1D>', Rec."Max Duration" - 1), Rec."Constraint Calc. - Start Date");
                end;
        end;
    end;

    procedure CheckDataLimitations()
    var
        MinDayPlanningDate: Date;
        MaxDayPlanningDate: Date;
        JobStartDate: Date;
        JobEndDate: Date;
        Err01Lbl: Label 'Start en End Date overlaped!';
        Err02Lbl: Label 'Day Plannings exist before Planned Start Date!';
        Err03Lbl: Label 'Day Plannings exist after Planned End Date!';
    begin
        DayPlanningMgt.GetDateRange(Rec."Job No.", Rec."Job Task No.", MinDayPlanningDate, MaxDayPlanningDate);
        JobStartDate := 0D;
        JobEndDate := DMY2Date(31, 12, 2999);
        if (VisualBarStartDate <> 0D) then begin
            JobStartDate := VisualBarStartDate;
        end;
        if (VisualBarEndDate <> 0D) then begin
            JobEndDate := VisualBarEndDate;
        end;
        if HasOverlap(JobStartDate, JobEndDate) then
            error(Err01Lbl);
        if HasOverlap(JobStartDate, MinDayPlanningDate) then
            error(Err02Lbl);
        if HasOverlap(MaxDayPlanningDate, JobEndDate) then
            error(Err03Lbl);
    end;

    local procedure HasOverlap(DTstart: Date; DTend: Date): Boolean
    begin
        if DTstart = 0D then
            exit(false);
        if DTend = 0D then
            exit(false);
        exit(DTstart > DTend);
    end;

    local procedure CheckOverlap()
    begin
        CheckOverlap(True);
    end;

    local procedure CheckOverlap(TryCreateDayLines: Boolean) HasOverlap: Boolean
    var
        DT: Date;
        DTstart: DateTime;
        DTend: DateTime;
    begin
        DTstart := 0DT;
        DTend := CreateDateTime(DMY2Date(31, 12, 2999), Time);
        if TryCreateDayLines then
            if (rec.VisualBarStartDate = 0D) or (rec."Start Time" = 0T)
                        or (rec.VisualBarEndDate = 0D) or (rec."End Time" = 0T) then
                error('Start and End Planning Date and Time must be set to create Day Lines!');
        if (VisualBarStartDate <> 0D) and ("Start Time" <> 0T) then begin
            DT := VisualBarStartDate;
            DTstart := CreateDateTime(DT, "Start Time");
        end;
        if (VisualBarEndDate <> 0D) and ("End Time" <> 0T) then begin
            DT := VisualBarEndDate;
            DTend := CreateDateTime(DT, "End Time");
        end;
        if DTstart > DTend then
            if not TryCreateDayLines then
                error('Datetime overlaped!')
            else begin
                exit(true);
            end;
    end;



    procedure StartEndLimitations(TryCreateDayLines: Boolean) hasOverlap: Boolean
    var
    begin
        GetJob();
        IF TryCreateDayLines THEN begin
            IF CheckOverlap(TryCreateDayLines) then begin
                StartEndLimitations(false); //try to fix
                exit(true);
            end;
        end else
            CheckOverlap(false);
        if TryCreateDayLines or (FieldNo(VisualBarStartDate) = CurrFieldNo) then begin
            if (Job."Starting Date" <> 0D) and (Rec.VisualBarStartDate < job."Starting Date") then begin
                if TryCreateDayLines then
                    error('Start Planning Date cannot be earlier than Job Starting Date %1', job."Starting Date");
                Rec.VisualBarStartDate := job."Starting Date";
                if GuiAllowed then
                    Message('Start Planning Date adjusted to Job Starting Date limit.');
            end;
            if (job."Starting Date" <> 0D) and (job."Ending Date" < Rec.VisualBarStartDate) then begin
                if TryCreateDayLines then
                    error('Start Planning Date cannot be later than Job Ending Date %1', job."Ending Date");
                Rec.VisualBarStartDate := job."Ending Date";
                if GuiAllowed then
                    Message('Start Planning Date adjusted to Job Ending Date limit.');
            end;
        end;
        if TryCreateDayLines or (FieldNo(VisualBarEndDate) = CurrFieldNo) then begin
            if (job."Ending Date" <> 0D) and (Rec.VisualBarEndDate > job."Ending Date") then begin
                if TryCreateDayLines then
                    error('End Planning Date cannot be later than Job Ending Date %1', job."Ending Date");
                Rec.VisualBarEndDate := job."Ending Date";
                if GuiAllowed then
                    Message('End Planning Date adjusted to Job Ending Date limit.');
            end;
            if (job."Ending Date" <> 0D) and (job."Starting Date" > Rec.VisualBarEndDate) then begin
                if TryCreateDayLines then
                    error('End Planning Date cannot be earlier than Job Starting Date %1', job."Starting Date");
                Rec.VisualBarEndDate := job."Starting Date";
                if GuiAllowed then
                    Message('End Planning Date adjusted to Job Starting Date limit.');
            end;
        end;
    end;

    local procedure GetJob()
    begin
        if job."No." <> Rec."Job No." then
            job.Get(Rec."Job No.");
    end;

    procedure GetNextCustomerTaskNo(CustNo: Code[20]): Code[20]
    var
        JobTaskRec: Record "Job Task";
        CstN: Code[14];
    begin
        JobTaskRec.SetRange("Job No.", CustNo);
        if JobTaskRec.FindLast() then
            exit(IncStr(JobTaskRec."Job Task No."))
        else begin
            CstN := CopyStr(CustNo, 1, 14);
            exit(CstN + '-0001'); //become error if there is record -10, because FindLast record is -9 (not -10), and increament will be -10 which is conflict with existing record.
        end;
    end;

    procedure SetDescription(pDescBody: Text)
    var
        OutStream: OutStream;
    begin
        Rec."Long Description".CreateOutStream(OutStream);
        OutStream.WriteText(pDescBody);
        if ExistsInDb() then
            Rec.Modify(); // new unsaved record: blob is saved by the page's own insert
    end;

    local procedure ExistsInDb(): Boolean
    var
        JobTask: Record "Job Task";
    begin
        if (Rec."Job No." = '') or (Rec."Job Task No." = '') then
            exit(false);
        exit(JobTask.Get(Rec."Job No.", Rec."Job Task No."));
    end;

    procedure GetDescription(): Text
    var
        InStream: InStream;
        DescText: Text;
    begin
        DescText := '';
        Rec.CalcFields("Long Description");
        if Rec."Long Description".HasValue() then begin
            Rec."Long Description".CreateInStream(InStream);
            InStream.ReadText(DescText);
        end;
        exit(DescText);
    end;
}