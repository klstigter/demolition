/// <summary>
/// Acceptance preview on the dates the CPO shows: applies the view-only dates (scrollbar move) and the undated
/// placements, builds the preview and then ROLLS EVERYTHING BACK (Error('') inside Codeunit.Run), so nothing is
/// saved before the planner presses Accept.
/// </summary>
codeunit 50622 "Floating Accept Preview Run"
{
    trigger OnRun()
    var
        FloatingMgt: Codeunit "Floating Request Mgt.";
        FloatingJson: Codeunit "Floating Request CPO Json";
    begin
        FloatingMgt.ApplyViewDates(Payload);
        FloatingJson.FillUndatedProposalsJson(Payload, Anchor);
        Result := FloatingJson.PreviewAcceptanceJson(Payload);
        Error('');
    end;

    var
        Payload: Text;
        Anchor: Date;
        Result: Text;

    procedure SetPayload(NewPayload: Text; NewAnchor: Date)
    begin
        Payload := NewPayload;
        Anchor := NewAnchor;
        Result := '';
    end;

    procedure GetResult(): Text
    begin
        exit(Result);
    end;
}
