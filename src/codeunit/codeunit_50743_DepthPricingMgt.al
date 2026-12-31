codeunit 50743 "Depth Pricing Mgt."
{
    // Depth based sales pricing on the standard price engine (V16). A price list line with exactly the
    // depth of the line wins; otherwise only lines with Depth 0 apply. Subscribers must never raise errors.
    // Inherent permissions: the subscribers also run for users without the Demolition permission set.
    InherentPermissions = X;
    InherentEntitlements = X;

    procedure IsEnabled(): Boolean
    var
        DailyOptimizerSetup: Record "Daily Optimizer Setup";
    begin
        if not DailyOptimizerSetup.ReadPermission() then
            exit(false);
        DailyOptimizerSetup.SetLoadFields("Use Depth Pricing");
        if not DailyOptimizerSetup.Get() then
            exit(false);
        exit(DailyOptimizerSetup."Use Depth Pricing");
    end;

    local procedure SetBufferDepth(var PriceCalculationBuffer: Record "Price Calculation Buffer"; Depth: Decimal)
    begin
        if (PriceCalculationBuffer."Asset Type" <> PriceCalculationBuffer."Asset Type"::Item) or (Depth <= 0) then
            exit;
        if IsEnabled() then
            PriceCalculationBuffer.Depth := Round(Depth, 0.01);
    end;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Job Planning Line - Price", 'OnAfterFillBuffer', '', false, false)]
    local procedure OnAfterFillJobPlanningLineBuffer(var PriceCalculationBuffer: Record "Price Calculation Buffer"; JobPlanningLine: Record "Job Planning Line")
    begin
        SetBufferDepth(PriceCalculationBuffer, JobPlanningLine.Depth);
    end;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Job Journal Line - Price", 'OnAfterFillBuffer', '', false, false)]
    local procedure OnAfterFillJobJournalLineBuffer(var PriceCalculationBuffer: Record "Price Calculation Buffer"; JobJournalLine: Record "Job Journal Line")
    begin
        SetBufferDepth(PriceCalculationBuffer, JobJournalLine.Depth);
    end;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Sales Line - Price", 'OnAfterFillBuffer', '', false, false)]
    local procedure OnAfterFillSalesLineBuffer(var PriceCalculationBuffer: Record "Price Calculation Buffer"; SalesLine: Record "Sales Line")
    var
        JobPlanningLine: Record "Job Planning Line";
    begin
        // Only project invoice lines carry a depth: the one of their planning line
        if (PriceCalculationBuffer."Asset Type" <> PriceCalculationBuffer."Asset Type"::Item) or (SalesLine."Job Contract Entry No." = 0) then
            exit;
        if not IsEnabled() then
            exit;
        if not JobPlanningLine.ReadPermission() then
            exit;
        JobPlanningLine.SetCurrentKey("Job Contract Entry No.");
        JobPlanningLine.SetRange("Job Contract Entry No.", SalesLine."Job Contract Entry No.");
        JobPlanningLine.SetLoadFields(Depth);
        if JobPlanningLine.FindFirst() then
            SetBufferDepth(PriceCalculationBuffer, JobPlanningLine.Depth);
    end;

    // Always applied, also with the switch off (the buffer depth is then 0): depth lines stay hidden
    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Price Calculation Buffer Mgt.", 'OnAfterSetFilters', '', false, false)]
    local procedure OnAfterSetPriceListLineFilters(var PriceListLine: Record "Price List Line"; var PriceCalculationBuffer: Record "Price Calculation Buffer")
    begin
        if PriceCalculationBuffer."Price Type" <> PriceCalculationBuffer."Price Type"::Sale then
            exit;
        if PriceCalculationBuffer.Depth = 0 then
            PriceListLine.SetRange(Depth, 0)
        else
            PriceListLine.SetFilter(Depth, '%1|%2', 0, PriceCalculationBuffer.Depth);
    end;

    // Same pattern as the native Variant Code: the exact line beats the blank one
    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Price Calculation - V16", 'OnAfterIsImprovedLine', '', false, false)]
    local procedure OnAfterIsImprovedLine(PriceListLine: Record "Price List Line"; BestPriceListLine: Record "Price List Line"; var Result: Boolean)
    begin
        Result := Result or ((PriceListLine.Depth <> 0) and (BestPriceListLine.Depth = 0));
    end;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Price Calculation - V16", 'OnAfterIsDegradedLine', '', false, false)]
    local procedure OnAfterIsDegradedLine(PriceListLine: Record "Price List Line"; BestPriceListLine: Record "Price List Line"; var Result: Boolean)
    begin
        Result := Result or ((PriceListLine.Depth = 0) and (BestPriceListLine.Depth <> 0));
    end;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Price List Management", 'OnAfterSetAssetFilters', '', false, false)]
    local procedure OnAfterSetAssetFilters(PriceListLine: Record "Price List Line"; var DuplicatePriceListLine: Record "Price List Line")
    begin
        DuplicatePriceListLine.SetRange(Depth, PriceListLine.Depth);
    end;
}
