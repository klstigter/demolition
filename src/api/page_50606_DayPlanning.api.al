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
                    trigger OnValidate()
                    begin
                        SentFields.Add('systemId');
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
                field(dayLineNo_; Rec."Day Line No.")
                {
                    Caption = 'Day Line No.';
                    trigger OnValidate()
                    begin
                        SentFields.Add('dayLineNo_');
                    end;
                }
                field(projectManager; Rec."Project Manager")
                {
                    Caption = 'Project Manager';
                    trigger OnValidate()
                    begin
                        SentFields.Add('projectManager');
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
                field(sequnceNo_; Rec."Sequence No.")
                {
                    Caption = 'Sequence No.';
                    trigger OnValidate()
                    begin
                        SentFields.Add('sequnceNo_');
                    end;
                }
                field(requestedResourceNo; Rec."Requested Resource No.")
                {
                    Caption = 'No.';
                    trigger OnValidate()
                    begin
                        SentFields.Add('requestedResourceNo');
                    end;
                }
                field(requestedPoolResourceNo; Rec."Requested Pool Resource No.")
                {
                    Caption = 'No.';
                    trigger OnValidate()
                    begin
                        SentFields.Add('requestedPoolResourceNo');
                    end;
                }
                field(assignedResourceNo; Rec."Assigned Resource No.")
                {
                    Caption = 'No.';
                    trigger OnValidate()
                    begin
                        SentFields.Add('assignedResourceNo');
                    end;
                }
                field(assignedPoolResourceNo; Rec."Assigned Pool Resource No.")
                {
                    Caption = 'No.';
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
                field(longDescription; LongDescriptionText)
                {
                    Caption = 'Long Description';
                    trigger OnValidate()
                    begin
                        SentFields.Add('longDescription');
                        // kept apart from the display variable, which OnAfterGetRecord overwrites
                        SentLongDescription := LongDescriptionText;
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
                    Caption = 'Start Time Assigned';
                    trigger OnValidate()
                    begin
                        SentFields.Add('startTimeRequested');
                    end;
                }
                field(endTimeRequested; Rec."End Time Requested")
                {
                    Caption = 'End Time Assigned';
                    trigger OnValidate()
                    begin
                        SentFields.Add('endTimeRequested');
                    end;
                }
                field(nonWorkingMinutesRequested; Rec."Idle Minutes Requested")
                {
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
                    trigger OnValidate()
                    begin
                        SentFields.Add('nonWorkingMinutesAssigned');
                    end;
                }
                field(startTimeRealized; Rec."Start Time Realized")
                {
                    Caption = 'Start Time Assigned';
                    trigger OnValidate()
                    begin
                        SentFields.Add('startTimeRealized');
                    end;
                }
                field(endTimeRealized; Rec."End Time Realized")
                {
                    Caption = 'End Time Assigned';
                    trigger OnValidate()
                    begin
                        SentFields.Add('endTimeRealized');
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
                field(realizedHours; Rec."Realized Hours")
                {
                    ApplicationArea = All;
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
                field(skill; Rec."Skill")
                {
                    Caption = 'Skill';
                    trigger OnValidate()
                    begin
                        SentFields.Add('skill');
                    end;
                }
                field(systemCreatedAt; Rec.SystemCreatedAt)
                {
                    Caption = 'Created At';
                    trigger OnValidate()
                    begin
                        SentFields.Add('systemCreatedAt');
                    end;
                }
                field(systemModifiedAt; Rec.SystemModifiedAt)
                {
                    Caption = 'Modified At';
                    trigger OnValidate()
                    begin
                        SentFields.Add('systemModifiedAt');
                    end;
                }
            }
        }
    }

    trigger OnAfterGetRecord()
    var
        APIRecordExposedMgt: Codeunit "API Record Exposed Mgt.";
    begin
        Rec.SetKeepPlanStatus(false);
        LongDescriptionText := APIRecordExposedMgt.HtmlToPlainText(Rec.GetLongDescription());
    end;

    trigger OnNewRecord(BelowxRec: Boolean)
    begin
        Rec."Day Line No." := -1; // the API framework rejects a zero key before OnInsertRecord; replaced there when still untouched
        Clear(LongDescriptionText);
    end;

    trigger OnModifyRecord(): Boolean
    var
        IncomingRequestLogger: Codeunit "Incoming Request Logger";
    begin
        // AL cannot tell PATCH from PUT; both are logged as PATCH/PUT.
        IncomingRequestLogger.LogRecordWithMapAndExtra('PATCH/PUT', Page::"DayPlanningApi Opt", 'DayPlannings', Rec, GetPayloadFieldMap(), SentFields, GetPayloadExtra());
        ApplySentLongDescription(true);
        Clear(SentFields);
        IncomingRequestLogger.MarkCompleted(Page::"DayPlanningApi Opt", 'PATCH/PUT');
        exit(true);
    end;

    trigger OnDeleteRecord(): Boolean
    var
        IncomingRequestLogger: Codeunit "Incoming Request Logger";
    begin
        IncomingRequestLogger.LogRecordWithMap('DELETE', Page::"DayPlanningApi Opt", 'DayPlannings', Rec, GetPayloadFieldMap(), SentFields);
        Clear(SentFields);
        IncomingRequestLogger.MarkCompleted(Page::"DayPlanningApi Opt", 'DELETE');
        exit(true);
    end;

    trigger OnInsertRecord(BelowxRec: Boolean): Boolean
    var
        IncomingRequestLogger: Codeunit "Incoming Request Logger";
        APIKeyMgt: Codeunit "API Key Mgt Opt.";
    begin
        IncomingRequestLogger.LogRecordWithMapAndExtra('POST', Page::"DayPlanningApi Opt", 'DayPlannings', Rec, GetPayloadFieldMap(), SentFields, GetPayloadExtra());
        ApplySentLongDescription(false);
        Clear(SentFields);
        if Rec."Day Line No." = -1 then begin
            Rec.TestField("Job No.");
            Rec.TestField("Job Task No.");
            Rec."Day Line No." := APIKeyMgt.GetNextDayLineNo(Rec."Job No.", Rec."Job Task No.");
        end;
        IncomingRequestLogger.MarkCompleted(Page::"DayPlanningApi Opt", 'POST');
        exit(true);
    end;

    var
        SentFields: List of [Text];
        LongDescriptionText: Text;
        SentLongDescription: Text;

    // The blob is not part of the field map, so the logger gets it as an extra property.
    local procedure GetPayloadExtra() Extra: JsonObject
    begin
        if SentFields.Contains('longDescription') then
            Extra.Add('longDescription', SentLongDescription);
    end;

    // The blob holds HTML for the card's editor. No Rec.Modify here: the page's own insert/modify saves the blob.
    local procedure ApplySentLongDescription(RecordExists: Boolean)
    var
        APIRecordExposedMgt: Codeunit "API Record Exposed Mgt.";
    begin
        if not SentFields.Contains('longDescription') then
            exit;
        // unchanged plain text (round trip): keep the stored formatting
        if RecordExists then
            if APIRecordExposedMgt.IsSamePlainText(SentLongDescription, Rec.GetLongDescription()) then
                exit;
        Rec.WriteLongDescription(APIRecordExposedMgt.PlainTextToHtml(SentLongDescription));
    end;

    procedure GetPayloadFieldMap() FieldMap: Dictionary of [Text, Text]
    begin
        FieldMap.Add('SystemId', 'systemId');
        FieldMap.Add('Plan Date', 'taskDate');
        FieldMap.Add('Day Line No.', 'dayLineNo_');
        FieldMap.Add('Job No.', 'jobNo_');
        FieldMap.Add('Job Task No.', 'jobTaskNo_');
        FieldMap.Add('Sequence No.', 'sequnceNo_');
        FieldMap.Add('Requested Resource No.', 'requestedResourceNo');
        FieldMap.Add('Requested Pool Resource No.', 'requestedPoolResourceNo');
        FieldMap.Add('Assigned Resource No.', 'assignedResourceNo');
        FieldMap.Add('Assigned Pool Resource No.', 'assignedPoolResourceNo');
        FieldMap.Add('Description', 'description');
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
        FieldMap.Add('Start Time Realized', 'startTimeRealized');
        FieldMap.Add('End Time Realized', 'endTimeRealized');
        FieldMap.Add('Requested Hours', 'requestedHours');
        FieldMap.Add('Assigned Hours', 'assignedHours');
        FieldMap.Add('Realized Hours', 'realizedHours');
        FieldMap.Add('Worked Hours', 'workedHours');
        FieldMap.Add('Data Owner', 'dataOwner');
        FieldMap.Add('Requested Leader', 'requestedLeader');
        FieldMap.Add('Requested Team Leader', 'requestedTeamLeader');
        FieldMap.Add('Assigned Leader', 'assignedLeader');
        FieldMap.Add('Assigned Team Leader', 'assignedTeamLeader');
        FieldMap.Add('Order Intake No.', 'orderIntakeNo');
        FieldMap.Add('Skill', 'skill');
        FieldMap.Add('SystemCreatedAt', 'systemCreatedAt');
        FieldMap.Add('SystemModifiedAt', 'systemModifiedAt');
    end;
}
