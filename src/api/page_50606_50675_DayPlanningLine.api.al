page 50675 "DayPlanning Line Opt"
{
    // Dedicated PageType = API subpage for DayPlanning Lines.
    // Must be PageType = API (not ListPart) so BC does not auto-initialize
    PageType = API;
    APIPublisher = 'BC365Optimizer';
    APIGroup = 'Planning';
    APIVersion = 'v1.0';
    EntityName = 'dayPlanningLine';
    EntitySetName = 'dayPlanningLines';
    SourceTable = "Day Planning";
    ODataKeyFields = SystemId;
    DelayedInsert = true;

    layout
    {
        area(Content)
        {
            repeater(GroupName)
            {
                field(systemId; Rec.SystemId)
                {
                    Caption = 'System Id';
                    Editable = false;
                    trigger OnValidate()
                    begin
                        SentFields.Add('systemId');
                    end;
                }
                field(jobNo_; Rec."Job No.")
                {
                    Caption = 'No.';
                    trigger OnValidate()
                    begin
                        SentFields.Add('jobNo_');
                    end;
                }
                field(jobTaskNo_; Rec."Job Task No.")
                {
                    Caption = 'Task No.';
                    trigger OnValidate()
                    begin
                        SentFields.Add('jobTaskNo_');
                    end;
                }
                field(dayLineNo_; Rec."Day Line No.")
                {
                    Caption = 'Day Line No.';
                    trigger OnValidate()
                    begin
                        SentFields.Add('dayLineNo_');
                    end;
                }
                field(sequnceNo_; Rec."Sequence No.")
                {
                    Caption = 'Sequence No.';
                    trigger OnValidate()
                    begin
                        SentFields.Add('sequnceNo_');
                    end;
                }
                field(taskDate; Rec."Plan Date")
                {
                    Caption = 'Plan Date';
                    trigger OnValidate()
                    begin
                        SentFields.Add('taskDate');
                    end;
                }
                field(requestedResourceNo; Rec."Requested Resource No.")
                {
                    Caption = 'Requested Resource No.';
                    trigger OnValidate()
                    begin
                        SentFields.Add('requestedResourceNo');
                    end;
                }
                field(requestedPoolResourceNo; Rec."Requested Pool Resource No.")
                {
                    Caption = 'Requested Pool Resource No.';
                    trigger OnValidate()
                    begin
                        SentFields.Add('requestedPoolResourceNo');
                    end;
                }
                field(assignedResourceNo; Rec."Assigned Resource No.")
                {
                    Caption = 'Assigned Resource No.';
                    trigger OnValidate()
                    begin
                        SentFields.Add('assignedResourceNo');
                    end;
                }
                field(assignedPoolResourceNo; Rec."Assigned Pool Resource No.")
                {
                    Caption = 'Assigned Pool Resource No.';
                    trigger OnValidate()
                    begin
                        SentFields.Add('assignedPoolResourceNo');
                    end;
                }
                field(description; Rec.Description)
                {
                    Caption = 'Description';
                    trigger OnValidate()
                    begin
                        SentFields.Add('description');
                    end;
                }
                field(skill; Rec."Skill")
                {
                    Caption = 'Skill';
                    trigger OnValidate()
                    begin
                        SentFields.Add('skill');
                    end;
                }
                field(planStatus; Rec."Plan Status")
                {
                    ApplicationArea = All;
                    trigger OnValidate()
                    begin
                        SentFields.Add('planStatus');
                        Rec.SetKeepPlanStatus(true); // the sent value wins over the automatic status
                    end;
                }
                field(projectManagerStatus; Rec."Project Manager Status")
                {
                    ApplicationArea = All;
                    trigger OnValidate()
                    begin
                        SentFields.Add('projectManagerStatus');
                    end;
                }
                field(plannerStatus; Rec."Planner Status")
                {
                    ApplicationArea = All;
                    trigger OnValidate()
                    begin
                        SentFields.Add('plannerStatus');
                    end;
                }
                field(vendorStatus; Rec."Vendor Status")
                {
                    ApplicationArea = All;
                    trigger OnValidate()
                    begin
                        SentFields.Add('vendorStatus');
                    end;
                }
                field(approvedProjectManager; Rec."Approved Project Manager")
                {
                    ApplicationArea = All;
                    trigger OnValidate()
                    begin
                        SentFields.Add('approvedProjectManager');
                    end;
                }
                field(startTimeRequested; Rec."Start Time Requested")
                {
                    Caption = 'Start Time Requested';
                    trigger OnValidate()
                    begin
                        SentFields.Add('startTimeRequested');
                    end;
                }
                field(endTimeRequested; Rec."End Time Requested")
                {
                    Caption = 'End Time Requested';
                    trigger OnValidate()
                    begin
                        SentFields.Add('endTimeRequested');
                    end;
                }
                field(nonWorkingMinutesRequested; Rec."Idle Minutes Requested")
                {
                    Caption = 'Non Working Minutes Requested';
                    trigger OnValidate()
                    begin
                        SentFields.Add('nonWorkingMinutesRequested');
                    end;
                }
                field(startTimeAssigned; Rec."Start Time Assigned")
                {
                    Caption = 'Start Time Assigned';
                    trigger OnValidate()
                    begin
                        SentFields.Add('startTimeAssigned');
                    end;
                }
                field(endTimeAssigned; Rec."End Time Assigned")
                {
                    Caption = 'End Time Assigned';
                    trigger OnValidate()
                    begin
                        SentFields.Add('endTimeAssigned');
                    end;
                }
                field(nonWorkingMinutesAssigned; Rec."Idle Minutes Assigned")
                {
                    Caption = 'Non Working Minutes Assigned';
                    trigger OnValidate()
                    begin
                        SentFields.Add('nonWorkingMinutesAssigned');
                    end;
                }
                field(requestedHours; Rec."Requested Hours")
                {
                    ApplicationArea = All;
                    trigger OnValidate()
                    begin
                        SentFields.Add('requestedHours');
                    end;
                }
                field(assignedHours; Rec."Assigned Hours")
                {
                    ApplicationArea = All;
                    trigger OnValidate()
                    begin
                        SentFields.Add('assignedHours');
                    end;
                }

                field(startTimeRealized; Rec."Start Time Realized") {
                    trigger OnValidate()
                    begin
                        SentFields.Add('startTimeRealized');
                    end;
                }
                field(endTimeRealized; Rec."End Time Realized") {
                    trigger OnValidate()
                    begin
                        SentFields.Add('endTimeRealized');
                    end;
                }
                field(realizedHours; Rec."Realized Hours") {
                    trigger OnValidate()
                    begin
                        SentFields.Add('realizedHours');
                    end;
                }

                field(workedHours; Rec."Worked Hours")
                {
                    ApplicationArea = All;
                    trigger OnValidate()
                    begin
                        SentFields.Add('workedHours');
                    end;
                }
                field(dataOwner; Rec."Data Owner")
                {
                    Caption = 'Data Owner';
                    trigger OnValidate()
                    begin
                        SentFields.Add('dataOwner');
                    end;
                }
                field(requestedLeader; Rec."Requested Leader")
                {
                    ApplicationArea = All;
                    trigger OnValidate()
                    begin
                        SentFields.Add('requestedLeader');
                    end;
                }
                field(requestedTeamLeader; Rec."Requested Team Leader")
                {
                    ApplicationArea = All;
                    trigger OnValidate()
                    begin
                        SentFields.Add('requestedTeamLeader');
                    end;
                }
                field(assignedLeader; Rec."Assigned Leader")
                {
                    ApplicationArea = All;
                    trigger OnValidate()
                    begin
                        SentFields.Add('assignedLeader');
                    end;
                }
                field(assignedTeamLeader; Rec."Assigned Team Leader")
                {
                    ApplicationArea = All;
                    trigger OnValidate()
                    begin
                        SentFields.Add('assignedTeamLeader');
                    end;
                }
                field(orderIntakeNo; Rec."Order Intake No.")
                {
                    ApplicationArea = All;
                    trigger OnValidate()
                    begin
                        SentFields.Add('orderIntakeNo');
                    end;
                }
                field(sequenceNo; Rec."Sequence No.")
                {
                    ApplicationArea = All;
                    trigger OnValidate()
                    begin
                        SentFields.Add('sequenceNo');
                    end;
                }
            }
        }
    }




    trigger OnOpenPage()
    var
        ErrLbl: Label 'You must specify a Job No. and Job Task No. filter to access day planning lines.';
    begin
        // Prevent unfiltered access — caller must supply a Job No. and Job Task No. filter.
        // When used as a nested subpage, BC injects the SubPageLink filter automatically.
        if (Rec.GetFilter(SystemId) = '') and
           (Rec.GetFilter("Job No.") = '') and
           (Rec.GetFilter("Job Task No.") = '')
        then
            Error(ErrLbl);
        GlobalSessionVar.ResetDayPlanningTemp();
    end;

    trigger OnAfterGetRecord()
    begin
        Rec.SetKeepPlanStatus(false);
    end;

    trigger OnModifyRecord(): Boolean
    var
        IncomingRequestLogger: Codeunit "Incoming Request Logger";
    begin
        // AL cannot tell PATCH from PUT; both are logged as PATCH/PUT.
        IncomingRequestLogger.LogRecordWithMap('PATCH/PUT', Page::"DayPlanning Line Opt", 'dayPlanningLines', Rec, GetPayloadFieldMap(), SentFields);
        Clear(SentFields);
        IncomingRequestLogger.MarkCompleted(Page::"DayPlanning Line Opt", 'PATCH/PUT');
        exit(true);
    end;

    trigger OnDeleteRecord(): Boolean
    var
        IncomingRequestLogger: Codeunit "Incoming Request Logger";
    begin
        IncomingRequestLogger.LogRecordWithMap('DELETE', Page::"DayPlanning Line Opt", 'dayPlanningLines', Rec, GetPayloadFieldMap(), SentFields);
        Clear(SentFields);
        IncomingRequestLogger.MarkCompleted(Page::"DayPlanning Line Opt", 'DELETE');
        exit(true);
    end;

    trigger OnInsertRecord(BelowxRec: Boolean): Boolean
    var
        IncomingRequestLogger: Codeunit "Incoming Request Logger";
        TempLine: Record "Day Planning" temporary;
        ExistingLine: Record "Day Planning";
        NewLine: Record "Day Planning";
        DailyOptimizerSetup: Record "Daily Optimizer Setup";
        JobTask: record "Job Task";
        NextLineNo: Integer;
        HeaderMismatchErr: Label 'Day Planning line Job No. %1 / Job Task No. %2 does not match the header Job No. %3 / Job Task No. %4.';
        NoDefaultSkillErr: Label 'Cannot insert this Day Planning line: no Skill was submitted, and "Daily Optimizer Setup"."Default Skill" is not set. Configure a Default Skill, or submit a Skill value.';
    begin
        IncomingRequestLogger.LogRecordWithMap('POST', Page::"DayPlanning Line Opt", 'dayPlanningLines', Rec, GetPayloadFieldMap(), SentFields);
        Clear(SentFields);
        // Step 1: snapshot ALL incoming API data FIRST, before Rec is touched
        TempLine.Copy(Rec);
        if GlobalSessionVar.IsHeaderInsertPending() then begin
            IncomingRequestLogger.MarkCompleted(Page::"DayPlanning Line Opt", 'POST');
            exit(false); // phantom pre-header bind of the first line - the real deep-insert pass follows
        end;

        TempLine.TestField("Job No.");
        TempLine.TestField("Job Task No.");

        // Line must belong to the header's Job / Job Task (SubPageLink filters on Rec)
        if (TempLine."Job No." <> Rec.GetFilter("Job No.")) or (TempLine."Job Task No." <> Rec.GetFilter("Job Task No.")) then
            Error(HeaderMismatchErr, TempLine."Job No.", TempLine."Job Task No.", Rec.GetFilter("Job No."), Rec.GetFilter("Job Task No."));

        // Build the real record in a separate variable - leave the page Rec (framework state) untouched
        NewLine.Init();
        NewLine.SystemId := TempLine.SystemId; // keep the client-supplied systemId (InsertWithSystemId below)
        NewLine."Job No." := TempLine."Job No.";
        NewLine."Job Task No." := TempLine."Job Task No.";
        if TempLine."Day Line No." <> 0 then
            NextLineNo := TempLine."Day Line No."
        else begin
            ExistingLine.Reset();
            ExistingLine.SetRange("Job No.", NewLine."Job No.");
            ExistingLine.SetRange("Job Task No.", NewLine."Job Task No.");
            if ExistingLine.FindLast() then
                NextLineNo := ExistingLine."Day Line No." + 10000
            else
                NextLineNo := 10000;
        end;
        NewLine."Day Line No." := NextLineNo;

        // Apply incoming payload — TempLine always holds the API-submitted values
        NewLine."Plan Date" := TempLine."Plan Date";
        // Validate (not a raw assignment) so CheckResourceHasSkill runs - an external API caller
        // could otherwise push any Resource/Skill combo straight past validation.
        NewLine.Validate("Assigned Resource No.", TempLine."Assigned Resource No.");
        NewLine.Description := TempLine.Description;
        NewLine."Plan Status" := TempLine."Plan Status";
        NewLine."Start Time Assigned" := TempLine."Start Time Assigned";
        NewLine.validate("End Time Assigned", TempLine."End Time Assigned");
        NewLine."Requested Hours" := TempLine."Requested Hours";
        NewLine."Worked Hours" := TempLine."Worked Hours";
        NewLine."Data Owner" := TempLine."Data Owner";
        NewLine."Requested Team Leader" := TempLine."Requested Team Leader";
        NewLine."Assigned Team Leader" := TempLine."Assigned Team Leader";
        NewLine."Requested Leader" := TempLine."Requested Leader";
        NewLine."Assigned Leader" := TempLine."Assigned Leader";
        NewLine."Order Intake No." := TempLine."Order Intake No.";
        // Validate, applied AFTER "Assigned Resource No." above: the Skill field's own OnValidate
        // cross-checks that the now-assigned resource actually holds this specific skill
        // (SkillRes.Get(Type::Resource, "Assigned Resource No.", Skill)), which is the real
        // resource<->skill match check - CheckResourceHasSkill above only confirms the resource
        // has *a* skill, not this one. If the caller submitted no Skill at all, fall back to
        // "Daily Optimizer Setup"."Default Skill" (Get() only happens here, not called upfront -
        // no SQL round-trip when the caller already supplied one) - hard error when no default is
        // configured either, same convention as codeunit 50604's onEventAdded.
        if TempLine."Skill" <> '' then
            NewLine.Validate("Skill", TempLine."Skill")
        else begin
            DailyOptimizerSetup.Get();
            if DailyOptimizerSetup."Default Skill" = '' then
                Error(NoDefaultSkillErr);
            NewLine.Validate("Skill", DailyOptimizerSetup."Default Skill");
        end;

        // Resource was validated before the times existed, so recompute the Assigned flag now that all fields are set
        NewLine.AssignedCheck();

        JobTask.Get(NewLine."Job No.", NewLine."Job Task No.");
        JobTask.Testfield("Job Task Type", JobTask."Job Task Type"::Posting);

        NewLine.Insert(true, not IsNullGuid(TempLine.SystemId));

        GlobalSessionVar.SetDayPlanningTemp(NewLine); // stash the inserted line in a global temp table for retrieval by the parent header API

        // BC must NOT insert again
        IncomingRequestLogger.MarkCompleted(Page::"DayPlanning Line Opt", 'POST');
        exit(false);
    end;

    var
        GlobalSessionVar: Codeunit "Global Session Var Opt.";

    var
        SentFields: List of [Text];

    procedure GetPayloadFieldMap() FieldMap: Dictionary of [Text, Text]
    begin
        FieldMap.Add('SystemId', 'systemId');
        FieldMap.Add('Job No.', 'jobNo_');
        FieldMap.Add('Job Task No.', 'jobTaskNo_');
        FieldMap.Add('Day Line No.', 'dayLineNo_');
        FieldMap.Add('Sequence No.', 'sequnceNo_|sequenceNo');
        FieldMap.Add('Plan Date', 'taskDate');
        FieldMap.Add('Requested Resource No.', 'requestedResourceNo');
        FieldMap.Add('Requested Pool Resource No.', 'requestedPoolResourceNo');
        FieldMap.Add('Assigned Resource No.', 'assignedResourceNo');
        FieldMap.Add('Assigned Pool Resource No.', 'assignedPoolResourceNo');
        FieldMap.Add('Description', 'description');
        FieldMap.Add('Skill', 'skill');
        FieldMap.Add('Plan Status', 'planStatus');
        FieldMap.Add('Project Manager Status', 'projectManagerStatus');
        FieldMap.Add('Planner Status', 'plannerStatus');
        FieldMap.Add('Vendor Status', 'vendorStatus');
        FieldMap.Add('Approved Project Manager', 'approvedProjectManager');
        FieldMap.Add('Start Time Requested', 'startTimeRequested');
        FieldMap.Add('End Time Requested', 'endTimeRequested');
        FieldMap.Add('Idle Minutes Requested', 'nonWorkingMinutesRequested');
        FieldMap.Add('Start Time Assigned', 'startTimeAssigned');
        FieldMap.Add('End Time Assigned', 'endTimeAssigned');
        FieldMap.Add('Idle Minutes Assigned', 'nonWorkingMinutesAssigned');
        FieldMap.Add('Requested Hours', 'requestedHours');
        FieldMap.Add('Assigned Hours', 'assignedHours');
        FieldMap.Add('Start Time Realized', 'startTimeRealized');
        FieldMap.Add('End Time Realized', 'endTimeRealized');
        FieldMap.Add('Realized Hours', 'realizedHours');
        FieldMap.Add('Worked Hours', 'workedHours');
        FieldMap.Add('Data Owner', 'dataOwner');
        FieldMap.Add('Requested Leader', 'requestedLeader');
        FieldMap.Add('Requested Team Leader', 'requestedTeamLeader');
        FieldMap.Add('Assigned Leader', 'assignedLeader');
        FieldMap.Add('Assigned Team Leader', 'assignedTeamLeader');
        FieldMap.Add('Order Intake No.', 'orderIntakeNo');
    end;
}
