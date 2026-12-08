page 50668 "Day Planning Card Opt"
{
    Caption = 'Day Planning Card';
    PageType = Card;
    ApplicationArea = All;
    UsageCategory = Documents;
    SourceTable = "Day Planning";

    layout
    {
        area(Content)
        {
            group(General)
            {
                Editable = IsPlannerOwned;

                group(LeftGroup)
                {
                    showcaption = false;

                    Group(Project)
                    {
                        field(JobNo; Rec."Job No.")
                        {
                            ApplicationArea = All;
                            StyleExpr = OwnerStyle;
                            editable = false;
                        }
                        field(JobTaskNo; Rec."Job Task No.")
                        {
                            ApplicationArea = All;
                            StyleExpr = OwnerStyle;
                            editable = false;
                        }
                        field(DaylineNo; Rec."Day Line No.")
                        {
                            ApplicationArea = All;
                            editable = false;

                        }
                        field(ProjectManager; Rec."Project Manager")
                        {
                            ApplicationArea = All;
                            ToolTip = 'Specifies the person who is assigned to manage the project task.';
                        }
                    }
                    Group(SequenceGroup)
                    {
                        Caption = 'Sequence';

                        field(skill; Rec."Skill")
                        {
                            ApplicationArea = All;
                            StyleExpr = OwnerStyle;
                        }
                        field(sequence; Rec."Sequence No.")
                        {
                            ApplicationArea = All;
                            StyleExpr = OwnerStyle;
                        }
                    }
                    Group(OrderIntake)
                    {
                        Caption = 'Order Intake';

                        field("Order Intake No."; Rec."Order Intake No.")
                        {
                            ApplicationArea = All;
                            StyleExpr = OwnerStyle;
                        }
                    }
                }
                group(RightGroup)
                {
                    showcaption = false;

                    Group(Planning)
                    {
                        field("Task Date"; Rec."Plan Date")
                        {
                            ApplicationArea = All;
                            StyleExpr = OwnerStyle;
                            caption = 'Plan Date';
                        }
                        field("Plan Status"; Rec."Plan Status")
                        {
                            ApplicationArea = All;
                            StyleExpr = OwnerStyle;
                        }
                        field("Data Owner"; Rec."Data Owner")
                        {
                            ApplicationArea = All;
                            StyleExpr = OwnerStyle;
                        }
                        field("Project Manager Status"; Rec."Project Manager Status")
                        {
                            ApplicationArea = All;
                            StyleExpr = OwnerStyle;
                            Visible = false;
                        }
                        field("Planner Status"; Rec."Planner Status")
                        {
                            ApplicationArea = All;
                            StyleExpr = OwnerStyle;
                            Visible = false;
                        }
                        field("Vendor Status"; Rec."Vendor Status")
                        {
                            ApplicationArea = All;
                            StyleExpr = OwnerStyle;
                            Visible = false;
                        }
                        field("Approved Project Manager"; Rec."Approved Project Manager")
                        {
                            ApplicationArea = All;
                            StyleExpr = OwnerStyle;
                            Visible = false;
                        }
                    }

                    field("task date fixation"; Rec."Task Date Fixation")
                    {
                        ApplicationArea = All;
                        StyleExpr = OwnerStyle;
                    }
                }


            }

            group(Realized)
            {
                Editable = IsPlannerOwned;
                field("Realized Hours"; Rec."Realized Hours")
                {
                    ApplicationArea = All;
                    StyleExpr = OwnerStyle;
                }
                field("Start Time Realized"; Rec."Start Time Realized")
                {
                    ApplicationArea = All;
                    StyleExpr = OwnerStyle;
                }
                field("End Time Realized"; Rec."End Time Realized")
                {
                    ApplicationArea = All;
                    StyleExpr = OwnerStyle;
                }
                field(Posted; Rec.Posted)
                {
                    ApplicationArea = All;
                    Editable = false;
                    StyleExpr = OwnerStyle;
                }
            }

            Group(Resource)
            {
                Editable = IsPlannerOwned;
                group(Requested)
                {
                    field("Requested Pool Resource No."; Rec."Requested Pool Resource No.")
                    {
                        ApplicationArea = All;
                        StyleExpr = OwnerStyle;
                        ToolTip = 'Specifies the pool resource number.';

                    }
                    field("Requested Resource No."; Rec."Requested Resource No.")
                    {
                        ApplicationArea = All;
                        StyleExpr = OwnerStyle;
                    }

                    field("Start Time Requested"; Rec."Start Time Requested")
                    {
                        ApplicationArea = All;
                        StyleExpr = OwnerStyle;
                    }
                    field("End Time Requested"; Rec."End Time Requested")
                    {
                        ApplicationArea = All;
                        StyleExpr = OwnerStyle;
                    }
                    field("Non Working Minutes Requested"; Rec."Idle Minutes Requested")
                    {
                        ApplicationArea = All;
                        StyleExpr = OwnerStyle;
                    }
                    field("Requested Hours"; Rec."Requested Hours")
                    {
                        ApplicationArea = All;
                        StyleExpr = OwnerStyle;
                    }

                }
                group(Assignment)
                {
                    field(Assigned; Rec.Assigned)
                    {
                        ApplicationArea = All;
                        StyleExpr = OwnerStyle;
                        ToolTip = 'Specifies whether the day planning line is assigned.';
                    }
                    field("Assigned Pool Resource No."; Rec."Assigned Pool Resource No.")
                    {
                        ApplicationArea = All;
                        StyleExpr = OwnerStyle;
                        ToolTip = 'Specifies the pool resource number.';
                    }

                    field("Assigned Resource No."; Rec."Assigned Resource No.")
                    {
                        ApplicationArea = All;
                        StyleExpr = OwnerStyle;
                    }
                    field("Start Time Assigned"; Rec."Start Time Assigned")
                    {
                        ApplicationArea = All;
                        StyleExpr = OwnerStyle;
                    }
                    field("End Time Assigned"; Rec."End Time Assigned")
                    {
                        ApplicationArea = All;
                        StyleExpr = OwnerStyle;
                    }
                    field("Non Working Minutes"; Rec."Idle Minutes Assigned")
                    {
                        ApplicationArea = All;
                        StyleExpr = OwnerStyle;
                    }
                    field("Assigned Hours"; Rec."Assigned Hours")
                    {
                        ApplicationArea = All;
                        StyleExpr = OwnerStyle;
                    }

                    field(Capacity; Rec."Capacity")
                    {
                        ApplicationArea = All;
                        StyleExpr = OwnerStyle;
                    }
                }


            }

            group(LongDescription)
            {
                Caption = 'Long Description';
                usercontrol(RichTextEditor; DHXRichTextAddin)
                {
                    ApplicationArea = All;

                    trigger ControlReady()
                    begin
                        AddinReady := true;
                        RefreshLongDescription();
                    end;

                    trigger OnTextChanged(Html: Text)
                    begin
                        if IsPlannerOwned then
                            Rec.SetLongDescription(Html);
                    end;
                }
            }

            part(ItemPlanningLines; "Day Planning Item Lines Opt.")
            {
                ApplicationArea = All;
                Caption = 'Project Planning Lines (Item Only)';
                Editable = IsPlannerOwned;
                SubPageLink = "Job No." = field("Job No."),
                              "Job Task No." = field("Job Task No."),
                              "Day Planning Line No." = field("Day Line No.");
                UpdatePropagation = Both;
            }
        }
    }


    actions
    {
        area(Processing)
        {
            action(CopyRequestedToAssigned)
            {
                Caption = 'Accept Requested';
                ToolTip = 'Copies the requested resource and hours to the assigned resource and hours for the selected day planning line.';
                ApplicationArea = All;
                shortcutkey = 'Alt+C';
                Image = Copy;

                trigger OnAction()
                begin
                    Rec.CopyRequestedToAssigned();
                end;
            }
            action(SendToProjectManager)
            {
                Caption = 'Send to Project Manager';
                ToolTip = 'Changes the data owner of the day planning line from Planner to Project Manager.';
                ApplicationArea = All;
                Image = SendTo;
                Enabled = IsPlannerOwned;

                trigger OnAction()
                begin
                    Rec.SendToProjectManager();
                    CurrPage.Update(false);
                end;
            }
        }
        area(Promoted)
        {
            group(Category_Process)
            {
                actionref(CopyRequestedToAssigned_Promoted; CopyRequestedToAssigned) { }
                actionref(SendToProjectManager_Promoted; SendToProjectManager) { }
            }
        }
    }
    trigger OnAfterGetRecord()
    begin
        IsPlannerOwned := Rec."Data Owner" = Rec."Data Owner"::Planner;
        if IsPlannerOwned then
            OwnerStyle := 'Standard'
        else
            OwnerStyle := 'Subordinate';
    end;

    trigger OnAfterGetCurrRecord()
    begin
        // First load is handled by ControlReady; this refreshes the editor when the record changes.
        if AddinReady then
            RefreshLongDescription();
    end;

    trigger OnNewRecord(BelowRecord: Boolean)
    begin
        IsPlannerOwned := true;
        OwnerStyle := 'Standard';
        Rec.FilterGroup(2);
        if (Rec."Plan Date" = 0D) and (Rec.GetFilter("Plan Date") <> '') then
            Rec."Plan Date" := Rec.GetRangeMin("Plan Date");
        if (Rec."Job No." = '') and (Rec.GetFilter("Job No.") <> '') then
            Rec."Job No." := Rec.GetRangeMin("Job No.");
        if (Rec."Job Task No." = '') and (Rec.GetFilter("Job Task No.") <> '') then
            Rec."Job Task No." := Rec.GetRangeMin("Job Task No.");
        if (Rec."Assigned Resource No." = '') and (Rec.GetFilter("Assigned Resource No.") <> '') then begin
            if Rec.GetRangeMin("Assigned Resource No.") <> '' then
                Rec.Validate("Assigned Resource No.", Rec.GetRangeMin("Assigned Resource No."));
        end;
        if (Rec.Skill = '') and (Rec.GetFilter(Skill) <> '') then
            Rec.Skill := Rec.GetRangeMin(Skill);

        Rec.FilterGroup(0); // restore the page's filter group pointer
    end;

    trigger OnInsertRecord(BelowxRec: Boolean): Boolean
    begin
        rec.GetNextDayLineNo();
        exit(true);
    end;

    local procedure RefreshLongDescription()
    begin
        // Group "Editable" does not reach a control add-in: the editor is locked separately.
        CurrPage.RichTextEditor.SetReadOnly(not (Rec."Data Owner" = Rec."Data Owner"::Planner));
        CurrPage.RichTextEditor.SetValue(Rec.GetLongDescription());
    end;

    var
        OwnerStyle: Text;
        IsPlannerOwned: Boolean;
        AddinReady: Boolean;
}
