/// <summary>
/// JSON contract of floating requests for the Capacity Planning Overview (page 50722 / control add-in).
/// Dates are ISO yyyy-MM-dd, times HH:mm, identity is always the Floating Request "id" (never an index or label).
/// </summary>
codeunit 50621 "Floating Request CPO Json"
{
    /// <summary>
    /// floatingSlots[] of a task: every slot (Outstanding and Accepted) as
    /// {id, version, job, task, skill, sequenceNo, relWorkday, requiredHours, requestedDate, dateLocked, earliest, latest,
    ///  reqStart, reqEnd, startLocked, endLocked, windowStart, windowEnd, proposedDate, proposedStart, proposedEnd,
    ///  proposedHours, status, orderIntakeNo, description, requestedResourceNo, requestedResourceName, idleMinutes,
    ///  acceptedDayLineNo, mappedDate, warnings:[{code, severity, message}]}. mappedDate = the date a relative slot would get for AnchorDate (empty
    /// when AnchorDate is 0D, the slot has no relative position, or it is accepted); nothing is saved.
    /// </summary>
    procedure BuildFloatingSlotsJson(JobNo: Code[20]; JobTaskNo: Code[20]; AnchorDate: Date): Text
    var
        FloatingRequest: Record "Floating Request";
        TempWarning: Record "Floating Request Warning" temporary;
        Resource: Record Resource;
        FloatingMgt: Codeunit "Floating Request Mgt.";
        Validation: Codeunit "Floating Request Validation";
        ResourceName: Text;
        Slots: JsonArray;
        Slot: JsonObject;
        Warnings: JsonArray;
        Warning: JsonObject;
        TemplateCode: Code[20];
        Result: Text;
    begin
        TemplateCode := FloatingMgt.GetTemplateCode(JobNo, JobTaskNo);
        FloatingRequest.SetCurrentKey("Job No.", "Job Task No.", Skill, "Sequence No.", "Relative Workday No.");
        FloatingRequest.SetRange("Job No.", JobNo);
        FloatingRequest.SetRange("Job Task No.", JobTaskNo);
        if FloatingRequest.FindSet() then
            repeat
                Clear(Slot);
                Slot.Add('id', FloatingRequest."Entry No.");
                Slot.Add('version', FloatingRequest."Version No.");
                Slot.Add('job', FloatingRequest."Job No.");
                Slot.Add('task', FloatingRequest."Job Task No.");
                Slot.Add('skill', FloatingRequest.Skill);
                Slot.Add('sequenceNo', FloatingRequest."Sequence No.");
                Slot.Add('relWorkday', FloatingRequest."Relative Workday No.");
                Slot.Add('requiredHours', FloatingRequest."Required Hours");
                Slot.Add('requestedDate', IsoDate(FloatingRequest."Requested Date"));
                Slot.Add('dateLocked', FloatingRequest."Date Locked");
                Slot.Add('earliest', IsoDate(FloatingRequest."Earliest Date"));
                Slot.Add('latest', IsoDate(FloatingRequest."Latest Date"));
                Slot.Add('reqStart', HhMm(FloatingRequest."Requested Start Time"));
                Slot.Add('reqEnd', HhMm(FloatingRequest."Requested End Time"));
                Slot.Add('startLocked', FloatingRequest."Start Time Locked");
                Slot.Add('endLocked', FloatingRequest."End Time Locked");
                Slot.Add('windowStart', HhMm(FloatingRequest."Window Start Time"));
                Slot.Add('windowEnd', HhMm(FloatingRequest."Window End Time"));
                Slot.Add('proposedDate', IsoDate(FloatingRequest."Proposed Date"));
                Slot.Add('proposedStart', HhMm(FloatingRequest."Proposed Start Time"));
                Slot.Add('proposedEnd', HhMm(FloatingRequest."Proposed End Time"));
                Slot.Add('proposedHours', FloatingRequest."Proposed Hours");
                Slot.Add('status', Format(FloatingRequest.Status));
                Slot.Add('orderIntakeNo', FloatingRequest."Order Intake No.");
                Slot.Add('description', FloatingRequest.Description);
                Slot.Add('requestedResourceNo', FloatingRequest."Requested Resource No.");
                ResourceName := '';
                if FloatingRequest."Requested Resource No." <> '' then begin
                    Resource.SetLoadFields(Name);
                    if Resource.Get(FloatingRequest."Requested Resource No.") then
                        ResourceName := Resource.Name;
                end;
                Slot.Add('requestedResourceName', ResourceName);
                Slot.Add('idleMinutes', FloatingRequest."Idle Minutes");
                Slot.Add('acceptedDayLineNo', FloatingRequest."Accepted Day Line No.");
                if (AnchorDate <> 0D) and (FloatingRequest.Status = FloatingRequest.Status::Outstanding) and (FloatingRequest."Relative Workday No." > 0) then
                    Slot.Add('mappedDate', IsoDate(FloatingMgt.MapRelativeWorkday(AnchorDate, FloatingRequest."Relative Workday No.", TemplateCode)))
                else
                    Slot.Add('mappedDate', '');
                Clear(Warnings);
                if FloatingRequest.Status = FloatingRequest.Status::Outstanding then begin
                    TempWarning.Reset();
                    TempWarning.DeleteAll();
                    Validation.CheckSlot(FloatingRequest, TempWarning);
                    if TempWarning.FindSet() then
                        repeat
                            Clear(Warning);
                            Warning.Add('code', TempWarning.Code);
                            Warning.Add('severity', Format(TempWarning.Severity));
                            Warning.Add('message', TempWarning.Message);
                            Warnings.Add(Warning);
                        until TempWarning.Next() = 0;
                end;
                Slot.Add('warnings', Warnings);
                Slots.Add(Slot);
            until FloatingRequest.Next() = 0;
        Slots.WriteTo(Result);
        exit(Result);
    end;

    /// <summary>
    /// Adds the floating keys to an already built CPO planning payload (a JSON object text) without parsing it:
    /// "floatingSlots" (all slots of the task), "floatingDaily" (proposed outstanding hours of the visible window),
    /// "anchorDate" (the view reference date) and "anchorWorkday1" (the date Workday 1 maps to for that anchor).
    /// Nothing is saved. Text that is not a JSON object is left unchanged.
    /// </summary>
    procedure AppendFloatingData(var PlanningDataJson: Text; JobNo: Code[20]; JobTaskNo: Code[20]; AnchorDate: Date; StartDate: Date; EndDate: Date)
    var
        FloatingMgt: Codeunit "Floating Request Mgt.";
        Trimmed: Text;
        Extra: Text;
        Workday1: Text;
    begin
        Trimmed := PlanningDataJson.TrimEnd();
        if (StrLen(Trimmed) < 2) or (CopyStr(Trimmed, StrLen(Trimmed), 1) <> '}') then
            exit;
        if AnchorDate <> 0D then
            Workday1 := IsoDate(FloatingMgt.MapRelativeWorkday(AnchorDate, 1, FloatingMgt.GetTemplateCode(JobNo, JobTaskNo)));
        Extra := ',"floatingSlots":' + BuildFloatingSlotsJson(JobNo, JobTaskNo, AnchorDate) +
                 ',"floatingDaily":' + BuildFloatingDailyJson(StartDate, EndDate) +
                 ',"anchorDate":"' + IsoDate(AnchorDate) + '"' +
                 ',"anchorWorkday1":"' + Workday1 + '"';
        if Trimmed = '{}' then
            Extra := CopyStr(Extra, 2);
        PlanningDataJson := CopyStr(Trimmed, 1, StrLen(Trimmed) - 1) + Extra + '}';
    end;

    /// <summary>Proposed OUTSTANDING hours per skill/date in [StartDate, EndDate]: [{date, skill, hours}] (one query on the overlay key).</summary>
    procedure BuildFloatingDailyJson(StartDate: Date; EndDate: Date): Text
    var
        FloatingQuery: Query "Floating Proposed Skill Hours";
        Rows: JsonArray;
        Row: JsonObject;
        Result: Text;
    begin
        FloatingQuery.SetRange(Status, Enum::"Floating Request Status"::Outstanding);
        FloatingQuery.SetFilter(ProposedDate, '<>%1', 0D);
        if (StartDate <> 0D) or (EndDate <> 0D) then
            if EndDate = 0D then
                FloatingQuery.SetFilter(ProposedDate, '%1..', StartDate)
            else
                FloatingQuery.SetRange(ProposedDate, StartDate, EndDate);
        FloatingQuery.Open();
        while FloatingQuery.Read() do begin
            Clear(Row);
            Row.Add('date', IsoDate(FloatingQuery.ProposedDate));
            Row.Add('skill', FloatingQuery.Skill);
            Row.Add('hours', FloatingQuery.RequiredHours);
            Rows.Add(Row);
        end;
        FloatingQuery.Close();
        Rows.WriteTo(Result);
        exit(Result);
    end;

    /// <summary>
    /// Before a preview/accept: materialises the placement the CPO displays for the payload's slots (selection or
    /// scope) that have no Proposed Date yet (see FillUndatedProposals). Returns the number of slots filled.
    /// </summary>
    procedure FillUndatedProposalsJson(PayloadJson: Text; Anchor: Date): Integer
    var
        FloatingMgt: Codeunit "Floating Request Mgt.";
        JobNo: Code[20];
        JobTaskNo: Code[20];
        EntryNos: List of [Integer];
        Versions: List of [Integer];
    begin
        ParseSelection(PayloadJson, JobNo, JobTaskNo, EntryNos, Versions);
        exit(FloatingMgt.FillUndatedProposals(JobNo, JobTaskNo, Anchor, EntryNos));
    end;

    /// <summary>
    /// Payload: {jobNo, taskNo, selection:[{id, version}]} for explicit slots, or {jobNo, taskNo, scope:"task"|"skill"|"sequence",
    /// skill?, sequenceNo?} for an aggregated selection (expanded server-side to the outstanding slots).
    /// Result: {ok, errors:n, warningCount:n, warnings:[{id, job, task, severity, code, message}]}.
    /// </summary>
    procedure PreviewAcceptanceJson(PayloadJson: Text): Text
    var
        TempWarning: Record "Floating Request Warning" temporary;
        Acceptance: Codeunit "Floating Request Acceptance";
        JobNo: Code[20];
        JobTaskNo: Code[20];
        EntryNos: List of [Integer];
        Versions: List of [Integer];
        Ok: Boolean;
    begin
        ParseSelection(PayloadJson, JobNo, JobTaskNo, EntryNos, Versions);
        Ok := Acceptance.Preview(JobNo, JobTaskNo, EntryNos, Versions, TempWarning);
        exit(BuildResult(Ok, 0, TempWarning));
    end;

    /// <summary>
    /// Same payload as PreviewAcceptanceJson. Previews first: if there is an error nothing is written and ok=false is
    /// returned with the errors; otherwise accepts. Result adds accepted:n. Unexpected runtime errors propagate (and
    /// roll the transaction back).
    /// </summary>
    procedure AcceptJson(PayloadJson: Text): Text
    var
        TempWarning: Record "Floating Request Warning" temporary;
        Acceptance: Codeunit "Floating Request Acceptance";
        JobNo: Code[20];
        JobTaskNo: Code[20];
        EntryNos: List of [Integer];
        Versions: List of [Integer];
        Accepted: Integer;
    begin
        ParseSelection(PayloadJson, JobNo, JobTaskNo, EntryNos, Versions);
        if not Acceptance.Preview(JobNo, JobTaskNo, EntryNos, Versions, TempWarning) then
            exit(BuildResult(false, 0, TempWarning));
        Clear(TempWarning);
        TempWarning.DeleteAll();
        Accepted := Acceptance.Accept(JobNo, JobTaskNo, EntryNos, Versions, TempWarning);
        exit(BuildResult(true, Accepted, TempWarning));
    end;

    local procedure ParseSelection(PayloadJson: Text; var JobNo: Code[20]; var JobTaskNo: Code[20]; var EntryNos: List of [Integer]; var Versions: List of [Integer])
    var
        Acceptance: Codeunit "Floating Request Acceptance";
        Root: JsonObject;
        Token: JsonToken;
        Selection: JsonArray;
        Item: JsonObject;
        Scope: Text;
        SkillCode: Code[20];
        SequenceNo: Integer;
        i: Integer;
        PayloadErr: Label 'The acceptance payload is not valid.';
    begin
        if not Root.ReadFrom(PayloadJson) then
            Error(PayloadErr);
        JobNo := CopyStr(GetText(Root, 'jobNo'), 1, MaxStrLen(JobNo));
        JobTaskNo := CopyStr(GetText(Root, 'taskNo'), 1, MaxStrLen(JobTaskNo));
        if Root.Get('selection', Token) then begin
            Selection := Token.AsArray();
            for i := 0 to Selection.Count() - 1 do begin
                Selection.Get(i, Token);
                Item := Token.AsObject();
                Item.Get('id', Token);
                EntryNos.Add(Token.AsValue().AsInteger());
                if Item.Get('version', Token) then
                    Versions.Add(Token.AsValue().AsInteger());
            end;
            if Versions.Count() <> EntryNos.Count() then
                Clear(Versions);
            exit;
        end;
        Scope := GetText(Root, 'scope');
        SkillCode := CopyStr(GetText(Root, 'skill'), 1, MaxStrLen(SkillCode));
        if Root.Get('sequenceNo', Token) then
            SequenceNo := Token.AsValue().AsInteger();
        if Scope = '' then
            Scope := 'task';
        if Scope = 'task' then
            SkillCode := '';
        if Scope = 'skill' then
            SequenceNo := 0;
        Acceptance.ExpandScope(JobNo, JobTaskNo, SkillCode, SequenceNo, EntryNos);
    end;

    local procedure BuildResult(Ok: Boolean; Accepted: Integer; var TempWarning: Record "Floating Request Warning" temporary): Text
    var
        Result: JsonObject;
        Warnings: JsonArray;
        Warning: JsonObject;
        Errors: Integer;
        ResultText: Text;
    begin
        TempWarning.Reset();
        if TempWarning.FindSet() then
            repeat
                Clear(Warning);
                Warning.Add('id', TempWarning."Floating Request Entry No.");
                Warning.Add('job', TempWarning."Job No.");
                Warning.Add('task', TempWarning."Job Task No.");
                Warning.Add('severity', Format(TempWarning.Severity));
                Warning.Add('code', TempWarning.Code);
                Warning.Add('message', TempWarning.Message);
                Warnings.Add(Warning);
                if TempWarning.Severity = TempWarning.Severity::Error then
                    Errors += 1;
            until TempWarning.Next() = 0;
        Result.Add('ok', Ok);
        Result.Add('accepted', Accepted);
        Result.Add('errors', Errors);
        Result.Add('warningCount', Warnings.Count() - Errors);
        Result.Add('warnings', Warnings);
        Result.WriteTo(ResultText);
        exit(ResultText);
    end;

    local procedure GetText(Obj: JsonObject; PropertyName: Text): Text
    var
        Token: JsonToken;
    begin
        if not Obj.Get(PropertyName, Token) then
            exit('');
        if Token.AsValue().IsNull() then
            exit('');
        exit(Token.AsValue().AsText());
    end;

    local procedure IsoDate(Value: Date): Text
    begin
        if Value = 0D then
            exit('');
        exit(Format(Value, 0, 9));
    end;

    local procedure HhMm(Value: Time): Text
    begin
        if Value = 0T then
            exit('');
        exit(CopyStr(Format(Value, 0, 9), 1, 5));
    end;
}
