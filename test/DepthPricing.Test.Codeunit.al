codeunit 60043 "Depth Pricing Tests"
{
    // Depth based sales pricing (codeunit 50743). Own item, customer, project and price list;
    // every test ends with RollbackTestData(), so nothing (also not the setup switch) stays in the database.
    Subtype = Test;
    TestPermissions = Disabled;

    var
        LineNo: Integer;
        ItemNoTok: Label 'DPT-ITEM', Locked = true;
        CustomerNoTok: Label 'DPT-CUST', Locked = true;
        JobNoTok: Label 'DPT-JOB', Locked = true;
        TaskNoTok: Label '1000', Locked = true;
        PriceListTok: Label 'DPT-LIST', Locked = true;

    [Test]
    procedure ExactDepthGivesDepthPrice()
    var
        JobPlanningLine: Record "Job Planning Line";
    begin
        Initialize(true);
        AddPriceLine(8, 0, 4);
        AddNormalPriceLines();

        CreatePlanningLine(JobPlanningLine, 8, 5);

        CheckPrice(JobPlanningLine, 4);
        RollbackTestData();
    end;

    [Test]
    procedure ExactDepthWinsOverLowerNormalPrice()
    var
        JobPlanningLine: Record "Job Planning Line";
    begin
        Initialize(true);
        AddPriceLine(8, 0, 30);
        AddNormalPriceLines();

        CreatePlanningLine(JobPlanningLine, 8, 5);

        CheckPrice(JobPlanningLine, 30);
        RollbackTestData();
    end;

    [Test]
    procedure OtherDepthGivesNormalBestPrice()
    var
        JobPlanningLine: Record "Job Planning Line";
    begin
        Initialize(true);
        AddPriceLine(8, 0, 4);
        AddNormalPriceLines();

        CreatePlanningLine(JobPlanningLine, 8.07, 1);
        CheckPrice(JobPlanningLine, 20);
        CreatePlanningLine(JobPlanningLine, 8.07, 5);
        CheckPrice(JobPlanningLine, 18);
        RollbackTestData();
    end;

    [Test]
    procedure NoPriceLinesGivesItemCardPrice()
    var
        JobPlanningLine: Record "Job Planning Line";
    begin
        Initialize(true);

        CreatePlanningLine(JobPlanningLine, 8, 5);

        CheckPrice(JobPlanningLine, 25);
        RollbackTestData();
    end;

    [Test]
    procedure ManualSalesLineNeverSeesDepthPrice()
    var
        SalesHeader: Record "Sales Header";
        SalesLine: Record "Sales Line";
    begin
        Initialize(true);
        AddPriceLine(8, 0, 4);
        AddNormalPriceLines();

        SalesHeader.Init();
        SalesHeader."Document Type" := SalesHeader."Document Type"::Quote;
        SalesHeader.Insert(true);
        SalesHeader.Validate("Sell-to Customer No.", CustomerNoTok);
        SalesHeader.Modify(true);
        SalesLine.Init();
        SalesLine."Document Type" := SalesHeader."Document Type";
        SalesLine."Document No." := SalesHeader."No.";
        SalesLine."Line No." := 10000;
        SalesLine.Validate(Type, SalesLine.Type::Item);
        SalesLine.Validate("No.", ItemNoTok);
        SalesLine.Validate(Quantity, 5);

        CheckAmount(18, SalesLine."Unit Price", 'Sales line Unit Price');
        RollbackTestData();
    end;

    [Test]
    procedure ProjectInvoiceLineRepricesByPlanningDepth()
    var
        JobPlanningLine: Record "Job Planning Line";
        SalesHeader: Record "Sales Header";
        SalesLine: Record "Sales Line";
    begin
        Initialize(true);
        AddPriceLine(8, 0, 4);
        AddNormalPriceLines();
        CreatePlanningLine(JobPlanningLine, 8, 5);
        Check(JobPlanningLine."Job Contract Entry No." <> 0, 'The planning line has no Job Contract Entry No.');

        SalesHeader.Init();
        SalesHeader."Document Type" := SalesHeader."Document Type"::Invoice;
        SalesHeader.Insert(true);
        SalesHeader.Validate("Sell-to Customer No.", CustomerNoTok);
        SalesHeader.Modify(true);
        SalesLine.Init();
        SalesLine."Document Type" := SalesHeader."Document Type";
        SalesLine."Document No." := SalesHeader."No.";
        SalesLine."Line No." := 10000;
        SalesLine.Validate(Type, SalesLine.Type::Item);
        SalesLine.Validate("No.", ItemNoTok);
        // Linked as Job Create-Invoice does; BC only blocks a linked line when the user edits it (CurrFieldNo <> 0)
        SalesLine."Job No." := JobPlanningLine."Job No.";
        SalesLine."Job Task No." := JobPlanningLine."Job Task No.";
        SalesLine."Job Contract Entry No." := JobPlanningLine."Job Contract Entry No.";
        SalesLine.Validate(Quantity, 5);

        CheckAmount(4, SalesLine."Unit Price", 'Project invoice line Unit Price');
        RollbackTestData();
    end;

    [Test]
    procedure SwitchOffHidesDepthPrice()
    var
        JobPlanningLine: Record "Job Planning Line";
    begin
        Initialize(false);
        AddPriceLine(8, 0, 4);
        AddNormalPriceLines();

        CreatePlanningLine(JobPlanningLine, 8, 5);

        CheckPrice(JobPlanningLine, 18);
        RollbackTestData();
    end;

    [Test]
    procedure DepthChangeRepricesAndKeepsUnitCost()
    var
        JobPlanningLine: Record "Job Planning Line";
        UnitCost: Decimal;
    begin
        Initialize(true);
        AddPriceLine(8, 0, 4);
        AddPriceLine(25, 0, 12);
        AddNormalPriceLines();
        CreatePlanningLine(JobPlanningLine, 8, 5);
        // A manual unit cost must survive the repricing
        JobPlanningLine.Validate("Unit Cost", 3);
        JobPlanningLine.Modify(true);
        UnitCost := JobPlanningLine."Unit Cost";

        JobPlanningLine.Validate(Depth, 25);
        JobPlanningLine.Modify(true);
        CheckPrice(JobPlanningLine, 12);
        CheckAmount(UnitCost, JobPlanningLine."Unit Cost", 'Unit Cost');

        JobPlanningLine.Validate(Depth, 8.07);
        JobPlanningLine.Modify(true);
        CheckPrice(JobPlanningLine, 18);
        CheckAmount(UnitCost, JobPlanningLine."Unit Cost", 'Unit Cost');
        RollbackTestData();
    end;

    [Test]
    procedure DuplicateCheckIncludesDepth()
    var
        FirstLine: Record "Price List Line";
        SameDepth: Record "Price List Line";
        OtherDepth: Record "Price List Line";
        PriceListManagement: Codeunit "Price List Management";
    begin
        Initialize(true);
        FirstLine := AddPriceLine(8, 0, 4);

        OtherDepth := AddPriceLine(25, 0, 12);
        Check(not PriceListManagement.FindDuplicatePrice(OtherDepth), 'Another depth is not a duplicate.');

        SameDepth := AddPriceLine(8, 0, 5);
        Check(PriceListManagement.FindDuplicatePrice(SameDepth), 'The same depth is a duplicate.');
        RollbackTestData();
    end;

    local procedure Initialize(UseDepthPricing: Boolean)
    var
        DailyOptimizerSetup: Record "Daily Optimizer Setup";
        TemplateItem: Record Item;
        Item: Record Item;
        ItemUnitOfMeasure: Record "Item Unit of Measure";
        TemplateCustomer: Record Customer;
        Customer: Record Customer;
        JobPostingGroup: Record "Job Posting Group";
        Job: Record Job;
        JobTask: Record "Job Task";
        PriceListHeader: Record "Price List Header";
    begin
        LineNo := 0;
        if not DailyOptimizerSetup.Get() then begin
            DailyOptimizerSetup.Init();
            DailyOptimizerSetup.Insert();
        end;
        DailyOptimizerSetup."Use Depth Pricing" := UseDepthPricing;
        DailyOptimizerSetup.Modify();

        // Posting groups are copied from existing records; these are only read
        TemplateItem.SetFilter("Gen. Prod. Posting Group", '<>%1', '');
        TemplateItem.SetFilter("VAT Prod. Posting Group", '<>%1', '');
        TemplateItem.FindFirst();
        Item.Init();
        Item."No." := ItemNoTok;
        Item.Insert(true);
        ItemUnitOfMeasure.Init();
        ItemUnitOfMeasure."Item No." := Item."No.";
        ItemUnitOfMeasure.Code := TemplateItem."Base Unit of Measure";
        ItemUnitOfMeasure."Qty. per Unit of Measure" := 1;
        ItemUnitOfMeasure.Insert();
        Item.Type := Item.Type::"Non-Inventory"; // no availability warnings
        Item."Base Unit of Measure" := ItemUnitOfMeasure.Code;
        Item."Gen. Prod. Posting Group" := TemplateItem."Gen. Prod. Posting Group";
        Item."VAT Prod. Posting Group" := TemplateItem."VAT Prod. Posting Group";
        Item."Unit Price" := 25;
        Item."Unit Cost" := 7;
        Item.Modify();

        TemplateCustomer.SetRange(Blocked, TemplateCustomer.Blocked::" ");
        TemplateCustomer.SetFilter("Gen. Bus. Posting Group", '<>%1', '');
        TemplateCustomer.SetFilter("Customer Posting Group", '<>%1', '');
        TemplateCustomer.SetRange("Currency Code", '');
        TemplateCustomer.FindFirst();
        Customer.Init();
        Customer."No." := CustomerNoTok;
        Customer.Name := CustomerNoTok;
        Customer."Gen. Bus. Posting Group" := TemplateCustomer."Gen. Bus. Posting Group";
        Customer."VAT Bus. Posting Group" := TemplateCustomer."VAT Bus. Posting Group";
        Customer."Customer Posting Group" := TemplateCustomer."Customer Posting Group";
        Customer."Payment Terms Code" := TemplateCustomer."Payment Terms Code";
        Customer.Insert();

        JobPostingGroup.FindFirst();
        Job.Init();
        Job."No." := JobNoTok;
        Job.Insert();
        Job.Validate("Bill-to Customer No.", Customer."No.");
        Job."Job Posting Group" := JobPostingGroup.Code;
        Job.Status := Job.Status::Open;
        Job.Modify();
        JobTask.Init();
        JobTask."Job No." := Job."No.";
        JobTask."Job Task No." := TaskNoTok;
        JobTask."Job Task Type" := JobTask."Job Task Type"::Posting;
        JobTask.Insert(true);

        PriceListHeader.Init();
        PriceListHeader.Code := PriceListTok;
        PriceListHeader."Price Type" := PriceListHeader."Price Type"::Sale;
        PriceListHeader."Source Group" := PriceListHeader."Source Group"::Customer;
        PriceListHeader."Source Type" := PriceListHeader."Source Type"::"All Customers";
        PriceListHeader."Amount Type" := PriceListHeader."Amount Type"::Price;
        PriceListHeader.Status := PriceListHeader.Status::Active;
        PriceListHeader.Insert();
    end;

    local procedure AddNormalPriceLines()
    begin
        AddPriceLine(0, 1, 20);
        AddPriceLine(0, 5, 18);
    end;

    local procedure AddPriceLine(Depth: Decimal; MinimumQuantity: Decimal; UnitPrice: Decimal) PriceListLine: Record "Price List Line"
    begin
        LineNo += 10000;
        PriceListLine.Init();
        PriceListLine."Price List Code" := PriceListTok;
        PriceListLine."Line No." := LineNo;
        PriceListLine."Price Type" := PriceListLine."Price Type"::Sale;
        PriceListLine."Source Group" := PriceListLine."Source Group"::Customer;
        PriceListLine."Source Type" := PriceListLine."Source Type"::"All Customers";
        PriceListLine."Asset Type" := PriceListLine."Asset Type"::Item;
        PriceListLine."Asset No." := ItemNoTok;
        PriceListLine."Product No." := ItemNoTok;
        PriceListLine."Amount Type" := PriceListLine."Amount Type"::Price;
        PriceListLine."Minimum Quantity" := MinimumQuantity;
        PriceListLine."Unit Price" := UnitPrice;
        PriceListLine.Status := PriceListLine.Status::Active;
        PriceListLine.Depth := Depth;
        PriceListLine.Insert();
    end;

    local procedure CreatePlanningLine(var JobPlanningLine: Record "Job Planning Line"; Depth: Decimal; Quantity: Decimal)
    begin
        LineNo += 10000;
        JobPlanningLine.Init();
        JobPlanningLine."Job No." := JobNoTok;
        JobPlanningLine."Job Task No." := TaskNoTok;
        JobPlanningLine."Line No." := LineNo;
        JobPlanningLine.Validate("Line Type", JobPlanningLine."Line Type"::Billable);
        JobPlanningLine.Validate("Planning Date", WorkDate());
        JobPlanningLine.Validate(Type, JobPlanningLine.Type::Item);
        JobPlanningLine.Depth := Depth; // before "No."/Quantity, as the API does
        JobPlanningLine.Validate("No.", ItemNoTok);
        JobPlanningLine.Validate(Quantity, Quantity);
        JobPlanningLine.Insert(true);
    end;

    local procedure CheckPrice(JobPlanningLine: Record "Job Planning Line"; Expected: Decimal)
    begin
        CheckAmount(Expected, JobPlanningLine."Unit Price", 'Unit Price');
        CheckAmount(Expected * JobPlanningLine.Quantity, JobPlanningLine."Line Amount", 'Line Amount');
    end;

    local procedure CheckAmount(Expected: Decimal; Actual: Decimal; What: Text)
    begin
        Check(Expected = Actual, StrSubstNo('%1: expected %2, got %3.', What, Expected, Actual));
    end;

    local procedure Check(Condition: Boolean; ErrMsg: Text)
    begin
        if not Condition then
            Error(ErrMsg);
    end;

    local procedure RollbackTestData()
    begin
        asserterror Error('Rollback test data');
    end;
}
