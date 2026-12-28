page 50618 "Opti Job Task Card"
{
    Caption = 'Project Task Card';
    DataCaptionExpression = Rec.Caption();
    PageType = Card;
    SourceTable = "Job Task";
    RefreshOnActivate = true;

    layout
    {
        area(content)
        {
            group(General)
            {
                Caption = 'General';
                field("Job No."; Rec."Job No.")
                {
                    ApplicationArea = Jobs;
                    ToolTip = 'Specifies the number of the related project.';
                    trigger OnAssistEdit()
                    var
                        Job: Record Job;
                        JobCard: page "Opti Job Card";
                    begin
                        Job.get(rec."Job No.");
                        JobCard.SetRecord(Job);
                        JobCard.Run();
                    end;
                }
                field("Job Task No."; Rec."Job Task No.")
                {
                    ApplicationArea = Jobs;
                    ToolTip = 'Specifies the number of the related project task.';
                }
                field("Sell-to Customer No."; Rec."Sell-to Customer No.")
                {
                    ApplicationArea = Jobs;
                    ToolTip = 'Specifies the number of the customer who will receive the products and be billed by default for the project task.';
                }
                field(Description; Rec.Description)
                {
                    ApplicationArea = Jobs;
                    ToolTip = 'Specifies a description of the project task. You can enter anything that is meaningful in describing the task. The description is copied and used in descriptions on the project planning line.';
                }

                // field("Job Task Type"; Rec."Job Task Type")
                // {
                //     ApplicationArea = Jobs;
                //     ToolTip = 'Specifies the purpose of the account. Newly created accounts are automatically assigned the Posting account type, but you can change this. Choose the field to select one of the following five options:';
                //     Enabled = false;
                // }

                // field("Sell-to Customer No."; Rec."Sell-to Customer No.")
                // {
                //     ApplicationArea = Jobs;
                //     Caption = 'Customer No.';
                //     ToolTip = 'Specifies the number of the customer who will receive the products and be billed by default for the project task.';
                //     Visible = PerTaskBillingFieldsVisible;
                // }

                field("Sell-to Customer Name"; Rec."Sell-to Customer Name")
                {
                    ApplicationArea = Jobs;
                    Caption = 'Customer Name';
                    Importance = Promoted;
                    NotBlank = true;
                    Visible = PerTaskBillingFieldsVisible;
                    ToolTip = 'Specifies the name of the customer who will receive the products and be billed by default.';

                    trigger OnValidate()
                    begin
                        Rec.SelltoCustomerNoOnAfterValidate(Rec, xRec);
                        CurrPage.Update();
                    end;

                    trigger OnLookup(var Text: Text): Boolean
                    begin
                        exit(Rec.LookupSellToCustomerName(Text));
                    end;
                }
                field("Non Active"; Rec."Non Active")
                {
                    ApplicationArea = All;
                    Caption = 'Non Active';
                    ToolTip = 'Indicates that the project task is not active.';
                }
                group("Sell-to")
                {
                    Caption = 'Sell-to';
                    Visible = PerTaskBillingFieldsVisible;

                    field("Sell-to Address"; Rec."Sell-to Address")
                    {
                        ApplicationArea = Jobs;
                        Caption = 'Address';
                        Importance = Additional;
                        QuickEntry = false;
                        ToolTip = 'Specifies the address where the customer is located.';
                    }
                    field("Sell-to Address 2"; Rec."Sell-to Address 2")
                    {
                        ApplicationArea = Jobs;
                        Caption = 'Address 2';
                        Importance = Additional;
                        QuickEntry = false;
                        ToolTip = 'Specifies additional address information.';
                    }
                    field("Sell-to City"; Rec."Sell-to City")
                    {
                        ApplicationArea = Jobs;
                        Caption = 'City';
                        Importance = Additional;
                        QuickEntry = false;
                        ToolTip = 'Specifies the city of the customer on the sales document.';
                    }
                    group(Control60)
                    {
                        ShowCaption = false;
                        Visible = IsSellToCountyVisible;
                        field("Sell-to County"; Rec."Sell-to County")
                        {
                            ApplicationArea = Jobs;
                            CaptionClass = '5,1,' + Rec."Sell-to Country/Region Code";
                            Importance = Additional;
                            QuickEntry = false;
                            ToolTip = 'Specifies the state, province or county of the address.';
                        }
                    }
                    field("Sell-to Post Code"; Rec."Sell-to Post Code")
                    {
                        ApplicationArea = Jobs;
                        Caption = 'Post Code';
                        Importance = Additional;
                        QuickEntry = false;
                        ToolTip = 'Specifies the postal code.';
                    }
                    field("Sell-to Country/Region Code"; Rec."Sell-to Country/Region Code")
                    {
                        ApplicationArea = Jobs;
                        Caption = 'Country/Region Code';
                        Importance = Additional;
                        QuickEntry = false;
                        ToolTip = 'Specifies the country or region of the address.';

                        trigger OnValidate()
                        begin
                            IsSellToCountyVisible := FormatAddress.UseCounty(Rec."Sell-to Country/Region Code");
                        end;
                    }
                    field("Sell-to Contact No."; Rec."Sell-to Contact No.")
                    {
                        ApplicationArea = Jobs;
                        Caption = 'Contact No.';
                        Importance = Additional;
                        ToolTip = 'Specifies the number of the contact person that the sales document will be sent to.';

                        trigger OnLookup(var Text: Text): Boolean
                        begin
                            if not Rec.SelltoContactLookup() then
                                exit(false);
                            Text := Rec."Sell-to Contact No.";
                            SellToContact.Get(Rec."Sell-to Contact No.");
                            Rec."Sell-to Contact" := SellToContact.Name;
                            CurrPage.Update();
                            exit(true);
                        end;

                        trigger OnValidate()
                        begin
                            SellToContact.Get(Rec."Sell-to Contact No.");
                            Rec."Sell-to Contact" := SellToContact.Name;
                            CurrPage.Update();
                        end;
                    }
                    field("Sell-to Contact"; Rec."Sell-to Contact")
                    {
                        ApplicationArea = Jobs;
                        Caption = 'Contact';
                        Importance = Additional;
                        Editable = Rec."Sell-to Customer No." <> '';
                        ToolTip = 'Specifies the name of the person to contact at the customer.';
                    }
                }
                field("External Document No."; Rec."External Document No.")
                {
                    ApplicationArea = Jobs;
                    Visible = PerTaskBillingFieldsVisible;
                    Tooltip = 'Specifies a document number that refers to the customer''s or vendor''s numbering system.';
                }
                field("Your Reference"; Rec."Your Reference")
                {
                    ApplicationArea = Jobs;
                    Visible = PerTaskBillingFieldsVisible;
                    Tooltip = 'Specifies the customer''s reference. The content will be printed on sales documents.';
                }
                group("Bill-to")
                {
                    Caption = 'Bill-to';
                    field(BillToOptions; BillToOptions)
                    {
                        ApplicationArea = Jobs;
                        Caption = 'Bill-to';
                        ToolTip = 'Specifies the customer that the sales invoice will be sent to. Default (Customer): The same as the customer on the sales invoice. Another Customer: Any customer that you specify in the fields below.';

                        trigger OnValidate()
                        begin
                            if BillToOptions = BillToOptions::"Default (Customer)" then begin
                                Rec.Validate("Bill-to Customer No.", Rec."Sell-to Customer No.");
                                Rec.Validate("Bill-to Contact No.", Rec."Sell-to Contact No.");
                            end;

                            UpdateBillToInformationEditable();
                        end;
                    }
                    group(Control205)
                    {
                        ShowCaption = false;
                        Visible = not (BillToOptions = BillToOptions::"Default (Customer)");

                        field("Bill-to Customer No."; Rec."Bill-to Customer No.")
                        {
                            ApplicationArea = Jobs;
                            Importance = Promoted;
                            ToolTip = 'Specifies the number of the customer who pays for the project.';
                            Visible = false;

                            trigger OnValidate()
                            begin
                                CurrPage.Update();
                            end;
                        }
                        field("Bill-to Name"; Rec."Bill-to Name")
                        {
                            Caption = 'Name';
                            ApplicationArea = Jobs;
                            Importance = Promoted;
                            ToolTip = 'Specifies the name of the customer who pays for the project.';
                            Editable = ((BillToOptions = BillToOptions::"Another Customer") or ((BillToOptions = BillToOptions::"Custom Address") and not ShouldSearchForCustByName));
                            Enabled = ((BillToOptions = BillToOptions::"Another Customer") or ((BillToOptions = BillToOptions::"Custom Address") and not ShouldSearchForCustByName));
                            NotBlank = true;

                            trigger OnValidate()
                            begin
                                if not ((BillToOptions = BillToOptions::"Custom Address") and not ShouldSearchForCustByName) then begin
                                    if Rec.GetFilter("Bill-to Customer No.") = xRec."Bill-to Customer No." then
                                        if Rec."Bill-to Customer No." <> xRec."Bill-to Customer No." then
                                            Rec.SetRange("Bill-to Customer No.");

                                    CurrPage.Update();
                                end;
                            end;
                        }
                        field("Bill-to Address"; Rec."Bill-to Address")
                        {
                            Caption = 'Address';
                            ApplicationArea = Jobs;
                            Importance = Additional;
                            QuickEntry = false;
                            ToolTip = 'Specifies the address of the customer to whom you will send the invoice.';
                            Editable = BillToInformationEditable;
                            Enabled = BillToInformationEditable;
                        }
                        field("Bill-to Address 2"; Rec."Bill-to Address 2")
                        {
                            Caption = 'Address 2';
                            ApplicationArea = Jobs;
                            Importance = Additional;
                            QuickEntry = false;
                            ToolTip = 'Specifies an additional line of the address.';
                            Editable = BillToInformationEditable;
                            Enabled = BillToInformationEditable;
                        }
                        field("Bill-to City"; Rec."Bill-to City")
                        {
                            Caption = 'City';
                            ApplicationArea = Jobs;
                            Importance = Additional;
                            QuickEntry = false;
                            ToolTip = 'Specifies the city of the address.';
                            Editable = BillToInformationEditable;
                            Enabled = BillToInformationEditable;
                        }
                        group(Control56)
                        {
                            ShowCaption = false;
                            Visible = IsBillToCountyVisible;
                            field("Bill-to County"; Rec."Bill-to County")
                            {
                                ApplicationArea = Jobs;
                                CaptionClass = '5,1,' + Rec."Bill-to Country/Region Code";
                                QuickEntry = false;
                                Importance = Additional;
                                ToolTip = 'Specifies the county code of the customer''s billing address.';
                                Editable = BillToInformationEditable;
                                Enabled = BillToInformationEditable;
                            }
                        }
                        field("Bill-to Post Code"; Rec."Bill-to Post Code")
                        {
                            Caption = 'Post Code';
                            ApplicationArea = Jobs;
                            Importance = Additional;
                            QuickEntry = false;
                            ToolTip = 'Specifies the postal code of the customer who pays for the project.';
                            Editable = BillToInformationEditable;
                            Enabled = BillToInformationEditable;
                        }
                        field("Bill-to Country/Region Code"; Rec."Bill-to Country/Region Code")
                        {
                            Caption = 'Country/Region';
                            ApplicationArea = Jobs;
                            Importance = Additional;
                            QuickEntry = false;
                            ToolTip = 'Specifies the country/region code of the customer''s billing address.';
                            Editable = BillToInformationEditable;
                            Enabled = BillToInformationEditable;

                            trigger OnValidate()
                            begin
                                IsBillToCountyVisible := FormatAddress.UseCounty(Rec."Bill-to Country/Region Code");
                            end;
                        }
                        field("Bill-to Contact No."; Rec."Bill-to Contact No.")
                        {
                            Caption = 'Contact No.';
                            ApplicationArea = Jobs;
                            ToolTip = 'Specifies the number of the contact person at the customer''s billing address.';
                            Importance = Additional;
                            Editable = BillToInformationEditable;
                            Enabled = BillToInformationEditable;

                            trigger OnLookup(var Text: Text): Boolean
                            begin
                                if not Rec.BilltoContactLookup() then
                                    exit(false);
                                BillToContact.Get(Rec."Bill-to Contact No.");
                                Text := Rec."Bill-to Contact No.";
                                exit(true);
                            end;

                            trigger OnValidate()
                            begin
                                BillToContact.Get(Rec."Bill-to Contact No.");
                            end;
                        }
                        field("Bill-to Contact"; Rec."Bill-to Contact")
                        {
                            Caption = 'Contact';
                            ApplicationArea = Jobs;
                            Importance = Additional;
                            ToolTip = 'Specifies the name of the contact person at the customer who pays for the project.';
                            Editable = BillToInformationEditable;
                            Enabled = BillToInformationEditable;
                        }
                    }
                }
                group("Payment Terms")
                {
                    caption = 'Payment Terms';

                    field("Payment Terms Code"; Rec."Payment Terms Code")
                    {
                        ApplicationArea = Jobs;
                        Tooltip = 'Specifies a formula that calculates the payment due date, payment discount date, and payment discount amount.';
                    }
                    field("Payment Method Code"; Rec."Payment Method Code")
                    {
                        ApplicationArea = Jobs;
                        Tooltip = 'Specifies how to make payment, such as with bank transfer, cash, or check.';
                        Importance = Additional;
                    }
                }
                group("Ship-to")
                {
                    Caption = 'Ship-to';

                    field(ShippingOptions; ShipToOptions)
                    {
                        ApplicationArea = Jobs;
                        Caption = 'Ship-to';
                        ToolTip = 'Specifies the address that the products on the sales document are shipped to. Default (Sell-to Address): The same as the customer''s sell-to address. Alternate Ship-to Address: One of the customer''s alternate ship-to addresses. Custom Address: Any ship-to address that you specify in the fields below.';

                        trigger OnValidate()
                        var
                            ShipToAddress: Record "Ship-to Address";
                            ShipToAddressList: Page "Ship-to Address List";
                        begin
                            case ShipToOptions of
                                ShipToOptions::"Default (Sell-to Address)":
                                    begin
                                        Rec.Validate("Ship-to Code", '');
                                        Rec.SyncShipToWithSellTo();
                                    end;
                                ShipToOptions::"Alternate Shipping Address":
                                    begin
                                        ShipToAddress.SetRange("Customer No.", Rec."Sell-to Customer No.");
                                        ShipToAddressList.LookupMode := true;
                                        ShipToAddressList.SetTableView(ShipToAddress);

                                        if ShipToAddressList.RunModal() = ACTION::LookupOK then begin
                                            ShipToAddressList.GetRecord(ShipToAddress);
                                            Rec.Validate("Ship-to Code", ShipToAddress.Code);
                                            IsShipToCountyVisible := FormatAddress.UseCounty(ShipToAddress."Country/Region Code");
                                        end else
                                            ShipToOptions := ShipToOptions::"Custom Address";
                                    end;
                                ShipToOptions::"Custom Address":
                                    begin
                                        Rec.Validate("Ship-to Code", '');
                                        IsShipToCountyVisible := FormatAddress.UseCounty(Rec."Ship-to Country/Region Code");
                                    end;
                            end;
                        end;
                    }
                    group(Control202)
                    {
                        ShowCaption = false;
                        Visible = not (ShipToOptions = ShipToOptions::"Default (Sell-to Address)");
                        field("Ship-to Code"; Rec."Ship-to Code")
                        {
                            ApplicationArea = Jobs;
                            Caption = 'Code';
                            Editable = ShipToOptions = ShipToOptions::"Alternate Shipping Address";
                            Importance = Promoted;
                            ToolTip = 'Specifies the code for another shipment address than the customer''s own address, which is entered by default.';

                            trigger OnValidate()
                            var
                                ShipToAddress: Record "Ship-to Address";
                            begin
                                if (xRec."Ship-to Code" <> '') and (Rec."Ship-to Code" = '') then
                                    Error(EmptyShipToCodeErr);
                                if Rec."Ship-to Code" <> '' then begin
                                    ShipToAddress.Get(Rec."Sell-to Customer No.", Rec."Ship-to Code");
                                    IsShipToCountyVisible := FormatAddress.UseCounty(ShipToAddress."Country/Region Code");
                                end else
                                    IsShipToCountyVisible := false;
                            end;
                        }
                        field("Ship-to Name"; Rec."Ship-to Name")
                        {
                            ApplicationArea = Jobs;
                            Caption = 'Name';
                            Editable = ShipToOptions = ShipToOptions::"Custom Address";
                            ToolTip = 'Specifies the name that products on the sales document will be shipped to.';
                        }
                        field("Ship-to Name 2"; Rec."Ship-to Name 2")
                        {
                            ApplicationArea = Jobs;
                            Caption = 'Name 2';
                            Editable = ShipToOptions = ShipToOptions::"Custom Address";
                            Importance = Additional;
                            ToolTip = 'Specifies an additional part of the name that products on the sales document will be shipped to.';
                            QuickEntry = false;
                            Visible = false;
                        }
                        field("Ship-to Address"; Rec."Ship-to Address")
                        {
                            ApplicationArea = Jobs;
                            Caption = 'Address';
                            Editable = ShipToOptions = ShipToOptions::"Custom Address";
                            QuickEntry = false;
                            ToolTip = 'Specifies the address that products on the sales document will be shipped to.';
                        }
                        field("Ship-to Address 2"; Rec."Ship-to Address 2")
                        {
                            ApplicationArea = Jobs;
                            Caption = 'Address 2';
                            Editable = ShipToOptions = ShipToOptions::"Custom Address";
                            QuickEntry = false;
                            ToolTip = 'Specifies additional address information.';
                        }
                        field("Ship-to City"; Rec."Ship-to City")
                        {
                            ApplicationArea = Jobs;
                            Caption = 'City';
                            Editable = ShipToOptions = ShipToOptions::"Custom Address";
                            QuickEntry = false;
                            ToolTip = 'Specifies the city of the customer on the sales document.';
                        }
                        group(Control82)
                        {
                            ShowCaption = false;
                            Visible = IsShipToCountyVisible;
                            field("Ship-to County"; Rec."Ship-to County")
                            {
                                ApplicationArea = Jobs;
                                CaptionClass = '5,1,' + Rec."Ship-to Country/Region Code";
                                Editable = ShipToOptions = ShipToOptions::"Custom Address";
                                QuickEntry = false;
                                ToolTip = 'Specifies the state, province or county of the address.';
                            }
                        }
                        field("Ship-to Post Code"; Rec."Ship-to Post Code")
                        {
                            ApplicationArea = Jobs;
                            Caption = 'Post Code';
                            Editable = ShipToOptions = ShipToOptions::"Custom Address";
                            QuickEntry = false;
                            ToolTip = 'Specifies the postal code.';
                        }
                        field("Ship-to Country/Region Code"; Rec."Ship-to Country/Region Code")
                        {
                            ApplicationArea = Jobs;
                            Caption = 'Country/Region';
                            Editable = ShipToOptions = ShipToOptions::"Custom Address";
                            Importance = Additional;
                            QuickEntry = false;
                            ToolTip = 'Specifies the customer''s country/region.';

                            trigger OnValidate()
                            begin
                                IsShipToCountyVisible := FormatAddress.UseCounty(Rec."Ship-to Country/Region Code");
                            end;
                        }
                    }
                    field("Ship-to Contact"; Rec."Ship-to Contact")
                    {
                        ApplicationArea = Jobs;
                        Caption = 'Contact';
                        ToolTip = 'Specifies the name of the contact person at the address that products on the sales document will be shipped to.';
                    }
                }

            }
            Group(LongDescription)
            {
                Caption = 'Long Description';
                usercontrol(RichTextEditor; DHXRichTextAddin)
                {
                    ApplicationArea = All;

                    /// <summary>
                    /// Fires once when the DHTMLX RichText editor is ready.
                    /// Load the current record's blob content into the editor.
                    /// </summary>
                    trigger ControlReady()
                    begin
                        CurrPage.RichTextEditor.SetValue(Rec.GetDescription());
                    end;

                    /// <summary>
                    /// Fires ~800 ms after the user stops typing (debounced in JS).
                    /// Persist the HTML into the blob field on the record.
                    /// </summary>
                    trigger OnTextChanged(Html: Text)
                    begin
                        Rec.SetDescription(Html);
                    end;
                }
            }
            part(DayPlanningSequence; "Day Planning Sequence Part")
            {
                ApplicationArea = All;
                Caption = 'Day Planning Sequence';
            }
            part(FloatingRequests; "Floating Requests")
            {
                ApplicationArea = All;
                Caption = 'Floating Requests';
                SubPageLink = "Job No." = field("Job No."), "Job Task No." = field("Job Task No.");
            }
            group(Planning)
            {
                Caption = 'Planning';
                group(Duration)
                {
                    field("Project Manager"; Rec."Project Manager")
                    {
                        ApplicationArea = Jobs;
                        Caption = 'Project Manager';
                        ToolTip = 'Specifies the project manager for the project task. The project manager is based on the project manager on the related project planning line.';
                    }
                    field("Work Hour Template"; Rec."Work Hour Template")
                    {
                        ApplicationArea = Jobs;
                        ToolTip = 'Specifies the work hour template for the project task. The work hour template is based on the work hour template on the related project planning line.';
                    }
                    field("Planned Start Date"; Rec.VisualBarStartDate)
                    {
                        ApplicationArea = All;
                        Editable = false; //use assist edit to change the value
                        ToolTip = 'Specifies the start date for the project task. The date is based on the date on the related project planning line.';

                        trigger OnAssistEdit()
                        var
                            PlannedDateUpdater: Report "Job Task Planned Date Updater";
                            JobTask: Record "Job Task";
                        begin
                            if not JobTask.Get(Rec."Job No.", Rec."Job Task No.") then
                                exit; // new card: the task does not exist yet
                            PlannedDateUpdater.SetPlannedDates(Rec);
                            PlannedDateUpdater.RunModal();
                            Rec.Get(Rec."Job No.", Rec."Job Task No.");
                        end;
                    }
                    field("Planned End Date"; Rec.VisualBarEndDate)
                    {
                        ApplicationArea = All;
                        Editable = false; //use assist edit to change the value
                        ToolTip = 'Specifies the end date for the project task. The date is based on the date on the related project planning line.';
                    }
                    field(DurationTask; Rec.Duration)
                    {
                        ApplicationArea = All;
                        ToolTip = 'Specifies the duration of the project task in days.';
                        importance = Promoted;
                    }
                }

                group(ProgressAndConstraint)
                {
                    group(InProgress)
                    {
                        Caption = 'In Progress';

                        field("Estimated Hours"; Rec."Estimated Hours")
                        {
                            ApplicationArea = All;
                            ToolTip = 'Specifies the value of the Estimated Hours field.', Comment = '%';
                            importance = Promoted;
                        }

                        field(Progress; Rec.Progress)
                        {
                            ApplicationArea = Jobs;
                            ToolTip = 'Specifies the progress percentage (0-100) for this job task.';
                            importance = Promoted;
                        }
                        field("Total Worked Hours"; Rec."Total Assigned Hours")
                        {
                            ApplicationArea = Jobs;
                            ToolTip = 'Specifies the total worked hours from all related day plannings.';
                            importance = Promoted;
                        }
                    }
                    group(Constraint)
                    {
                        Caption = 'Constraint';

                        field("Constraint Type"; Rec."Constraint Type")
                        {
                            ApplicationArea = All;
                            ToolTip = 'Specifies the constraint of the project task.';
                        }
                        field("Constraint Date"; Rec."Constraint Date")
                        {
                            ApplicationArea = All;
                            ToolTip = 'Specifies the constraint date of the project task.';
                        }
                        field("Max Duration"; Rec."Max Duration")
                        {
                            ApplicationArea = All;
                            ToolTip = 'Specifies the maximum duration for the project task.';
                        }
                        field("Earliest Start Date"; Rec."Earliest Start Date")
                        {
                            ApplicationArea = All;
                            ToolTip = 'Specifies the earliest date work on the whole task may start. It applies together with the planning constraint.';
                        }
                        field("Latest Finish Date"; Rec."Latest Finish Date")
                        {
                            ApplicationArea = All;
                            ToolTip = 'Specifies the latest date work on the whole task may finish. It applies together with the planning constraint.';
                        }
                        field(FloatingPlanningStatus; FloatingPlanningStatus)
                        {
                            ApplicationArea = All;
                            Caption = 'Floating Planning Status';
                            Editable = false;
                            ToolTip = 'Specifies whether the floating requests of the task are still floating, partially accepted or fully accepted into Day Planning. It is derived from the Floating Request records.';
                        }
                    }
                }
            }
            group(Posting)
            {
                Caption = 'Posting';
                field("Job Posting Group"; Rec."Job Posting Group")
                {
                    ApplicationArea = Jobs;
                    ToolTip = 'Specifies the project posting group of the task.';
                }
                field("WIP Method"; Rec."WIP Method")
                {
                    ApplicationArea = Jobs;
                    ToolTip = 'Specifies the method that is used to calculate the value of work in process for the project.';
                }
                field("Location Code"; Rec."Location Code")
                {
                    ApplicationArea = Jobs;
                    ToolTip = 'Specifies the location code of the task.';
                }
                field("Bin Code"; Rec."Bin Code")
                {
                    ApplicationArea = Jobs;
                    ToolTip = 'Specifies a bin code for specific location of the task.';
                }
            }
            // group("Invoice and Shipping")
            // {
            //     Caption = 'Invoice and Shipping';
            //     Visible = PerTaskBillingFieldsVisible;


            // }
            group("Foreign Trade")
            {
                Caption = 'Foreign Trade';
                Visible = PerTaskBillingFieldsVisible;

                field("Invoice Currency Code"; Rec."Invoice Currency Code")
                {
                    ApplicationArea = Suite;
                    Editable = InvoiceCurrencyCodeEditable;
                    ToolTip = 'Specifies the currency code you want to apply when creating invoices for a project. By default, the invoice currency code for a project is based on what currency code is defined on the customer card.';
                }
                field("Price Calculation Method"; Rec."Price Calculation Method")
                {
                    Visible = ExtendedPriceEnabled;
                    ApplicationArea = Basic, Suite;
                    Importance = Promoted;
                    ToolTip = 'Specifies the default method of the unit price calculation.';
                }
                field("Language Code"; Rec."Language Code")
                {
                    ApplicationArea = Basic, Suite;
                    ToolTip = 'Specifies the language to be used on printouts for this project.';
                    Visible = false;
                }
            }

        }

        area(factboxes)
        {
            part(JobInformation; "Job Information FactBox")
            {
                ApplicationArea = Jobs;
                SubPageLink = "Job No." = field("Job No.");
            }
            part(ResourceSummaryFactbox; "Resource Summary FactBox")
            {
                ApplicationArea = Jobs;
                Caption = 'Resource Summary';

            }
            part(TaskLinkFactbox; "Task Link Factbox")
            {
                ApplicationArea = Jobs;
                SubPageLink = "Job No." = field("Job No."),
                              "Source Task No." = field("Job Task No.");
            }
            systempart(Control1900383207; Links)
            {
                ApplicationArea = RecordLinks;
                Visible = false;
            }
            systempart(Control1905767507; Notes)
            {
                ApplicationArea = Notes;
                Visible = false;
            }
        }
    }

    actions
    {
        area(Processing)
        {
            action(NewQuickFloatingRequest)
            {
                ApplicationArea = All;
                Caption = 'New Quick Request';
                Image = NewDocument;
                ToolTip = 'Creates floating requests for a small order: skill, Work-Hour Template, period, number of people and an optional deadline. One sequence per person.';

                trigger OnAction()
                var
                    QuickDialog: Page "Floating Quick Request";
                    RequestBuf: Record "Pre DayPlanning Request Buf." temporary;
                    FloatingMgt: Codeunit "Floating Request Mgt.";
                    CreatedMsg: Label '%1 floating request(s) created.', Comment = '%1=Count';
                begin
                    QuickDialog.SetContext(Rec."Job No.", Rec."Job Task No.");
                    if QuickDialog.RunModal() <> Action::OK then
                        exit;
                    QuickDialog.GetRequestBuffer(RequestBuf);
                    Message(CreatedMsg, FloatingMgt.GenerateRecurring(RequestBuf, Rec."Job No.", Rec."Job Task No."));
                    CurrPage.Update(false);
                end;
            }
            action(GenerateFloatingRequests)
            {
                ApplicationArea = All;
                Caption = 'Generate Floating Requests';
                Image = CreateLinesFromJob;
                ToolTip = 'Generates floating requests for several workdays or for recurring weekdays.';

                trigger OnAction()
                var
                    GenerateDialog: Page "Generate Pre DayPlannings";
                    RequestBuf: Record "Pre DayPlanning Request Buf.";
                    FloatingMgt: Codeunit "Floating Request Mgt.";
                    CreatedMsg: Label '%1 floating request(s) created.', Comment = '%1=Count';
                begin
                    GenerateDialog.SetFloatingContext(Rec."Job No.", Rec."Job Task No.", CopyStr(Rec.Description, 1, 100));
                    if GenerateDialog.RunModal() <> Action::OK then
                        exit;
                    GenerateDialog.GetRequestBuffer(RequestBuf);
                    Message(CreatedMsg, FloatingMgt.GenerateFromBuffer(RequestBuf, Rec."Job No.", Rec."Job Task No."));
                    CurrPage.Update(false);
                end;
            }
            action(AcceptSelectedFloatingRequests)
            {
                ApplicationArea = All;
                Caption = 'Accept Selected Floating Requests';
                Image = Approve;
                ToolTip = 'Checks the selected floating requests, shows the warnings and then creates the matching Requested time slots in Day Planning. No resource is assigned.';

                trigger OnAction()
                var
                    TempWarning: Record "Floating Request Warning" temporary;
                    Acceptance: Codeunit "Floating Request Acceptance";
                    EntryNos: List of [Integer];
                    NoVersions: List of [Integer];
                    AcceptedCount: Integer;
                    NothingErr: Label 'Select the outstanding floating requests to accept first.';
                    ErrorsMsg: Label 'The selection cannot be accepted:%1', Comment = '%1=List of errors';
                    ConfirmQst: Label 'There are warnings:%1\Accept anyway?', Comment = '%1=List of warnings';
                    DoneMsg: Label '%1 floating request(s) accepted into Day Planning.', Comment = '%1=Count';
                begin
                    CurrPage.FloatingRequests.Page.GetSelectedEntryNos(EntryNos);
                    if EntryNos.Count() = 0 then
                        Error(NothingErr);
                    if not Acceptance.Preview(Rec."Job No.", Rec."Job Task No.", EntryNos, NoVersions, TempWarning) then begin
                        Message(ErrorsMsg, Acceptance.FormatWarnings(TempWarning, 15));
                        exit;
                    end;
                    if not TempWarning.IsEmpty() then
                        if not Confirm(ConfirmQst, false, Acceptance.FormatWarnings(TempWarning, 15)) then
                            exit;
                    TempWarning.Reset();
                    TempWarning.DeleteAll();
                    AcceptedCount := Acceptance.Accept(Rec."Job No.", Rec."Job Task No.", EntryNos, NoVersions, TempWarning);
                    Message(DoneMsg, AcceptedCount);
                    CurrPage.Update(false);
                end;
            }
        }
        area(navigation)
        {
            group("Visuals")
            {
                Caption = 'Visuals';
                Image = Planning;

                action("Task Scheduler (Visual)")
                {
                    ApplicationArea = All;
                    Caption = 'Task Scheduler (Visual)';
                    Image = HumanResources;
                    ToolTip = 'Open the task scheduler for this project task.';

                    trigger OnAction()
                    var
                        DayPlanningScheduler: Page "DHX Scheduler (Project)";
                    begin
                        DayPlanningScheduler.SetJobTaskFilter(Rec."Job No.", Rec."Job Task No.");
                        DayPlanningScheduler.RunModal();
                    end;
                }
                action("Gantt (Visual)")
                {
                    ApplicationArea = All;
                    Caption = 'Gantt (Visual)';
                    Image = GanttChart;
                    ToolTip = 'Open the Gantt chart for this project task.';

                    trigger OnAction()
                    var
                        Gantt: Page "Gantt Demo DHX 2";
                    begin
                        Gantt.SetJobTaskFilter(Rec."Job No.", Rec."Job Task No.");
                        Gantt.RunModal();
                    end;
                }
                action("Resource Calender (Visual)")
                {
                    ApplicationArea = All;
                    Caption = 'Resource Calender (Visual)';
                    Image = Calendar;
                    ToolTip = 'Open the resource calendar for the resources assigned to this project task.';

                    trigger OnAction()
                    var
                        ResCalender: Page "Resource Calendar";
                        JobTaskVisualsMgt: Codeunit "Job Task Visuals Mgt.";
                        JobResource: Record Resource;
                    begin
                        JobTaskVisualsMgt.MarkTaskResources(Rec."Job No.", Rec."Job Task No.", JobResource);
                        ResCalender.SetResourceFilter(JobResource);
                        ResCalender.RunModal();
                    end;
                }
                action("Resource Scheduler (Visual)")
                {
                    ApplicationArea = All;
                    Caption = 'Resource Scheduler (Visual)';
                    Image = ResourcePlanning;
                    ToolTip = 'Open the resource scheduler for the resources assigned to this project task.';

                    trigger OnAction()
                    var
                        ResScheduler: Page "Resource Scheduler - TimeLine";
                        JobTaskVisualsMgt: Codeunit "Job Task Visuals Mgt.";
                        JobResource: Record Resource;
                    begin
                        JobTaskVisualsMgt.MarkTaskResources(Rec."Job No.", Rec."Job Task No.", JobResource);
                        ResScheduler.SetResourceNoFilter(JobResource);
                        ResScheduler.RunModal();
                    end;
                }
                action("Capacity (Visual)")
                {
                    ApplicationArea = All;
                    Caption = 'Capacity (Visual)';
                    Image = Capacity;
                    ToolTip = 'Open the capacity scheduler for the resources assigned to this project task.';

                    trigger OnAction()
                    var
                        ResScheduler: Page "DHX Scheduler (Pool Resource)";
                        JobTaskVisualsMgt: Codeunit "Job Task Visuals Mgt.";
                        JobResource: Record Resource;
                    begin
                        JobTaskVisualsMgt.MarkTaskResources(Rec."Job No.", Rec."Job Task No.", JobResource);
                        ResScheduler.SetResourceFilter(JobResource);
                        ResScheduler.RunModal();
                    end;
                }
                action("Request Assignment (Visual)")
                {
                    ApplicationArea = All;
                    Caption = 'Request and Assignment Board (Visual)';
                    Image = Allocations;
                    ToolTip = 'Open the request and assignment board for this project task.';

                    trigger OnAction()
                    var
                        ReqAssignBoard: Page "DHX Request Assignment Board";
                    begin
                        ReqAssignBoard.SetJobTaskFilter(Rec."Job No.", Rec."Job Task No.");
                        ReqAssignBoard.RunModal();
                    end;
                }
            }

            action(GanttChartDHX)
            {
                ApplicationArea = All;
                Image = GanttChart;
                Caption = 'Gantt Chart';
                //RunObject = page "Gantt Demo DHX 2";
                trigger OnAction()
                var
                    Gantt: page "Gantt Demo DHX 2";
                begin
                    Gantt.SetJobTaskFilter(Rec."Job No.", Rec."Job Task No.");
                    Gantt.RunModal();
                end;

            }
            action(GanttChartDHX_PerProject)
            {
                ApplicationArea = All;
                Image = GanttChart;
                Caption = 'Gantt Chart (Per Project)';
                //RunObject = page "Gantt Demo DHX 2";
                trigger OnAction()
                var
                    Gantt: page "Gantt Demo DHX 2";
                begin
                    Gantt.SetJobFilter(Rec."Job No.");
                    Gantt.RunModal();
                end;

            }
            action(Sequences)
            {
                ApplicationArea = All;
                Image = GanttChart;
                Caption = 'Sequences';
                ToolTip = 'Open the day planning sequences of this project task.';
                trigger OnAction()
                var
                    SequencePage: Page "Day Planning Sequence";
                begin
                    SequencePage.SetContext(Rec."Job No.", Rec."Job Task No.", '');
                    SequencePage.SetScopeFilters(Rec."Job No.", Rec."Job Task No.", '');
                    SequencePage.SetNoPeriodFilter(); // same as the FastTab: all data, positioned on today
                    SequencePage.RunModal();
                end;
            }
            action(DayPlannings)
            {
                ApplicationArea = All;
                Caption = 'Day plannings';
                Image = HumanResources;
                ShortCutKey = 'Alt+D';
                ToolTip = 'View or edit dimensions, such as area, project, or department, that you can assign to sales and purchase documents to distribute costs and analyze transaction history.';
                trigger OnAction()
                var
                    ResourcePage: Page "Day Plannings";
                    DayPlanning: Record "Day Planning";
                begin
                    DayPlanning.SetRange("Job No.", Rec."Job No.");
                    DayPlanning.SetRange("Job Task No.", Rec."Job Task No.");
                    ResourcePage.SetTableView(DayPlanning);
                    ResourcePage.Run();
                end;
            }
            action(PrepareInvoiceLines)
            {
                ApplicationArea = All;
                Caption = 'Transfer to planning line';
                Image = Invoice;
                ToolTip = 'Creates billable Project Planning Lines, grouped by Skill, from posted Day Planning usage that has not yet been invoiced.';
                trigger OnAction()
                var
                    JobInvoicePrepMgt: Codeunit "Job Planning Lines Prep. Mgt.";
                    LinesCreated: Integer;
                    ProcessedCount: Integer;
                    AlreadyLinkedCount: Integer;
                    NotPostedCount: Integer;
                    SkippedOtherCount: Integer;
                begin
                    LinesCreated := JobInvoicePrepMgt.PrepareJobPlanningLines(Rec."Job No.", Rec."Job Task No.", ProcessedCount, AlreadyLinkedCount, NotPostedCount, SkippedOtherCount);
                    CurrPage.Update();
                    Message(JobInvoicePrepMgt.FormatResultMessage(LinesCreated, ProcessedCount, AlreadyLinkedCount, NotPostedCount, SkippedOtherCount));
                end;
            }
            action("DayPlanningsVisual")
            {
                ApplicationArea = All;
                Image = HumanResources;
                Caption = 'Task Scheduler';

                trigger OnAction()
                var
                    DayPlanningScheduler: page "DHX Scheduler (Project)";
                begin
                    DayPlanningScheduler.SetJobTaskFilter(Rec."Job No.", Rec."Job Task No.");
                    DayPlanningScheduler.RunModal();
                end;
            }
            action(ResourcesSummary)
            {
                ApplicationArea = All;
                Caption = 'Resources Summary';
                Image = HumanResources;
                ShortCutKey = 'Alt+D';
                ToolTip = 'View or edit dimensions, such as area, project, or department, that you can assign to sales and purchase documents to distribute costs and analyze transaction history.';
                trigger OnAction()
                var
                    ResourcePage: Page "Resource DayPlanning Summary";
                begin
                    ResourcePage.LoadData(Rec."Job No.", Rec."Job Task No.");
                    ResourcePage.Run();

                end;
            }
            action(CapacityPlanningOverviewAct)
            {
                ApplicationArea = All;
                Image = Planning;
                Caption = 'Capacity Planning Overview';
                trigger OnAction()
                var
                    CPO: Page "Capacity Planning Overview";
                    RequestedHours: Decimal;
                    AssignedHours: Decimal;
                begin
                    // Title-bar audit-totals box (5th/final design, 2026-09-15 - see Capacity
                    // Planning Overview's own project memory,
                    // [[project_cpo_section3_exclude_flip_2026-09-15]]): computed ONCE here, at the
                    // moment the page is opened, as a FIXED SNAPSHOT - not recomputed on every
                    // refresh inside page 50722 anymore (that was the superseded 4th design).
                    // Window is a fixed 30 days from today (Today()), independent of whatever
                    // "Days to show"/Reset Position the user later does inside page 50722. Reuses
                    // the same "Planning Date Filter" FlowFilter + "Total Requested Hours"/"Total
                    // Assigned Hours" FlowFields (tableext 50605) the 4th design already used.
                    Rec.SetRange("Planning Date Filter", Today(), Today() + 29);
                    Rec.CalcFields("Total Requested Hours", "Total Assigned Hours");
                    RequestedHours := Rec."Total Requested Hours";
                    AssignedHours := Rec."Total Assigned Hours";

                    // TEMP DIAGNOSTIC (remove after confirming) - shows what BC itself computed,
                    // BEFORE it's handed to the control add-in, for side-by-side comparison against
                    // the JS-side alert() in wrapper.js's SetPlanningData.
                    //Message('BC computed (Job %1/%2, window %3): Requested=%5 Assigned=%6', Rec."Job No.", Rec."Job Task No.", Rec.getfilter("Planning Date Filter"), Rec.getfilter("Planning Date Filter"), RequestedHours, AssignedHours);

                    CPO.SetJobTask(Rec."Job No.", Rec."Job Task No.", RequestedHours, AssignedHours);
                    CPO.Run();
                end;
            }
            action(ShowJobLedgerEntries)
            {
                ApplicationArea = All;
                Caption = 'Show Job Ledger Entries';
                Image = JobLedger;
                RunObject = Page "Job Ledger Entries";
                RunPageLink = "Job No." = field("Job No."),
                              "Job Task No." = field("Job Task No.");
                RunPageView = sorting("Job No.", "Job Task No.", "Entry Type", "Posting Date")
                              order(descending);
                ToolTip = 'View the posted project ledger entries for this project and project task.';
            }
            action(ShowSummary)
            {
                ApplicationArea = All;
                Caption = 'Show Summary';
                Image = ViewDetails;
                ToolTip = 'View the day planning summary for this project task.';
                trigger OnAction()
                var
                    SummaryPage: Page "Summary View";
                begin
                    SummaryPage.LoadDataSet(Rec."Job No.", Rec."Job Task No.");
                    SummaryPage.SetJobAndJobTaskVisibility(false);
                    SummaryPage.Run();
                end;
            }
            action(ShowSkillHoursSummary)
            {
                ApplicationArea = All;
                Caption = 'Skill Hours Summary';
                Image = ResourceGroup;
                ToolTip = 'View requested hours per skill code, year and week for this project task.';
                trigger OnAction()
                var
                    SkillHoursPage: Page "Skill Hours Summary";
                begin
                    SkillHoursPage.LoadContext(Rec."Job No.", Rec."Job Task No.");
                    SkillHoursPage.Run();
                end;
            }
            group(ActionGroupFS)
            {
                Caption = 'Dynamics 365 Field Service';
                Visible = false;
                ObsoleteReason = 'Field Service is moved to Field Service Integration app.';
                ObsoleteState = Pending;
                ObsoleteTag = '25.0';

                action(CRMGoToProduct)
                {
                    ApplicationArea = Suite;
                    Caption = 'Project Task in Field Service';
                    Image = CoupledItem;
                    ToolTip = 'Open the coupled Dynamics 365 Field Service entity.';
                    ObsoleteReason = 'Field Service is moved to Field Service Integration app.';
                    ObsoleteState = Pending;
                    ObsoleteTag = '25.0';

                    trigger OnAction()
                    var
                        CRMIntegrationManagement: Codeunit "CRM Integration Management";
                    begin
                        CRMIntegrationManagement.ShowCRMEntityFromRecordID(Rec.RecordId);
                    end;
                }
                action(CRMSynchronizeNow)
                {
                    AccessByPermission = TableData "CRM Integration Record" = IM;
                    ApplicationArea = Suite;
                    Caption = 'Synchronize';
                    Image = Refresh;
                    ToolTip = 'Send updated data to Dynamics 365 Field Service.';
                    ObsoleteReason = 'Field Service is moved to Field Service Integration app.';
                    ObsoleteState = Pending;
                    ObsoleteTag = '25.0';

                    trigger OnAction()
                    var
                        CRMIntegrationManagement: Codeunit "CRM Integration Management";
                    begin
                        CRMIntegrationManagement.UpdateOneNow(Rec.RecordId);
                    end;
                }
                group(Coupling)
                {
                    Caption = 'Coupling', Comment = 'Coupling is a noun';
                    Image = LinkAccount;
                    ToolTip = 'Create, change, or delete a coupling between the Business Central record and a Dynamics 365 Field Service record.';
                    ObsoleteReason = 'Field Service is moved to Field Service Integration app.';
                    ObsoleteState = Pending;
                    ObsoleteTag = '25.0';
                    action(ManageCRMCoupling)
                    {
                        AccessByPermission = TableData "CRM Integration Record" = IM;
                        ApplicationArea = Suite;
                        Caption = 'Set Up Coupling';
                        Image = LinkAccount;
                        ToolTip = 'Create or modify the coupling to a Dynamics 365 Field Service product.';
                        ObsoleteReason = 'Field Service is moved to Field Service Integration app.';
                        ObsoleteState = Pending;
                        ObsoleteTag = '25.0';

                        trigger OnAction()
                        var
                            CRMIntegrationManagement: Codeunit "CRM Integration Management";
                        begin
                            CRMIntegrationManagement.DefineCoupling(Rec.RecordId);
                        end;
                    }
                    action(DeleteCRMCoupling)
                    {
                        AccessByPermission = TableData "CRM Integration Record" = D;
                        ApplicationArea = Suite;
                        Caption = 'Delete Coupling';
                        Image = UnLinkAccount;
                        ToolTip = 'Delete the coupling to a Dynamics 365 Field Service product.';
                        ObsoleteReason = 'Field Service is moved to Field Service Integration app.';
                        ObsoleteState = Pending;
                        ObsoleteTag = '25.0';

                        trigger OnAction()
                        var
                            CRMCouplingManagement: Codeunit "CRM Coupling Management";
                        begin
                            CRMCouplingManagement.RemoveCoupling(Rec.RecordId);
                        end;
                    }
                }
                action(ShowLog)
                {
                    ApplicationArea = Suite;
                    Caption = 'Synchronization Log';
                    Image = Log;
                    ToolTip = 'View integration synchronization jobs for the resource table.';
                    ObsoleteReason = 'Field Service is moved to Field Service Integration app.';
                    ObsoleteState = Pending;
                    ObsoleteTag = '25.0';

                    trigger OnAction()
                    var
                        CRMIntegrationManagement: Codeunit "CRM Integration Management";
                    begin
                        CRMIntegrationManagement.ShowLog(Rec.RecordId);
                    end;
                }
            }
        }
        area(reporting)
        {
            action("Report Job Task Quote")
            {
                ApplicationArea = Suite;
                Caption = 'Preview Project Task Quote';
                Image = "Report";
                ToolTip = 'Open the Project Task Quote report.';
                Visible = PerTaskBillingFieldsVisible;

                trigger OnAction()
                var
                    JobTask: Record "Job Task";
                    ReportSelection: Record "Report Selections";
                begin
                    JobTask.SetCurrentKey("Job No.", "Job Task No.");
                    JobTask.SetFilter("Job No.", Rec."Job No.");
                    JobTask.SetFilter("Job Task No.", Rec."Job Task No.");
                    ReportSelection.PrintWithDialogForCust(
                        ReportSelection.Usage::"Job Task Quote", JobTask, true, Rec.FieldNo("Bill-to Customer No."));
                end;
            }
            action("Send Job Task Quote")
            {
                ApplicationArea = Suite;
                Caption = 'Send Project Task Quote';
                Image = SendTo;
                ToolTip = 'Send the project task quote to the customer. You can change the way that the document is sent in the window that appears.';
                Visible = PerTaskBillingFieldsVisible;

                trigger OnAction()
                begin
                    Codeunit.Run(Codeunit::"Job Tasks-Send", Rec);
                end;
            }
        }
        area(Promoted)
        {
            group(Visuals_Ref)
            {
                Caption = 'Planning';
                ShowAs = SplitButton;
                Image = Planning;
                actionref("Task Scheduler (Visual) actionref"; "Task Scheduler (Visual)") { }
                actionref("Gantt (Visual) actionref"; "Gantt (Visual)") { }
                actionref("Resource Calender (Visual) actionref"; "Resource Calender (Visual)") { }
                actionref("Resource Scheduler (Visual) actionref"; "Resource Scheduler (Visual)") { }
                actionref("Capacity (Visual) actionref"; "Capacity (Visual)") { }
                actionref("Request Assignment (Visual) actionref"; "Request Assignment (Visual)") { }
            }
            group(Category_Process)
            {
                Caption = 'Process', Comment = 'Generated from the PromotedActionCategories property index 1.';

                group(Category_Category6)
                {
                    Caption = 'Gantt Chart', Comment = 'Generated from the PromotedActionCategories property index 5.';
                    ShowAs = SplitButton;

                    actionref(GanttChartDHX_Promoted; GanttChartDHX)
                    {
                    }
                    actionref(GanttChartDHX_PerProject_Promoted; GanttChartDHX_PerProject)
                    {
                    }
                    actionref(Sequences_Promoted; Sequences)
                    {
                    }
                }
                actionref(DayPlannings_Promoted; DayPlannings)
                {
                }
                actionref(DayPlanningVisual_Promoted; DayPlanningsVisual)
                {
                }
                actionref(PrepareInvoiceLines_Promoted; PrepareInvoiceLines)
                {
                }
                actionref(CapacityPlanningOverviewAct_Promoted; CapacityPlanningOverviewAct)
                {
                }
                actionref(NewQuickFloatingRequest_Promoted; NewQuickFloatingRequest)
                {
                }
                actionref(GenerateFloatingRequests_Promoted; GenerateFloatingRequests)
                {
                }
                actionref(AcceptSelectedFloatingRequests_Promoted; AcceptSelectedFloatingRequests)
                {
                }
                actionref(ShowJobLedgerEntries_Promoted; ShowJobLedgerEntries)
                {
                }
                actionref(ShowSummary_Promoted; ShowSummary)
                {
                }
                actionref(ShowSkillHoursSummary_Promoted; ShowSkillHoursSummary)
                {
                }

            }
            group(Category_Category8)
            {
                Caption = 'Print/Send', Comment = 'Generated from the PromotedActionCategories property index 7.';

                actionref("Report Job Task Quote_Promoted"; "Report Job Task Quote")
                {
                }
                actionref("Send Job Task Quote_Promoted"; "Send Job Task Quote")
                {
                }
            }
        }
    }

    var
        SellToContact: Record Contact;
        BillToContact: Record Contact;
        FormatAddress: Codeunit "Format Address";
        GlobalSessionVar: Codeunit "Global Session Var Opt.";
        BillToInformationEditable: Boolean;
        InvoiceCurrencyCodeEditable: Boolean;
        IsBillToCountyVisible: Boolean;
        IsSellToCountyVisible: Boolean;
        IsShipToCountyVisible: Boolean;
        ExtendedPriceEnabled: Boolean;
        EmptyShipToCodeErr: Label 'The Code field can only be empty if you select Custom Address in the Ship-to field.';

    protected var
        ShipToOptions: Enum "Sales Ship-to Options";
        BillToOptions: Enum "Sales Bill-to Options";
        ShouldSearchForCustByName: Boolean;
        PerTaskBillingFieldsVisible: Boolean;
        FloatingPlanningStatus: Enum "Floating Planning Status";

    trigger OnAfterGetCurrRecord()
    begin
        if GuiAllowed() then
            SetControlVisibility();
        CurrPage.ResourceSummaryFactbox.Page.SetContext(Rec."Job No.", Rec."Job Task No.");
        CurrPage.DayPlanningSequence.Page.SetContext(Rec."Job No.", Rec."Job Task No.", '');

    end;

    trigger OnAfterGetRecord()
    begin
        FloatingPlanningStatus := Rec.GetFloatingPlanningStatus();
        GlobalSessionVar.SetJobNo(Rec."Job No.");
        if GuiAllowed() then
            SetControlVisibility();
        UpdateShipToBillToGroupVisibility();
        SellToContact.GetOrClear(Rec."Sell-to Contact No.");
        BillToContact.GetOrClear(Rec."Bill-to Contact No.");
        UpdateBillToInformationEditable();
        UpdateInvoiceCurrencyCodeEditable();
    end;

    trigger OnOpenPage()
    begin
        ActivateFields();
    end;

    trigger OnNewRecord(BelowxRec: Boolean)
    begin
        Rec."Job No." := GlobalSessionVar.GetJobNo();
        Rec."Job View Type" := Rec."Job View Type"::"Project";
    end;

    local procedure ActivateFields()
    var
        Job: Record Job;
        PriceCalculationMgt: Codeunit "Price Calculation Mgt.";
    begin
        IsBillToCountyVisible := FormatAddress.UseCounty(Rec."Bill-to Country/Region Code");
        IsSellToCountyVisible := FormatAddress.UseCounty(Rec."Sell-to Country/Region Code");
        IsShipToCountyVisible := FormatAddress.UseCounty(Rec."Ship-to Country/Region Code");

        if Job.Get(Rec."Job No.") then
            PerTaskBillingFieldsVisible := Job."Task Billing Method" = Job."Task Billing Method"::"Multiple customers";

        ExtendedPriceEnabled := PriceCalculationMgt.IsExtendedPriceCalculationEnabled();
    end;

    local procedure UpdateShipToBillToGroupVisibility()
    begin
        case true of
            (Rec."Ship-to Code" = '') and Rec.ShipToNameEqualsSellToName() and Rec.ShipToAddressEqualsSellToAddress():
                ShipToOptions := ShipToOptions::"Default (Sell-to Address)";

            (Rec."Ship-to Code" = '') and (not Rec.ShipToNameEqualsSellToName() or not Rec.ShipToAddressEqualsSellToAddress()):
                ShipToOptions := ShipToOptions::"Custom Address";

            Rec."Ship-to Code" <> '':
                ShipToOptions := ShipToOptions::"Alternate Shipping Address";
        end;

        case true of
            (Rec."Bill-to Customer No." = Rec."Sell-to Customer No.") and Rec.BillToAddressEqualsSellToAddress():
                BillToOptions := BillToOptions::"Default (Customer)";

            (Rec."Bill-to Customer No." = Rec."Sell-to Customer No.") and (not Rec.BillToAddressEqualsSellToAddress()):
                BillToOptions := BillToOptions::"Custom Address";

            Rec."Bill-to Customer No." <> Rec."Sell-to Customer No.":
                BillToOptions := BillToOptions::"Another Customer";
        end;
    end;

    local procedure UpdateBillToInformationEditable()
    begin
        BillToInformationEditable :=
            (BillToOptions = BillToOptions::"Custom Address") or
            (Rec."Bill-to Customer No." <> Rec."Sell-to Customer No.");
    end;

    local procedure UpdateInvoiceCurrencyCodeEditable()
    var
        Job: Record Job;
    begin
        if Job.Get(Rec."Job No.") then
            InvoiceCurrencyCodeEditable := Job."Currency Code" = '';
    end;

    local procedure SetControlVisibility()
    begin
        ShouldSearchForCustByName := Rec.ShouldSearchForCustomerByName(Rec."Sell-to Customer No.");
    end;
}

