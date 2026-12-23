/// <summary>Test helper: makes the acceptance fail on its Nth slot to prove the whole action rolls back.</summary>
codeunit 60041 "Floating Accept Fail Helper"
{
    EventSubscriberInstance = Manual;

    var
        CallCount: Integer;
        FailAt: Integer;

    procedure FailOnCall(CallNo: Integer)
    begin
        FailAt := CallNo;
        CallCount := 0;
    end;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Floating Request Acceptance", OnBeforeInsertAcceptedSlot, '', false, false)]
    local procedure OnBeforeInsertAcceptedSlot(var FloatingRequest: Record "Floating Request")
    begin
        CallCount += 1;
        if CallCount = FailAt then
            Error('Simulated failure on slot %1', FloatingRequest."Entry No.");
    end;
}
