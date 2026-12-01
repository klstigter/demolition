page 50606 "DayPlanningApi Opt"
{
    PageType = API;
    Caption = 'Day Planning API Optimization';
    APIPublisher = 'BC365Optimizer';
    APIGroup = 'Planning';
    APIVersion = 'v1.0';
    EntityName = 'DayPlanning';
    EntitySetName = 'DayPlannings';
    SourceTable = "Day Planning";
    DelayedInsert = true;
    ODataKeyFields = SystemId;

    layout
    {
        area(Content)
        {
            repeater(GroupName)
            {
                field(systemId; Rec.SystemId)
                {
                    Caption = 'System Id';
                }
                field(taskDate; Rec."Plan Date")
                {
                    Caption = 'Plan Date';
                }
                field(dayLineNo_; Rec."Day Line No.")
                {
                    Caption = 'Day Line No.';
                }
                field(jobNo_; Rec."Job No.")
                {
                    Caption = 'No.';
                }
                field(jobTaskNo_; Rec."Job Task No.")
                {
                    Caption = 'Task No.';
                }
                field(sequnceNo_; Rec."Sequence No.")
                {
                    Caption = 'Sequence No.';
                }
                field(requestedResourceNo; Rec."Requested Resource No.")
                {
                    Caption = 'No.';
                }
                field(requestedPoolResourceNo; Rec."Requested Pool Resource No.")
                {
                    Caption = 'No.';
                }
                field(assignedResourceNo; Rec."Assigned Resource No.")
                {
                    Caption = 'No.';
                }
                field(assignedPoolResourceNo; Rec."Assigned Pool Resource No.")
                {
                    Caption = 'No.';
                }
                field(description; Rec.Description)
                {
                    Caption = 'Description';
                }
                field(planStatus; Rec."Plan Status")
                {
                    ApplicationArea = All;
                }
                field(projectManagerStatus; Rec."Project Manager Status")
                {
                    ApplicationArea = All;
                }
                field(plannerStatus; Rec."Planner Status")
                {
                    ApplicationArea = All;
                }
                field(vendorStatus; Rec."Vendor Status")
                {
                    ApplicationArea = All;
                }
                field(approvedProjectManager; Rec."Approved Project Manager")
                {
                    ApplicationArea = All;
                }
                field(startTimeRequested; Rec."Start Time Requested")
                {
                    Caption = 'Start Time Assigned';
                }
                field(endTimeRequested; Rec."End Time Requested")
                {
                    Caption = 'End Time Assigned';
                }
                field(nonWorkingMinutesRequested; Rec."Idle Minutes Requested") { }
                field(startTimeAssigned; Rec."Start Time Assigned")
                {
                    Caption = 'Start Time Assigned';
                }
                field(endTimeAssigned; Rec."End Time Assigned")
                {
                    Caption = 'End Time Assigned';
                }
                field(nonWorkingMinutesAssigned; Rec."Idle Minutes Assigned") { }
                field(startTimeRealized; Rec."Start Time Realized")
                {
                    Caption = 'Start Time Assigned';
                }
                field(endTimeRealized; Rec."End Time Realized")
                {
                    Caption = 'End Time Assigned';
                }
                field(requestedHours; Rec."Requested Hours")
                {
                    ApplicationArea = All;
                }
                field(assignedHours; Rec."Assigned Hours")
                {
                    ApplicationArea = All;
                }
                field(realizedHours; Rec."Realized Hours")
                {
                    ApplicationArea = All;
                }
                field(workedHours; Rec."Worked Hours")
                {
                    ApplicationArea = All;
                }
                field(dataOwner; Rec."Data Owner")
                {
                    Caption = 'Data Owner';
                }
                field(requestedLeader; Rec."Requested Leader")
                {
                    ApplicationArea = All;
                }
                field(requestedTeamLeader; Rec."Requested Team Leader")
                {
                    ApplicationArea = All;
                }
                field(assignedLeader; Rec."Assigned Leader")
                {
                    ApplicationArea = All;
                }
                field(assignedTeamLeader; Rec."Assigned Team Leader")
                {
                    ApplicationArea = All;
                }
                field(orderIntakeNo; Rec."Order Intake No.")
                {
                    ApplicationArea = All;
                }
                field(skill; Rec."Skill")
                {
                    Caption = 'Skill';
                }
                field(systemCreatedAt; Rec.SystemCreatedAt)
                {
                    Caption = 'Created At';
                }
                field(systemModifiedAt; Rec.SystemModifiedAt)
                {
                    Caption = 'Modified At';
                }
            }
        }
    }

    trigger OnNewRecord(BelowxRec: Boolean)
    begin
        Rec."Day Line No." := -1; // the API framework rejects a zero key before OnInsertRecord; replaced there when still untouched
    end;

    trigger OnModifyRecord(): Boolean
    var
        IncomingRequestLogger: Codeunit "Incoming Request Logger";
    begin
        // AL cannot tell PATCH from PUT; both are logged as PATCH/PUT.
        IncomingRequestLogger.LogRecord('PATCH/PUT', Page::"DayPlanningApi Opt", 'DayPlannings', Rec);
        exit(true);
    end;

    trigger OnDeleteRecord(): Boolean
    var
        IncomingRequestLogger: Codeunit "Incoming Request Logger";
    begin
        IncomingRequestLogger.LogRecord('DELETE', Page::"DayPlanningApi Opt", 'DayPlannings', Rec);
        exit(true);
    end;

    trigger OnInsertRecord(BelowxRec: Boolean): Boolean
    var
        IncomingRequestLogger: Codeunit "Incoming Request Logger";
        APIKeyMgt: Codeunit "API Key Mgt Opt.";
    begin
        IncomingRequestLogger.LogRecord('POST', Page::"DayPlanningApi Opt", 'DayPlannings', Rec);
        if Rec."Day Line No." = -1 then begin
            Rec.TestField("Job No.");
            Rec.TestField("Job Task No.");
            Rec."Day Line No." := APIKeyMgt.GetNextDayLineNo(Rec."Job No.", Rec."Job Task No.");
        end;
        exit(true);
    end;
}
