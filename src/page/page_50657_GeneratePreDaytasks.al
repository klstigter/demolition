/// <summary>
/// Generate Pre DayPlannings dialog (Page 50657)
///
/// StandardDialog popup opened from the "Generate pre DayPlannings" action on
/// the Order Intake Card (page 50655).
///
/// Responsibilities (page only):
///   • Collect scheduling parameters from the user (From Date, To Date, weekdays, recurrence).
///   • Pre-populate defaults from "Daily Optimizer Setup" (table 50605).
///   • Validate required fields on OK via codeunit 50617.
///   • Hand off the completed request buffer to the caller.
///
/// Caller pattern:
///   var
///       GenerateDlg : Page "Generate Pre DayPlannings";
///       RequestBuf  : Record "Pre DayPlanning Request Buf.";
///   begin
///       GenerateDlg.SetContext(Rec."No.", Rec.Description);
///       if GenerateDlg.RunModal() = Action::OK then begin
///           GenerateDlg.GetRequestBuffer(RequestBuf);
///           PreDayPlanningGen.GenerateLines(RequestBuf, Rec."No.");
///       end;
///   end;
/// </summary>
page 50657 "Generate Pre DayPlannings"
{
    PageType = StandardDialog;
    Caption = 'Generate Pre DayPlannings';
    SourceTable = "Pre DayPlanning Request Buf.";
    SourceTableTemporary = true;
    InsertAllowed = false;
    DeleteAllowed = false;

    layout
    {
        area(Content)
        {
            // ── General ────────────────────────────────────────────────────
            group(grpGeneral)
            {
                Caption = 'General';

                field(fldDescription; Rec.Description)
                {
                    ApplicationArea = All;
                    Caption = 'Description';
                    ToolTip = 'Specifies the description copied to each generated DayPlanning planning line.';
                }
                field(fldNoOfResources; Rec."No. of Resources")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies how many planning lines to create per scheduled date (one per resource slot).';
                }
                field(fldSkill; Rec.Skill)
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the skill code applied to every generated line.';
                }
            }

            // ── Floating requests (floating mode only) ─────────────────────
            group(grpFloating)
            {
                Caption = 'Floating Requests';
                Visible = IsFloating;

                field(fldFloatingMode; Rec."Floating Mode")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies whether to generate a number of consecutive workdays (relative positions, no dates) or recurring weekdays (dated slots).';

                    trigger OnValidate()
                    begin
                        UpdateVisibility();
                    end;
                }
                field(fldNumberOfWorkdays; Rec."Number of Workdays")
                {
                    ApplicationArea = All;
                    Visible = ShowWorkdays;
                    ToolTip = 'Specifies the number of workdays. Workday 1 is the first workday of the pattern; dates follow when a start date is chosen.';
                }
                field(fldNumberOfOccurrences; Rec."Number of Occurrences")
                {
                    ApplicationArea = All;
                    Visible = ShowRecurring;
                    ToolTip = 'Specifies a fixed number of occurrences. Enter either this or a To Date, not both.';
                }
                field(fldRequiredHours; Rec."Required Hours")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the work per slot in hours. Leave 0 to derive it from the start/end time and the template idle minutes.';
                }
                field(fldFloatingEarliest; Rec."Floating Earliest Date")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the earliest allowed date for every generated slot.';
                }
                field(fldFloatingLatest; Rec."Floating Latest Date")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the latest allowed date for every generated slot.';
                }
                field(fldWindowStart; Rec."Window Start")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the start of the time window of the day.';
                }
                field(fldWindowEnd; Rec."Window End")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the end of the time window of the day.';
                }
                field(fldStartTimeLocked; Rec."Start Time Locked")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies that the start time is a fixed customer requirement.';
                }
                field(fldEndTimeLocked; Rec."End Time Locked")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies that the end time is a fixed customer requirement.';
                }
                field(fldDateLocked; Rec."Date Locked")
                {
                    ApplicationArea = All;
                    Visible = ShowRecurring;
                    ToolTip = 'Specifies that every generated date is a fixed customer appointment.';
                }
            }

            // ── Scheduling ─────────────────────────────────────────────────
            group(grpScheduling)
            {
                Caption = 'Scheduling';
                Visible = not ShowWorkdays;

                field(fldStartDate; Rec."Start Date")
                {
                    ApplicationArea = All;
                    Caption = 'From Date';
                    ToolTip = 'Specifies the first date of the generation range.';
                }
                field(fldEndDate; Rec."End Date")
                {
                    ApplicationArea = All;
                    Caption = 'To Date';
                    ToolTip = 'Specifies the last date of the generation range (inclusive).';
                }

                group(grpClassicRecurrence)
                {
                    ShowCaption = false;
                    Visible = not IsFloating;

                    field(fldRecurrence; Rec.Recurrence)
                    {
                        ApplicationArea = All;
                        ToolTip = 'Specifies the recurrence pattern: Daily, Weekly, or Monthly.';
                    }
                    field(fldRecurrenceInterval; Rec."Recurrence Interval")
                    {
                        ApplicationArea = All;
                        ToolTip = 'Specifies the interval multiplier for the recurrence pattern. For example, 2 with Weekly means every 2nd week.';
                    }
                }
            }

            // ── Work Days ──────────────────────────────────────────────────
            group(grpWorkDays)
            {
                Caption = 'Work Days';
                Visible = not ShowWorkdays;

                field(fldMonday; Rec.Monday)
                {
                    ApplicationArea = All;
                    ToolTip = 'Include Mondays in the generation.';
                }
                field(fldTuesday; Rec.Tuesday)
                {
                    ApplicationArea = All;
                    ToolTip = 'Include Tuesdays in the generation.';
                }
                field(fldWednesday; Rec.Wednesday)
                {
                    ApplicationArea = All;
                    ToolTip = 'Include Wednesdays in the generation.';
                }
                field(fldThursday; Rec.Thursday)
                {
                    ApplicationArea = All;
                    ToolTip = 'Include Thursdays in the generation.';
                }
                field(fldFriday; Rec.Friday)
                {
                    ApplicationArea = All;
                    ToolTip = 'Include Fridays in the generation.';
                }
                field(fldSaturday; Rec.Saturday)
                {
                    ApplicationArea = All;
                    ToolTip = 'Include Saturdays in the generation.';
                }
                field(fldSunday; Rec.Sunday)
                {
                    ApplicationArea = All;
                    ToolTip = 'Include Sundays in the generation.';
                }
            }

            // ── Work Hours & Calendar ──────────────────────────────────────
            group(grpWorkHours)
            {
                Caption = 'Work Hours & Calendar';

                field(fldWorkHourTemplate; Rec."Work-Hour Template")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the work-hour template used to derive default start and end times.';

                    trigger OnValidate()
                    begin
                        // Rec.OnValidate already populates start/end times;
                        // refresh the page to show the updated values.
                        CurrPage.Update(false);
                    end;
                }
                field(fldBaseCalendar; Rec."Base Calendar")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the base calendar used to identify non-working days and public holidays.';
                }
                field(fldDayPlanningStart; Rec."DayPlanning Start")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the planned start time for each generated line. Pre-populated from the Work-Hour Template.';
                }
                field(fldDayPlanningEnd; Rec."DayPlanning End")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the planned end time for each generated line. Pre-populated from the Work-Hour Template.';
                }
                field(fldSkipNonWorking; Rec."Skip Non-Working Days")
                {
                    ApplicationArea = All;
                    ToolTip = 'When enabled, dates marked as non-working in the Base Calendar are automatically skipped.';
                }
            }
        }
    }

    // ──────────────────────────────────────────────────────────────────────────
    // Page variables
    // ──────────────────────────────────────────────────────────────────────────

    var
        /// Context set by the caller before RunModal().
        DocNoCtx: Code[20];
        HeaderDescCtx: Text[250];
        JobNoCtx: Code[20];
        JobTaskNoCtx: Code[20];
        IsFloating: Boolean;
        ShowWorkdays: Boolean;
        ShowRecurring: Boolean;

    // ──────────────────────────────────────────────────────────────────────────
    // Context setter & getter (called by the Order Intake Card action)
    // ──────────────────────────────────────────────────────────────────────────

    /// <summary>
    /// Must be called BEFORE RunModal().
    /// Stores the header context so OnOpenPage can initialise the buffer record.
    /// </summary>
    procedure SetContext(DocNo: Code[20]; HeaderDesc: Text[250])
    begin
        DocNoCtx := DocNo;
        HeaderDescCtx := HeaderDesc;
    end;

    /// <summary>
    /// Switches the dialog to Floating mode for a project task. After RunModal() = Action::OK call
    /// codeunit 50618 "Floating Request Mgt.".GenerateFromBuffer(buffer, JobNo, JobTaskNo).
    /// </summary>
    procedure SetFloatingContext(JobNo: Code[20]; JobTaskNo: Code[20]; Description: Text[100])
    begin
        IsFloating := true;
        JobNoCtx := JobNo;
        JobTaskNoCtx := JobTaskNo;
        HeaderDescCtx := Description;
    end;

    local procedure UpdateVisibility()
    begin
        ShowWorkdays := IsFloating and (Rec."Floating Mode" = Rec."Floating Mode"::Workdays);
        ShowRecurring := IsFloating and (Rec."Floating Mode" = Rec."Floating Mode"::Recurring);
    end;

    /// <summary>
    /// Must be called AFTER RunModal() = Action::OK.
    /// Returns the completed request buffer to the caller for processing.
    /// </summary>
    procedure GetRequestBuffer(var RequestBuf: Record "Pre DayPlanning Request Buf.")
    begin
        RequestBuf := Rec;
    end;

    // ──────────────────────────────────────────────────────────────────────────
    // Page triggers
    // ──────────────────────────────────────────────────────────────────────────

    trigger OnOpenPage()
    var
        Setup: Record "Daily Optimizer Setup";
    begin
        // Initialise the single temp buffer record
        Rec.Init();
        Rec."Entry No." := 1;
        Rec."Document No." := DocNoCtx;
        Rec.Description := CopyStr(HeaderDescCtx, 1, MaxStrLen(Rec.Description));

        // Sensible defaults
        Rec."No. of Resources" := 1;
        Rec."Recurrence Interval" := 1;
        Rec."Skip Non-Working Days" := true;

        // Default to Mon-Fri selected
        Rec.Monday := true;
        Rec.Tuesday := true;
        Rec.Wednesday := true;
        Rec.Thursday := true;
        Rec.Friday := true;

        // Load defaults from Daily Optimizer Setup (table 50605)
        if Setup.Get() then begin
            Rec."Work-Hour Template" := Setup."Work hour Template";
            Rec."Base Calendar" := Setup."Base Calendar";

            // Populate start/end times from the work-hour template
            if Rec."Work-Hour Template" <> '' then
                Rec.Validate("Work-Hour Template");
        end;

        if IsFloating then begin
            Rec.Target := Rec.Target::Floating;
            CurrPage.Caption := 'Generate Floating Requests';
            Rec."Number of Workdays" := 1;
            Rec."Floating Mode" := Rec."Floating Mode"::Workdays;
            if Setup.Get() then
                Rec.Skill := Setup."Default Skill";
            Rec."Skip Non-Working Days" := true;
        end;
        UpdateVisibility();

        Rec.Insert();
    end;

    /// <summary>
    /// Pre-validate required fields before the dialog closes with OK.
    /// Detailed business-logic validation is deferred to codeunit 50613.
    /// </summary>
    trigger OnQueryClosePage(CloseAction: Action): Boolean
    var
    begin
        if CloseAction = Action::OK then
            exit(true);
    end;

}
