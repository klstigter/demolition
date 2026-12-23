/// <summary>Quick request dialog: one-row add-in (skill, template, exclude days, dates), number of people and an optional deadline/window. One sequence per person.</summary>
page 50666 "Floating Quick Request"
{
    PageType = StandardDialog;
    Caption = 'New Quick Request';
    SourceTable = "Pre DayPlanning Request Buf.";
    SourceTableTemporary = true;
    InsertAllowed = false;
    DeleteAllowed = false;

    layout
    {
        area(Content)
        {
            group(General)
            {
                Caption = 'Request';

                usercontrol(RequestEditor; DHXFloatingQuickRequestAddin)
                {
                    ApplicationArea = All;

                    trigger ControlReady()
                    var
                        SequenceMgt: Codeunit "Day Planning Sequence Mgt.";
                        FloatingMgt: Codeunit "Floating Request Mgt.";
                        DailyOptimizerSetup: Record "Daily Optimizer Setup";
                        DefaultSkill: Text;
                    begin
                        if DailyOptimizerSetup.Get() then
                            DefaultSkill := DailyOptimizerSetup."Default Skill";
                        CurrPage.RequestEditor.Init(SequenceMgt.BuildSkillsJson(), SequenceMgt.BuildTemplatesJson(), DefaultSkill, FloatingMgt.GetTemplateCode(JobNo, JobTaskNo));
                    end;

                    trigger OnValuesChanged(PayloadJsonTxt: Text)
                    begin
                        ApplyValues(PayloadJsonTxt);
                    end;
                }
            }
            group(Limits)
            {
                Caption = 'Deadline and time window (optional)';

                field("Earliest Date"; Rec."Floating Earliest Date")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the earliest date the work may be done.';
                }
                field("Latest Date"; Rec."Floating Latest Date")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the deadline: the latest date the work may be done.';
                }
                field("Window Start"; Rec."Window Start")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the start of the period of the day in which the work must be done.';
                }
                field("Window End"; Rec."Window End")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the end of the period of the day in which the work must be done.';
                }
            }
        }
    }

    var
        JobNo: Code[20];
        JobTaskNo: Code[20];

    trigger OnOpenPage()
    begin
        Rec.Init();
        Rec."Entry No." := 1;
        Rec."No. of Resources" := 1;
        Rec."Floating Mode" := Rec."Floating Mode"::Recurring;
        Rec."Number of Occurrences" := 0;
        Rec."Skip Non-Working Days" := true;
        Rec."Date Locked" := false;
        Rec."Required Hours" := 0;
        Rec.Insert();
    end;

    trigger OnQueryClosePage(CloseAction: Action): Boolean
    var
        SkillErr: Label 'Select a skill.';
        TemplateErr: Label 'Select a Work-Hour Template.';
        DatesErr: Label 'Start Date must be on or before End Date.';
        WeekdayErr: Label 'Select at least one weekday.';
        PeopleErr: Label 'Number of people must be at least 1.';
    begin
        if CloseAction <> Action::OK then
            exit(true);
        if Rec.Skill = '' then
            Error(SkillErr);
        if Rec."Work-Hour Template" = '' then
            Error(TemplateErr);
        if (Rec."Start Date" = 0D) or (Rec."End Date" = 0D) or (Rec."Start Date" > Rec."End Date") then
            Error(DatesErr);
        if not (Rec.Monday or Rec.Tuesday or Rec.Wednesday or Rec.Thursday or Rec.Friday or Rec.Saturday or Rec.Sunday) then
            Error(WeekdayErr);
        if Rec."No. of Resources" < 1 then
            Error(PeopleErr);
        exit(true);
    end;

    procedure SetContext(NewJobNo: Code[20]; NewJobTaskNo: Code[20])
    begin
        JobNo := NewJobNo;
        JobTaskNo := NewJobTaskNo;
    end;

    /// <summary>Stores the add-in values in the buffer: weekdays = active in the template and not excluded.</summary>
    procedure ApplyValues(PayloadJsonTxt: Text)
    var
        FloatingMgt: Codeunit "Floating Request Mgt.";
        DayPlanningMgt: Codeunit "Day Plannings Mgt.";
        Payload: JsonObject;
        Active: Text;
        Excluded: Text;
        Weekday: Integer;
    begin
        Payload.ReadFrom(PayloadJsonTxt);
        Rec.Skill := CopyStr(GetPayloadText(Payload, 'skill'), 1, MaxStrLen(Rec.Skill));
        Rec."Work-Hour Template" := CopyStr(GetPayloadText(Payload, 'template'), 1, MaxStrLen(Rec."Work-Hour Template"));
        Rec."Start Date" := FloatingMgt.ParseIsoDate(GetPayloadText(Payload, 'startDate'));
        Rec."End Date" := FloatingMgt.ParseIsoDate(GetPayloadText(Payload, 'endDate'));
        if Evaluate(Rec."No. of Resources", GetPayloadText(Payload, 'noOfPeople')) then;
        Active := '|' + DayPlanningMgt.GetActiveWeekdaysText(Rec."Work-Hour Template") + '|';
        Excluded := ',' + GetPayloadText(Payload, 'excludedWeekdays') + ',';
        for Weekday := 1 to 7 do
            SetWeekday(Weekday, (StrPos(Active, '|' + Format(Weekday) + '|') > 0) and (StrPos(Excluded, ',' + Format(Weekday) + ',') = 0));
        Rec.Modify();
    end;

    local procedure GetPayloadText(Payload: JsonObject; PropertyName: Text): Text
    var
        Token: JsonToken;
    begin
        if Payload.Get(PropertyName, Token) then
            if not Token.AsValue().IsNull() then
                exit(Token.AsValue().AsText());
        exit('');
    end;

    local procedure SetWeekday(IsoWeekday: Integer; Value: Boolean)
    begin
        case IsoWeekday of
            1:
                Rec.Monday := Value;
            2:
                Rec.Tuesday := Value;
            3:
                Rec.Wednesday := Value;
            4:
                Rec.Thursday := Value;
            5:
                Rec.Friday := Value;
            6:
                Rec.Saturday := Value;
            7:
                Rec.Sunday := Value;
        end;
    end;

    procedure GetRequestBuffer(var RequestBuf: Record "Pre DayPlanning Request Buf.")
    begin
        RequestBuf := Rec;
    end;
}
