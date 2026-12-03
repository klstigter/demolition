page 50630 "Day Plannings"
{
    PageType = List;
    ApplicationArea = All;
    UsageCategory = Lists;
    SourceTable = "Day Planning";
    Caption = 'Day Plannings';
    CardPageId = "Day Planning Card Opt";
    //Editable = false;
    DelayedInsert = true;
    layout
    {
        area(Content)
        {
            Group(JobFilter)

            {
                Caption = 'Filters';
                Visible = ShowFIlters;
                field("Job No. Filter"; GetJobNoFilterText())
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the job number to filter on.';
                    Visible = Not ShowJob;
                    Editable = false;
                }
                field("Job Task No. Filter"; GetJobTaskNoFilterText())
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the job task number to filter on.';
                    Visible = Not ShowJobTask;
                    Editable = false;
                }
                field("No. Filter"; GetResourceNoFilterText())
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the resource number to filter on.';
                    Visible = Not ShowResource;
                    Editable = false;
                }
                field("Skill Filter"; GetSkillFilterText())
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the skill to filter on.';
                    Visible = Not ShowSkill;
                    Editable = false;
                }
                field("Plan Status Filter"; GetPlanStatusFilterText())
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the planning status to filter on.';
                    Visible = Not ShowPlanStatus;
                    Editable = false;
                }

            }
            repeater(Lines)
            {
                field(JobNoDisplay; JobNoDisplay)
                {
                    ApplicationArea = All;
                    Caption = 'Job No.';
                    ToolTip = 'Specifies the job number.';
                    Visible = ShowJob;
                    Editable = false;
                }
                field(JobTaskNoDisplay; JobTaskNoDisplay)
                {
                    ApplicationArea = All;
                    Caption = 'Job Task No.';
                    ToolTip = 'Specifies the job task number.';
                    Visible = ShowJobTask;
                    Editable = false;
                }
                field(DayLineNo; Rec."Day Line No.")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the line number for this day task.';
                    StyleExpr = StyleStr;
                    visible = false;
                }
                field("Day No."; Rec."Day No.")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the day number in the sequence.';
                    Caption = 'Day No.';
                    visible = false;
                }
                field("Plan Status"; Rec."Plan Status")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the planning status of this day task.';
                    StyleExpr = StyleStr;
                }
                field("Data Owner"; Rec."Data Owner")
                {
                    Caption = 'Data Owner';
                    StyleExpr = StyleStr;
                }
                field("Task Date"; Rec."Plan Date")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the date of this day task.';
                    StyleExpr = StyleStr;
                    Caption = 'Plan Date';
                }
                field("Work Order No."; Rec."Order Intake No.")
                {
                    ApplicationArea = All;
                }
                field(skill; Rec.skill)
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the skill associated with the resource.';
                    StyleExpr = StyleStr;
                    Visible = ShowSkill;
                }
                field("Sequence No."; Rec."Sequence No.")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the sequence number for this day task.';
                    StyleExpr = StyleStr;
                }
                field("Assigned Pool Resource No."; Rec."Assigned Pool Resource No.")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the pool resource number.';
                    StyleExpr = StyleStr;
                }

                field("Assigned Resource No."; Rec."Assigned Resource No.")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the number of the assigned resource.';
                    StyleExpr = StyleStr;
                    Visible = ShowResource;
                }

                field("Assigned Hours"; Rec."Assigned Hours")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the number of assigned hours for this day task, calculated automatically based on start and end times.';
                    Editable = true;
                    StyleExpr = StyleStr;
                }
                field("Start Time Assigned"; Rec."Start Time Assigned")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the start time for this day.';
                    StyleExpr = StyleStr;
                }
                field("End Time Assigned"; Rec."End Time Assigned")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the end time for this day.';
                    StyleExpr = StyleStr;
                }
                field("Non Working Minutes Assigned"; Rec."Idle Minutes Assigned")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the non-working minutes within the task period.';
                    StyleExpr = StyleStr;
                }

                field("Total Assigned Hours"; TotAssignedHours)
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the total number of assigned hours for this day task, calculated automatically based on all related day plannings.';
                    Editable = false;
                    StyleExpr = StyleStr;
                    trigger OnDrillDown()
                    var
                        DayPlanning: Page "Day Plannings";
                        DayPlanningRec: Record "Day Planning";
                    begin
                        if rec."Assigned Resource No." = '' then
                            exit;
                        DayPlanningRec.setrange("Assigned Resource No.", Rec."Assigned Resource No.");
                        DayPlanningRec.SetRange("Plan Date", Rec."Plan Date");
                        DayPlanning.SetTableView(DayPlanningRec);
                        DayPlanning.RunModal();
                    end;
                }
                field("Worked Hours"; Rec."Worked Hours")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the actual worked hours for this day task.';
                    Editable = true;
                    StyleExpr = StyleStr;
                }
                field("Requested Pool Resource No."; Rec."Requested Pool Resource No.")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the pool resource number.';
                    StyleExpr = StyleStr;
                }
                field("Requested Resource No."; Rec."Requested Resource No.")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the number of the requested resource.';
                    StyleExpr = StyleStr;
                    Visible = ShowResource;
                }
                field("Start Time Requested"; Rec."Start Time Requested")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the start time for this day task.';
                    StyleExpr = StyleStr;
                }
                field("End Time Requested"; Rec."End Time Requested")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the end time for this day task.';
                    StyleExpr = StyleStr;
                }
                field("Non Working Minutes Requested"; Rec."Idle Minutes Requested")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the non-working minutes within the task period.';
                    StyleExpr = StyleStr;
                }
                field("Requested Hours"; Rec."Requested Hours")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the number of requested hours for this day task, calculated automatically based on start and end times.';
                    Editable = false;
                    StyleExpr = StyleStr;
                }

                field(Capacity; Rec.Capacity)
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the capacity available for this day task.';
                    Editable = false;
                    StyleExpr = StyleStr;
                }
                field("Unit of Measure Code"; Rec."Unit of Measure Code")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the unit of measure code.';
                    StyleExpr = StyleStr;
                    Visible = false;
                }

                field("Start Time Realized"; Rec."Start Time Realized")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the start time for this day.';
                    StyleExpr = StyleStr;
                }
                field("End Time Realized"; Rec."End Time Realized")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the end time for this day.';
                    StyleExpr = StyleStr;
                }
                field("Realized Hours"; Rec."Realized Hours")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the number of realized hours for this day task, calculated automatically based on start and end times.';
                    Editable = true;
                    StyleExpr = StyleStr;
                }


                field(Fulfilled; StyleStr)
                {
                    ApplicationArea = All;
                    ToolTip = 'Indicates whether the day task has fulfilled the required capacity.';
                    Editable = false;
                }
                field("Resource Group No."; Rec."Resource Group No.")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the resource group number.';
                    StyleExpr = StyleStr;
                }
                field("Pool Resource Name"; Rec."Pool Resource Name")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the pool resource name.';
                    Editable = false;
                    StyleExpr = StyleStr;
                }

                field("Vendor No."; Rec."Vendor No.")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the vendor number.';
                    StyleExpr = StyleStr;
                }
                field("Vendor Name"; Rec."Vendor Name")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the vendor name.';
                    StyleExpr = StyleStr;
                }
                field(Description; Rec.Description)
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the description.';
                    StyleExpr = StyleStr;
                }
                field("Requested Leader"; Rec."Requested Leader")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the leader for this day task.';
                }
                field("Requested Team Leader"; Rec."Requested Team Leader")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the team leader for this day task.';
                }
                field("Assigned Leader"; Rec."Assigned Leader")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the leader for this day task.';
                }
                field("Assigned Team Leader"; Rec."Assigned Team Leader")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the team leader for this day task.';
                }
                field("Work Type Code"; Rec."Work Type Code")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the work type code.';
                    StyleExpr = StyleStr;
                }

                field(Posted; Rec.Posted)
                {
                    ApplicationArea = All;
                    ToolTip = 'Indicates whether the day task has been posted.';
                    Editable = false;
                    StyleExpr = StyleStr;
                }
                field("Job Ledger Entry No."; Rec."Job Entry No.")
                {
                    ApplicationArea = All;
                    ToolTip = 'Link to the job ledger entry number.';
                    Editable = false;
                    StyleExpr = StyleStr;
                }
                field("Job Resource No."; Rec."Resource Entry No.")
                {
                    ApplicationArea = All;
                    ToolTip = 'Link to the resource ledger entry number.';
                    Editable = false;
                    StyleExpr = StyleStr;
                }
                field("Project Manager Status"; Rec."Project Manager Status")
                {
                    ApplicationArea = All;
                }
                field("Planner Status"; Rec."Planner Status")
                {
                    ApplicationArea = All;
                }
                field("Vendor Status"; Rec."Vendor Status")
                {
                    ApplicationArea = All;
                }
                field("Approved Project Manager"; Rec."Approved Project Manager")
                {
                    ApplicationArea = All;
                }
                field(SystemId; Rec.SystemId)
                {
                    ApplicationArea = All;
                    Caption = 'System Id';
                    ToolTip = 'Specifies the system ID of the day planning, as used by the APIs.';
                    Editable = false;
                }
            }
        }
        area(FactBoxes)
        {
            part(DayPlanningInfo; "Day Planning Info FactBox")
            {
                ApplicationArea = All;
                SubPageLink = "Plan Date" = field("Plan Date"),
                              "Day Line No." = field("Day Line No."),
                              "Job No." = field("Job No."),
                              "Job Task No." = field("Job Task No.");
            }
            part(ResourceSkills; "Resource Skills FactBox Part")
            {
                ApplicationArea = All;
                Caption = 'Resource Skills';
                SubPageLink = Type = const(Resource), "No." = field("Assigned Resource No.");
            }
            part(ResourceCapacity; "Res. Capacity FactBox Part")
            {
                ApplicationArea = All;
                Caption = 'Resource Capacity';
                SubPageLink = "Resource No." = field("Assigned Resource No."),
                              Date = field("Plan Date");
            }
        }
    }

    actions
    {
        area(Promoted)
        {
            actionref(CopyRequestedToAssigned_Promoted; CopyRequestedToAssigned) { }
            actionref(SendToProjectManager_Promoted; SendToProjectManager) { }
            actionref(ApplyTemplate_Promoted; ApplyTemplate) { }
            actionref(ShowStyleReason_Promoted; ShowStyleReason) { }
            Group(Visuals_Ref)
            {
                Caption = 'Planning';
                ShowAs = SplitButton;
                Image = Planning;
                actionref("Calender (Visual) actionref"; "Resource Calender (Visual)") { }
                actionref("Scheduler (Visual) actionref"; "Resource Scheduler (Visual)") { }
                actionref("DayPlannings (Visual) actionref"; "Task Scheduler (Visual)") { }
                actionref("Capacity actionref"; "Capacity (Visual)") { }
            }
        }

        area(Processing)
        {

            action(RefreshDayPlanning)
            {
                ApplicationArea = All;
                Caption = 'Refresh Day Planning';
                ToolTip = 'Refreshes the day planning lines.';
                Image = Refresh;
                Visible = false;
                trigger OnAction()
                begin
                    CurrPage.Update(false);
                end;
            }
            action(CopyRequestedToAssigned)
            {
                Caption = 'Accept Requested';
                ApplicationArea = All;
                tooltip = 'Copies the requested resource and hours to the assigned resource and hours for the selected day planning line.';
                shortcutkey = 'Alt+C';
                Image = Copy;

                trigger OnAction()
                var
                    DayPlanning: Record "Day Planning";
                    n: Integer;
                    Lbl: Label '%1 day planning lines have been copied from requested to assigned.';
                begin
                    CurrPage.SetSelectionFilter(DayPlanning);
                    if DayPlanning.FindSet() then
                        repeat
                            DayPlanning.CopyRequestedToAssigned();
                            n += 1;
                        until DayPlanning.Next() = 0;
                    message(Lbl, n);
                end;
            }
            action(SendToProjectManager)
            {
                Caption = 'Send to Project Manager';
                ApplicationArea = All;
                ToolTip = 'Changes the data owner of the selected day planning lines from Planner to Project Manager. Lines with another data owner are skipped.';
                Image = SendTo;

                trigger OnAction()
                var
                    DayPlanning: Record "Day Planning";
                    Sent: Integer;
                    Skipped: Integer;
                    SentLbl: Label '%1 day planning line(s) sent to the Project Manager, %2 skipped.', Comment = '%1 = number of lines sent, %2 = number of lines skipped';
                    NothingToSendLbl: Label 'Nothing was sent: none of the selected day planning lines has Data Owner Planner.';
                begin
                    CurrPage.SetSelectionFilter(DayPlanning);
                    if DayPlanning.FindSet() then
                        repeat
                            if DayPlanning."Data Owner" = DayPlanning."Data Owner"::Planner then begin
                                DayPlanning.SendToProjectManager();
                                Sent += 1;
                            end else
                                Skipped += 1;
                        until DayPlanning.Next() = 0;
                    if Sent = 0 then
                        Message(NothingToSendLbl)
                    else
                        Message(SentLbl, Sent, Skipped);
                    CurrPage.Update(false);
                end;
            }
            action(ApplyTemplate)
            {
                Caption = 'Apply Start/Time based Template';
                ApplicationArea = All;
                ToolTip = 'Applies the Work-Hour Template of the project task (else the Optimizer Setup) to the selected lines: Default Start Time and that weekday''s hours, on Requested and Assigned.';
                Image = Apply;

                trigger OnAction()
                var
                    DayPlanning: Record "Day Planning";
                    DayPlanningsMgt: Codeunit "Day Plannings Mgt.";
                    Reason: Text;
                    Applied: Integer;
                    Skipped: Integer;
                    ResultLbl: Label '%1 day planning line(s) updated, %2 skipped.\Last reason: %3';
                begin
                    CurrPage.SetSelectionFilter(DayPlanning);
                    if DayPlanning.FindSet() then
                        repeat
                            if DayPlanningsMgt.ApplyTemplateTimes(DayPlanning, Reason) then
                                Applied += 1
                            else
                                Skipped += 1;
                        until DayPlanning.Next() = 0;
                    if Skipped = 0 then
                        Message('%1 day planning line(s) updated.', Applied)
                    else
                        Message(ResultLbl, Applied, Skipped, Reason);
                    CurrPage.Update(false);
                end;
            }
            action(ShowStyleReason)
            {
                Caption = 'Show Style Reason';
                ApplicationArea = All;
                ToolTip = 'Shows the reason for the style applied to this day planning line.';
                Image = Info;
                shortcutkey = 'Alt+I';
                trigger OnAction()
                var
                    Descr: Text;
                begin
                    Descr := this.CalculateStyle(true);
                    Message(Descr);
                end;
            }
            action("Resource Calender (Visual)")
            {
                ApplicationArea = All;
                trigger OnAction()
                var
                    ResCalender: page "Resource Calendar";
                begin
                    ResCalender.SetResourceFilter(this.GetResourceFilter());
                    ResCalender.RunModal();
                end;
            }
            action("Resource Scheduler (Visual)")
            {
                ApplicationArea = All;
                trigger OnAction()
                var
                    ResScheduler: page "Resource Scheduler - TimeLine";
                begin
                    ResScheduler.SetResourceNoFilter(this.GetResourceFilter());
                    ResScheduler.RunModal();
                end;
            }

            action("Task Scheduler (Visual)")
            {
                ApplicationArea = All;
                trigger OnAction()
                var
                    DayPlanningScheduler: page "DHX Scheduler (Project)";
                begin
                    DayPlanningScheduler.SetJobTaskFilter(Rec."Job No.", Rec."Job Task No.");
                    DayPlanningScheduler.RunModal();
                end;
            }
            action("Capacity (Visual)")
            {
                ApplicationArea = All;
                trigger OnAction()
                var
                    ResScheduler: page "DHX Scheduler (Pool Resource)";
                begin
                    ResScheduler.SetResourceFilter(this.GetResourceFilter());
                    ResScheduler.RunModal();
                end;
            }

        }
    }

    local procedure GetResourceFilter() ResFilter: Text
    begin
        if Rec."Assigned Resource No." <> '' then
            ResFilter := Rec."Assigned Resource No.";
        if Rec."Requested Resource No." <> '' then
            if ResFilter = '' then
                ResFilter := Rec."Requested Resource No."
            else
                if Rec."Requested Resource No." <> Rec."Assigned Resource No." then
                    ResFilter += '|' + Rec."Requested Resource No.";
    end;

    var
        StyleOpt: option None,Standard,StandardAccent,Strong,StrongAccent,Attention,AttentionAccent,Favorable,Unfavorable,Ambiguous,Subordinate;
        StyleStr: text;
        TotAssignedHours: Decimal;
        JobNoDisplay: Text[20];
        JobTaskNoDisplay: Text[20];
        SHowJob: Boolean;
        ShowJobTask: Boolean;
        ShowResource: Boolean;
        ShowSkill: Boolean;
        ShowPlanStatus: Boolean;
        ShowFIlters: Boolean;

    trigger OnInit()
    begin
        ShowJob := true;
        ShowJobTask := true;
        ShowResource := true;
        ShowSkill := true;
    end;

    trigger OnOpenPage()
    begin
        Rec.SetCurrentKey("Job No.", "Job Task No.", "Plan Date", "Day Line No.");
        Rec.Ascending(true);
    end;

    trigger OnAfterGetRecord()
    begin
        this.CalculateStyle();
        GetTotalAssignedHours();
        UpdateGroupDisplay();
    end;

    trigger OnAfterGetCurrRecord()
    begin
        this.CalculateStyle();
        GetTotalAssignedHours();
    end;

    trigger OnNewRecord(BelowxRec: Boolean)
    begin
        if not ShowJob then
            Rec."Job No." := GetJobNoFilterText();
        if not ShowJobTask then
            Rec."Job Task No." := GetJobTaskNoFilterText();
        if not ShowResource then
            Rec."Assigned Resource No." := GetResourceNoFilterText();
        if not ShowSkill then
            Rec.Skill := GetSkillFilterText();
    end;

    trigger OnInsertRecord(BelowxRec: Boolean): Boolean
    begin
        rec."Day Line No." := rec.GetNextDayLineNo(rec."Plan Date", rec."Job No.", rec."Job Task No.");
        if Rec."Plan Status" <> Rec."Plan Status"::"In Request" then
            Rec.TestField("Assigned Resource No.");
        exit(true);
    end;

    local procedure CalculateStyle()
    begin
        CalculateStyle(false);
    end;

    local procedure CalculateStyle(GiveDescription: Boolean) Descr: Text
    begin

        rec.CalcFields(Capacity, "Total Assigned Hours");
        case true of
            rec."Assigned Resource No." = '':
                begin
                    // Bold, no color tint - deliberately NOT Ambiguous: in this theme Ambiguous
                    // renders visually identical to the Favorable green used below for "has an
                    // assigned resource", which would defeat the point of a distinct blank style.
                    // Strong is unused everywhere else in this case statement.
                    StyleOpt := StyleOpt::Strong;
                    Descr := 'No resource assigned';
                end;
            rec.Capacity = 0:
                begin
                    StyleOpt := StyleOpt::Unfavorable;
                    descr := 'No capacity available';
                end;
            (this.TotAssignedHours < rec.Capacity) and (rec."Assigned Hours" > 0):
                begin
                    StyleOpt := StyleOpt::StandardAccent;
                    descr := StrSubstNo('Capacity (%1 hours) not fully utilized (%2 hours assigned)', rec.Capacity, this.TotAssignedHours);
                end;
            (this.TotAssignedHours > rec.Capacity):
                begin
                    StyleOpt := StyleOpt::Attention;
                    descr := StrSubstNo('Capacity (%1 hours) over utilized (%2 hours assigned)', rec.Capacity, this.TotAssignedHours);
                end;
            rec."Capacity Fully Utilized":
                begin
                    StyleOpt := StyleOpt::Subordinate;
                    descr := 'Capacity fully utilized';
                end;
            rec."Assigned Resource No." <> '':
                begin
                    // Terminal fallback for an assigned row that tripped none of the capacity
                    // warnings above - green, signalling "resource assigned, nothing to flag".
                    StyleOpt := StyleOpt::Favorable;
                    descr := 'Resource assigned';
                end;
        end;
        StyleStr := Format(StyleOpt);
        // Rows not owned by the Planner cannot be modified/deleted by BC users: grey them out.
        if Rec."Data Owner" <> Rec."Data Owner"::Planner then
            StyleStr := 'Subordinate';
    end;

    procedure GetTotalAssignedHours(): Decimal
    begin
        if rec."Assigned Resource No." = '' then
            TotAssignedHours := 0
        else begin
            rec.CalcFields("Total Assigned Hours");
            TotAssignedHours := Rec."Total Assigned Hours";
        end;
    end;

    procedure SetColumsVisible(pShowJob: Boolean; pShowJobTask: Boolean; pShowResource: Boolean; pShowSkill: Boolean; pShowPlanStatus: Boolean);
    begin
        ShowJob := not pShowJob;
        ShowJobTask := not pShowJobTask;
        ShowResource := not pShowResource;
        ShowSkill := not pShowSkill;
        ShowPlanStatus := not pShowPlanStatus;
        ShowFIlters := True;
    end;

    local procedure UpdateGroupDisplay()
    var
        PrevRec: Record "Day Planning";
    begin
        PrevRec.SetCurrentKey("Job No.", "Job Task No.", "Plan Date", "Day Line No.");
        PrevRec.CopyFilters(Rec);
        PrevRec."Job No." := Rec."Job No.";
        PrevRec."Job Task No." := Rec."Job Task No.";
        PrevRec."Plan Date" := Rec."Plan Date";
        PrevRec."Day Line No." := Rec."Day Line No.";
        if PrevRec.Find('<') and
           (PrevRec."Job No." = Rec."Job No.") and
           (PrevRec."Job Task No." = Rec."Job Task No.")
        then begin
            JobNoDisplay := '';
            JobTaskNoDisplay := '';
        end else begin
            JobNoDisplay := Rec."Job No.";
            JobTaskNoDisplay := Rec."Job Task No.";
        end;
    end;

    local procedure BuildCodeOrFilter(var Values: List of [Code[20]]): Text
    var
        Value: Code[20];
        FilterText: Text;
    begin
        foreach Value in Values do
            if FilterText = '' then
                FilterText := Value
            else
                FilterText += '|' + Value;
        exit(FilterText);
    end;

    local procedure BuildIntegerOrFilter(var Values: List of [Integer]): Text
    var
        Value: Integer;
        FilterText: Text;
    begin
        foreach Value in Values do
            if FilterText = '' then
                FilterText := Format(Value)
            else
                FilterText += '|' + Format(Value);
        exit(FilterText);
    end;

    local procedure StripEmptyFilterMarker(FilterText: Text): Text
    begin
        if FilterText = '''''' then
            exit('');
        exit(FilterText);
    end;

    local procedure GetJobNoFilterText(): Text
    var
        FilterText: Text;
    begin
        rec.FilterGroup(2);
        FilterText := Rec.GetFilter("Job No.");
        rec.FilterGroup(0);
        exit(StripEmptyFilterMarker(FilterText));
    end;

    local procedure GetJobTaskNoFilterText(): Text
    var
        FilterText: Text;
    begin
        rec.FilterGroup(2);
        FilterText := Rec.GetFilter("Job Task No.");
        rec.FilterGroup(0);
        exit(StripEmptyFilterMarker(FilterText));
    end;

    local procedure GetResourceNoFilterText(): Text
    var
        FilterText: Text;
    begin
        rec.FilterGroup(2);
        FilterText := Rec.GetFilter("Assigned Resource No.");
        rec.FilterGroup(0);
        exit(StripEmptyFilterMarker(FilterText));
    end;

    local procedure GetSkillFilterText(): Text
    var
        FilterText: Text;
    begin
        rec.FilterGroup(2);
        FilterText := Rec.GetFilter("Skill");
        rec.FilterGroup(0);
        exit(StripEmptyFilterMarker(FilterText));
    end;

    local procedure GetPlanStatusFilterText(): Text
    var
        FilterText: Text;
    begin
        rec.FilterGroup(2);
        FilterText := Rec.GetFilter("Plan Status");
        rec.FilterGroup(0);
        exit(StripEmptyFilterMarker(FilterText));
    end;
}
