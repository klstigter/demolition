// Bound by report "RepairData" only while it deletes all Default Dimensions.
codeunit 50742 "Skip Dimension Confirm Opt."
{
    EventSubscriberInstance = Manual;

    // IsHandled skips only the question; the Job Task Dimensions are still deleted (same as Yes).
    [EventSubscriber(ObjectType::Codeunit, Codeunit::DimensionManagement, 'OnUpdateJobTaskDimOnBeforConfirm', '', false, false)]
    local procedure SkipJobTaskDimConfirm(var IsHandled: Boolean)
    begin
        IsHandled := true;
    end;
}
