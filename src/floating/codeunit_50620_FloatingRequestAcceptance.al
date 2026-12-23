/// <summary>
/// Acceptance of floating requests into actual Day Planning (partial acceptance = the planner selects a subset of
/// complete slots). Accepting creates dated REQUESTED slots only: no resource assignment, no change of Plan Status
/// or commercial status. There is no COMMIT in this path: any error rolls the whole action back.
/// </summary>
codeunit 50620 "Floating Request Acceptance"
{
    var
        Validation: Codeunit "Floating Request Validation";

    /// <summary>Outstanding entry numbers of a scope: the whole task, one skill (SkillCode) or one sequence (SkillCode + SequenceNo).</summary>
    procedure ExpandScope(JobNo: Code[20]; JobTaskNo: Code[20]; SkillCode: Code[20]; SequenceNo: Integer; var EntryNos: List of [Integer])
    var
        FloatingRequest: Record "Floating Request";
        FloatingMgt: Codeunit "Floating Request Mgt.";
    begin
        FloatingMgt.GetOutstanding(JobNo, JobTaskNo, FloatingRequest);
        if SkillCode <> '' then
            FloatingRequest.SetRange(Skill, SkillCode);
        if (SkillCode <> '') and (SequenceNo > 0) then
            FloatingRequest.SetRange("Sequence No.", SequenceNo);
        if FloatingRequest.FindSet() then
            repeat
                if not EntryNos.Contains(FloatingRequest."Entry No.") then
                    EntryNos.Add(FloatingRequest."Entry No.");
            until FloatingRequest.Next() = 0;
    end;

    /// <summary>
    /// Checks the selection without writing anything. Versions may be empty (no stale check) or hold the version the
    /// UI saw for each id. Returns true when there is no error (warnings are allowed and must be acknowledged).
    /// </summary>
    procedure Preview(JobNo: Code[20]; JobTaskNo: Code[20]; EntryNos: List of [Integer]; Versions: List of [Integer]; var TempWarning: Record "Floating Request Warning" temporary): Boolean
    var
        FloatingRequest: Record "Floating Request";
        DayPlanning: Record "Day Planning";
        SkillCode: Record "Skill Code";
        Seen: List of [Integer];
        UsedSlots: List of [Text];
        SlotKey: Text;
        EntryNo: Integer;
        Index: Integer;
        RowOk: Boolean;
        NotFoundLbl: Label 'Floating Request %1 does not exist.', Comment = '%1=Entry No.';
        WrongTaskLbl: Label 'Floating Request %1 does not belong to job task %2 %3.', Comment = '%1=Entry No., %2=Job No., %3=Job Task No.';
        NotOutstandingLbl: Label 'Floating Request %1 is already accepted.', Comment = '%1=Entry No.';
        StaleLbl: Label 'Floating Request %1 was changed since you loaded it (version %2, you saw %3).', Comment = '%1=Entry No., %2=Current, %3=Seen';
        NoDateLbl: Label 'Floating Request %1 has no proposed date.', Comment = '%1=Entry No.';
        NoTimeLbl: Label 'Floating Request %1 needs a proposed start and end time.', Comment = '%1=Entry No.';
        BadIntervalLbl: Label 'Floating Request %1 has an invalid proposed time interval.', Comment = '%1=Entry No.';
        NoSkillLbl: Label 'Skill %1 of Floating Request %2 does not exist.', Comment = '%1=Skill, %2=Entry No.';
        SeqConflictLbl: Label 'Sequence %1 of skill %2 already has a Day Planning line on %3. Move the slot to another sequence.', Comment = '%1=Sequence No., %2=Skill, %3=Date';
        SeqConflictSelfLbl: Label 'Two selected slots share sequence %1 of skill %2 on %3. Move one to another sequence.', Comment = '%1=Sequence No., %2=Skill, %3=Date';
        NothingLbl: Label 'Nothing is selected.';
    begin
        if EntryNos.Count() = 0 then begin
            Validation.AddTaskWarning(TempWarning, JobNo, JobTaskNo, 'EMPTY', NothingLbl);
            SetLastToError(TempWarning);
        end;
        foreach EntryNo in EntryNos do
            if not Seen.Contains(EntryNo) then begin
                Seen.Add(EntryNo);
                Index += 1;
                RowOk := true;
                if not FloatingRequest.Get(EntryNo) then begin
                    Validation.AddTaskWarning(TempWarning, JobNo, JobTaskNo, 'NOT_FOUND', StrSubstNo(NotFoundLbl, EntryNo));
                    SetLastToError(TempWarning);
                    RowOk := false;
                end else begin
                    if (FloatingRequest."Job No." <> JobNo) or (FloatingRequest."Job Task No." <> JobTaskNo) then
                        RowOk := AddError(TempWarning, FloatingRequest, 'WRONG_TASK', StrSubstNo(WrongTaskLbl, EntryNo, JobNo, JobTaskNo));
                    if RowOk and (FloatingRequest.Status <> FloatingRequest.Status::Outstanding) then
                        RowOk := AddError(TempWarning, FloatingRequest, 'ACCEPTED', StrSubstNo(NotOutstandingLbl, EntryNo));
                    if RowOk and (Versions.Count() >= Index) then
                        if Versions.Get(Index) <> FloatingRequest."Version No." then
                            RowOk := AddError(TempWarning, FloatingRequest, 'STALE', StrSubstNo(StaleLbl, EntryNo, FloatingRequest."Version No.", Versions.Get(Index)));
                    if RowOk and (FloatingRequest."Proposed Date" = 0D) then
                        RowOk := AddError(TempWarning, FloatingRequest, 'NO_DATE', StrSubstNo(NoDateLbl, EntryNo));
                    if RowOk and ((FloatingRequest."Proposed Start Time" = 0T) or (FloatingRequest."Proposed End Time" = 0T)) then
                        RowOk := AddError(TempWarning, FloatingRequest, 'NO_TIME', StrSubstNo(NoTimeLbl, EntryNo));
                    if RowOk and (FloatingRequest."Proposed End Time" <= FloatingRequest."Proposed Start Time") then
                        RowOk := AddError(TempWarning, FloatingRequest, 'BAD_INTERVAL', StrSubstNo(BadIntervalLbl, EntryNo));
                    if RowOk and (StrLen(FloatingRequest.Skill) > MaxStrLen(SkillCode.Code)) then
                        RowOk := AddError(TempWarning, FloatingRequest, 'NO_SKILL', StrSubstNo(NoSkillLbl, FloatingRequest.Skill, EntryNo));
                    if RowOk then
                        if not SkillCode.Get(FloatingRequest.Skill) then
                            RowOk := AddError(TempWarning, FloatingRequest, 'NO_SKILL', StrSubstNo(NoSkillLbl, FloatingRequest.Skill, EntryNo));
                    if RowOk then begin
                        DayPlanning.SetRange("Job No.", FloatingRequest."Job No.");
                        DayPlanning.SetRange("Job Task No.", FloatingRequest."Job Task No.");
                        DayPlanning.SetRange(Skill, FloatingRequest.Skill);
                        DayPlanning.SetRange("Sequence No.", FloatingRequest."Sequence No.");
                        DayPlanning.SetRange("Plan Date", FloatingRequest."Proposed Date");
                        if not DayPlanning.IsEmpty() then
                            RowOk := AddError(TempWarning, FloatingRequest, 'SEQ_CONFLICT',
                                StrSubstNo(SeqConflictLbl, FloatingRequest."Sequence No.", FloatingRequest.Skill, FloatingRequest."Proposed Date"));
                    end;
                    if RowOk then begin
                        SlotKey := StrSubstNo('%1|%2|%3', FloatingRequest.Skill, FloatingRequest."Sequence No.", FloatingRequest."Proposed Date");
                        if UsedSlots.Contains(SlotKey) then
                            RowOk := AddError(TempWarning, FloatingRequest, 'SEQ_CONFLICT',
                                StrSubstNo(SeqConflictSelfLbl, FloatingRequest."Sequence No.", FloatingRequest.Skill, FloatingRequest."Proposed Date"))
                        else
                            UsedSlots.Add(SlotKey);
                    end;
                    if RowOk then
                        Validation.CheckSlot(FloatingRequest, TempWarning);
                end;
            end;
        Validation.CheckTask(JobNo, JobTaskNo, TempWarning);
        exit(not HasErrors(TempWarning));
    end;

    /// <summary>
    /// Creates one Requested Day Planning line per selected outstanding slot and marks the source accepted, all in
    /// the caller's transaction. Any structural problem raises an error (rolling everything back). Repeated or
    /// concurrent requests find the source no longer Outstanding and are rejected: no duplicate line can be created.
    /// Returns the number of accepted slots; warnings are returned for display (the caller has acknowledged them).
    /// </summary>
    procedure Accept(JobNo: Code[20]; JobTaskNo: Code[20]; EntryNos: List of [Integer]; Versions: List of [Integer]; var TempWarning: Record "Floating Request Warning" temporary): Integer
    var
        FloatingRequest: Record "Floating Request";
        SequenceMgt: Codeunit "Day Planning Sequence Mgt.";
        Done: List of [Integer];
        EntryNo: Integer;
        DayLineNo: Integer;
        FirstDate: Date;
        LastDate: Date;
    begin
        FloatingRequest.LockTable(); // re-read below sees the committed state; a concurrent acceptance waits here
        if not Preview(JobNo, JobTaskNo, EntryNos, Versions, TempWarning) then begin
            TempWarning.SetRange(Severity, TempWarning.Severity::Error);
            TempWarning.FindFirst();
            Error('%1', TempWarning.Message);
        end;
        foreach EntryNo in EntryNos do
            if not Done.Contains(EntryNo) then begin
                Done.Add(EntryNo);
                FloatingRequest.Get(EntryNo);
                OnBeforeInsertAcceptedSlot(FloatingRequest);
                DayLineNo := SequenceMgt.InsertRequestedSlot(FloatingRequest."Job No.", FloatingRequest."Job Task No.", FloatingRequest.Skill,
                    FloatingRequest."Sequence No.", FloatingRequest."Proposed Date", FloatingRequest."Proposed Start Time", FloatingRequest."Proposed End Time",
                    FloatingRequest."Idle Minutes", FloatingRequest."Required Hours", FloatingRequest."Order Intake No.", FloatingRequest."Entry No.",
                    FloatingRequest."Requested Resource No.");
                FloatingRequest.MarkAccepted(DayLineNo);
                if (FirstDate = 0D) or (FloatingRequest."Proposed Date" < FirstDate) then
                    FirstDate := FloatingRequest."Proposed Date";
                if FloatingRequest."Proposed Date" > LastDate then
                    LastDate := FloatingRequest."Proposed Date";
            end;
        // Same as the sequence generator: the Visual Bar grows to cover the new lines (never shrinks).
        SequenceMgt.ExtendJobTaskPlannedPeriod(JobNo, JobTaskNo, FirstDate, LastDate);
        TempWarning.Reset();
        exit(Done.Count());
    end;

    [IntegrationEvent(false, false)]
    procedure OnBeforeInsertAcceptedSlot(var FloatingRequest: Record "Floating Request")
    begin
    end;

    procedure HasErrors(var TempWarning: Record "Floating Request Warning" temporary): Boolean
    var
        Result: Boolean;
    begin
        TempWarning.Reset();
        TempWarning.SetRange(Severity, TempWarning.Severity::Error);
        Result := not TempWarning.IsEmpty();
        TempWarning.Reset();
        exit(Result);
    end;

    /// <summary>Plain text of the warnings/errors (one line each, at most MaxLines) for a confirm or message box.</summary>
    procedure FormatWarnings(var TempWarning: Record "Floating Request Warning" temporary; MaxLines: Integer): Text
    var
        TypeHelper: Codeunit "Type Helper";
        Result: Text;
        Lines: Integer;
        MoreLbl: Label '... and %1 more.', Comment = '%1=Count';
    begin
        TempWarning.Reset();
        if TempWarning.FindSet() then
            repeat
                Lines += 1;
                if Lines <= MaxLines then begin
                    Result += TypeHelper.LFSeparator() + StrSubstNo('[%1] %2', TempWarning.Code, TempWarning.Message);
                end;
            until TempWarning.Next() = 0;
        if Lines > MaxLines then begin
            Result += TypeHelper.LFSeparator() + StrSubstNo(MoreLbl, Lines - MaxLines);
        end;
        exit(Result);
    end;

    local procedure AddError(var TempWarning: Record "Floating Request Warning" temporary; FloatingRequest: Record "Floating Request"; WarningCode: Code[20]; MessageText: Text): Boolean
    begin
        Validation.AddWarning(TempWarning, FloatingRequest, TempWarning.Severity::Error, WarningCode, MessageText);
        exit(false);
    end;

    local procedure SetLastToError(var TempWarning: Record "Floating Request Warning" temporary)
    begin
        TempWarning.Reset();
        TempWarning.FindLast();
        TempWarning.Severity := TempWarning.Severity::Error;
        TempWarning.Modify();
    end;
}
