page 50699 "ProjectLocationApi Opt"
{
    PageType = API;
    Caption = 'Project Location API Optimization';
    APIPublisher = 'BC365Optimizer';
    APIGroup = 'Planning';
    APIVersion = 'v1.0';
    EntityName = 'ProjectLocation';
    EntitySetName = 'ProjectLocations';
    SourceTable = "Project Location";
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
                field(locationNo_; Rec."Location No.")
                {
                    Caption = 'Location No.';
                    trigger OnValidate()
                    begin
                        SentFields.Add('locationNo_');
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
                field(description2; Rec."Description 2")
                {
                    Caption = 'Description 2';
                    trigger OnValidate()
                    begin
                        SentFields.Add('description2');
                    end;
                }
                field(searchName; Rec."Search Name")
                {
                    Caption = 'Search Name';
                    trigger OnValidate()
                    begin
                        SentFields.Add('searchName');
                    end;
                }
                field(blocked; Rec.Blocked)
                {
                    Caption = 'Blocked';
                    trigger OnValidate()
                    begin
                        SentFields.Add('blocked');
                    end;
                }
                field(locationType; Rec."Location Type")
                {
                    Caption = 'Location Type';
                    trigger OnValidate()
                    begin
                        SentFields.Add('locationType');
                    end;
                }
                field(status; Rec.Status)
                {
                    Caption = 'Status';
                    trigger OnValidate()
                    begin
                        SentFields.Add('status');
                    end;
                }
                field(parentLocationNo_; Rec."Parent Location No.")
                {
                    Caption = 'Parent Location No.';
                    trigger OnValidate()
                    begin
                        SentFields.Add('parentLocationNo_');
                    end;
                }
                field(projectNo_; Rec."Project No.")
                {
                    Caption = 'Project No.';
                    trigger OnValidate()
                    begin
                        SentFields.Add('projectNo_');
                    end;
                }
                field(customerNo_; Rec."Customer No.")
                {
                    Caption = 'Customer No.';
                    trigger OnValidate()
                    begin
                        SentFields.Add('customerNo_');
                    end;
                }
                field(vendorNo_; Rec."Vendor No.")
                {
                    Caption = 'Vendor No.';
                    trigger OnValidate()
                    begin
                        SentFields.Add('vendorNo_');
                    end;
                }
                field(workloadNo_; Rec."Workload No.")
                {
                    Caption = 'Workload No.';
                    trigger OnValidate()
                    begin
                        SentFields.Add('workloadNo_');
                    end;
                }
                field(address; Rec.Address)
                {
                    Caption = 'Address';
                    trigger OnValidate()
                    begin
                        SentFields.Add('address');
                    end;
                }
                field(address2; Rec."Address 2")
                {
                    Caption = 'Address 2';
                    trigger OnValidate()
                    begin
                        SentFields.Add('address2');
                    end;
                }
                field(postCode; Rec."Post Code")
                {
                    Caption = 'Post Code';
                    trigger OnValidate()
                    begin
                        SentFields.Add('postCode');
                    end;
                }
                field(city; Rec.City)
                {
                    Caption = 'City';
                    trigger OnValidate()
                    begin
                        SentFields.Add('city');
                    end;
                }
                field(county; Rec.County)
                {
                    Caption = 'County';
                    trigger OnValidate()
                    begin
                        SentFields.Add('county');
                    end;
                }
                field(countryRegionCode; Rec."Country/Region Code")
                {
                    Caption = 'Country/Region Code';
                    trigger OnValidate()
                    begin
                        SentFields.Add('countryRegionCode');
                    end;
                }
                field(contactPerson; Rec."Contact Person")
                {
                    Caption = 'Contact Person';
                    trigger OnValidate()
                    begin
                        SentFields.Add('contactPerson');
                    end;
                }
                field(phoneNo_; Rec."Phone No.")
                {
                    Caption = 'Phone No.';
                    trigger OnValidate()
                    begin
                        SentFields.Add('phoneNo_');
                    end;
                }
                field(mobilePhoneNo_; Rec."Mobile Phone No.")
                {
                    Caption = 'Mobile Phone No.';
                    trigger OnValidate()
                    begin
                        SentFields.Add('mobilePhoneNo_');
                    end;
                }
                field(email; Rec."E-Mail")
                {
                    Caption = 'E-Mail';
                    trigger OnValidate()
                    begin
                        SentFields.Add('email');
                    end;
                }
                field(invoiceEmail; Rec."Invoice E-Mail")
                {
                    Caption = 'Invoice E-Mail';
                    trigger OnValidate()
                    begin
                        SentFields.Add('invoiceEmail');
                    end;
                }
                field(invoiceEmail2; Rec."Invoice E-Mail 2")
                {
                    Caption = 'Invoice E-Mail 2';
                    trigger OnValidate()
                    begin
                        SentFields.Add('invoiceEmail2');
                    end;
                }
                field(invoiceCcEmail; Rec."Invoice CC E-Mail")
                {
                    Caption = 'Invoice CC E-Mail';
                    trigger OnValidate()
                    begin
                        SentFields.Add('invoiceCcEmail');
                    end;
                }
                field(invoiceContactPerson; Rec."Invoice Contact Person")
                {
                    Caption = 'Invoice Contact Person';
                    trigger OnValidate()
                    begin
                        SentFields.Add('invoiceContactPerson');
                    end;
                }
                field(purchaseOrderRequired; Rec."Purchase Order Required")
                {
                    Caption = 'Purchase Order Required';
                    trigger OnValidate()
                    begin
                        SentFields.Add('purchaseOrderRequired');
                    end;
                }
                field(purchaseOrderNo_; Rec."Purchase Order No.")
                {
                    Caption = 'Purchase Order No.';
                    trigger OnValidate()
                    begin
                        SentFields.Add('purchaseOrderNo_');
                    end;
                }
                field(invoiceReference; Rec."Invoice Reference")
                {
                    Caption = 'Invoice Reference';
                    trigger OnValidate()
                    begin
                        SentFields.Add('invoiceReference');
                    end;
                }
                field(costCenterCode; Rec."Cost Center Code")
                {
                    Caption = 'Cost Center Code';
                    trigger OnValidate()
                    begin
                        SentFields.Add('costCenterCode');
                    end;
                }
                field(externalProjectCode; Rec."External Project Code")
                {
                    Caption = 'External Project Code';
                    trigger OnValidate()
                    begin
                        SentFields.Add('externalProjectCode');
                    end;
                }
                field(isPhysicalLocation; Rec."Is Physical Location")
                {
                    Caption = 'Is Physical Location';
                    trigger OnValidate()
                    begin
                        SentFields.Add('isPhysicalLocation');
                    end;
                }
                field(isAdministrativeLocation; Rec."Is Administrative Location")
                {
                    Caption = 'Is Administrative Location';
                    trigger OnValidate()
                    begin
                        SentFields.Add('isAdministrativeLocation');
                    end;
                }
                field(isInvoiceDestination; Rec."Is Invoice Destination")
                {
                    Caption = 'Is Invoice Destination';
                    trigger OnValidate()
                    begin
                        SentFields.Add('isInvoiceDestination');
                    end;
                }
                field(isDeliveryLocation; Rec."Is Delivery Location")
                {
                    Caption = 'Is Delivery Location';
                    trigger OnValidate()
                    begin
                        SentFields.Add('isDeliveryLocation');
                    end;
                }
                field(isExecutionLocation; Rec."Is Execution Location")
                {
                    Caption = 'Is Execution Location';
                    trigger OnValidate()
                    begin
                        SentFields.Add('isExecutionLocation');
                    end;
                }
                field(isMeetingLocation; Rec."Is Meeting Location")
                {
                    Caption = 'Is Meeting Location';
                    trigger OnValidate()
                    begin
                        SentFields.Add('isMeetingLocation');
                    end;
                }
                field(isTemporaryLocation; Rec."Is Temporary Location")
                {
                    Caption = 'Is Temporary Location';
                    trigger OnValidate()
                    begin
                        SentFields.Add('isTemporaryLocation');
                    end;
                }
                field(capacity; Rec.Capacity)
                {
                    Caption = 'Capacity';
                    trigger OnValidate()
                    begin
                        SentFields.Add('capacity');
                    end;
                }
                field(defaultDuration; Rec."Default Duration")
                {
                    Caption = 'Default Duration';
                    trigger OnValidate()
                    begin
                        SentFields.Add('defaultDuration');
                    end;
                }
                field(requiresAccessApproval; Rec."Requires Access Approval")
                {
                    Caption = 'Requires Access Approval';
                    trigger OnValidate()
                    begin
                        SentFields.Add('requiresAccessApproval');
                    end;
                }
                field(parkingAvailable; Rec."Parking Available")
                {
                    Caption = 'Parking Available';
                    trigger OnValidate()
                    begin
                        SentFields.Add('parkingAvailable');
                    end;
                }
                field(warehouseLocationCode; Rec."Warehouse Location Code")
                {
                    Caption = 'Warehouse Location Code';
                    trigger OnValidate()
                    begin
                        SentFields.Add('warehouseLocationCode');
                    end;
                }
                field(latitude; Rec.Latitude)
                {
                    Caption = 'Latitude';
                    trigger OnValidate()
                    begin
                        SentFields.Add('latitude');
                    end;
                }
                field(longitude; Rec.Longitude)
                {
                    Caption = 'Longitude';
                    trigger OnValidate()
                    begin
                        SentFields.Add('longitude');
                    end;
                }
                field(navigationUrl; Rec."Navigation URL")
                {
                    Caption = 'Navigation URL';
                    trigger OnValidate()
                    begin
                        SentFields.Add('navigationUrl');
                    end;
                }
                field(geofenceRadiusM; Rec."Geofence Radius (m)")
                {
                    Caption = 'Geofence Radius (m)';
                    trigger OnValidate()
                    begin
                        SentFields.Add('geofenceRadiusM');
                    end;
                }
                field(defaultResourceNo_; Rec."Default Resource No.")
                {
                    Caption = 'Default Resource No.';
                    trigger OnValidate()
                    begin
                        SentFields.Add('defaultResourceNo_');
                    end;
                }
                field(preferredVendorNo_; Rec."Preferred Vendor No.")
                {
                    Caption = 'Preferred Vendor No.';
                    trigger OnValidate()
                    begin
                        SentFields.Add('preferredVendorNo_');
                    end;
                }
                field(planningPriority; Rec."Planning Priority")
                {
                    Caption = 'Planning Priority';
                    trigger OnValidate()
                    begin
                        SentFields.Add('planningPriority');
                    end;
                }
                field(timeZone; Rec."Time Zone")
                {
                    Caption = 'Time Zone';
                    trigger OnValidate()
                    begin
                        SentFields.Add('timeZone');
                    end;
                }
                field(createdDateTime; Rec."Created Date Time")
                {
                    Caption = 'Created Date Time';
                    trigger OnValidate()
                    begin
                        SentFields.Add('createdDateTime');
                    end;
                }
                field(createdByUser; Rec."Created By User")
                {
                    Caption = 'Created By User';
                    trigger OnValidate()
                    begin
                        SentFields.Add('createdByUser');
                    end;
                }
                field(lastModifiedDateTime; Rec."Last Modified Date Time")
                {
                    Caption = 'Last Modified Date Time';
                    trigger OnValidate()
                    begin
                        SentFields.Add('lastModifiedDateTime');
                    end;
                }
                field(lastModifiedByUser; Rec."Last Modified By User")
                {
                    Caption = 'Last Modified By User';
                    trigger OnValidate()
                    begin
                        SentFields.Add('lastModifiedByUser');
                    end;
                }
            }
        }
    }

    trigger OnInsertRecord(BelowxRec: Boolean): Boolean
    var
        IncomingRequestLogger: Codeunit "Incoming Request Logger";
    begin
        IncomingRequestLogger.LogRecordWithMap('POST', Page::"ProjectLocationApi Opt", 'ProjectLocations', Rec, GetPayloadFieldMap(), SentFields);
        Clear(SentFields);
        IncomingRequestLogger.MarkCompleted(Page::"ProjectLocationApi Opt", 'POST');
        exit(true);
    end;

    trigger OnModifyRecord(): Boolean
    var
        IncomingRequestLogger: Codeunit "Incoming Request Logger";
    begin
        // AL cannot tell PATCH from PUT; both are logged as PATCH/PUT.
        IncomingRequestLogger.LogRecordWithMap('PATCH/PUT', Page::"ProjectLocationApi Opt", 'ProjectLocations', Rec, GetPayloadFieldMap(), SentFields);
        Clear(SentFields);
        IncomingRequestLogger.MarkCompleted(Page::"ProjectLocationApi Opt", 'PATCH/PUT');
        exit(true);
    end;

    trigger OnDeleteRecord(): Boolean
    var
        IncomingRequestLogger: Codeunit "Incoming Request Logger";
    begin
        IncomingRequestLogger.LogRecordWithMap('DELETE', Page::"ProjectLocationApi Opt", 'ProjectLocations', Rec, GetPayloadFieldMap(), SentFields);
        Clear(SentFields);
        IncomingRequestLogger.MarkCompleted(Page::"ProjectLocationApi Opt", 'DELETE');
        exit(true);
    end;

    var
        SentFields: List of [Text];

    procedure GetPayloadFieldMap() FieldMap: Dictionary of [Text, Text]
    begin
        FieldMap.Add('Geofence Radius (m)', 'geofenceRadiusM');
        FieldMap.Add('SystemId', 'systemId');
        FieldMap.Add('Location No.', 'locationNo_');
        FieldMap.Add('Description', 'description');
        FieldMap.Add('Description 2', 'description2');
        FieldMap.Add('Search Name', 'searchName');
        FieldMap.Add('Blocked', 'blocked');
        FieldMap.Add('Location Type', 'locationType');
        FieldMap.Add('Status', 'status');
        FieldMap.Add('Parent Location No.', 'parentLocationNo_');
        FieldMap.Add('Project No.', 'projectNo_');
        FieldMap.Add('Customer No.', 'customerNo_');
        FieldMap.Add('Vendor No.', 'vendorNo_');
        FieldMap.Add('Workload No.', 'workloadNo_');
        FieldMap.Add('Address', 'address');
        FieldMap.Add('Address 2', 'address2');
        FieldMap.Add('Post Code', 'postCode');
        FieldMap.Add('City', 'city');
        FieldMap.Add('County', 'county');
        FieldMap.Add('Country/Region Code', 'countryRegionCode');
        FieldMap.Add('Contact Person', 'contactPerson');
        FieldMap.Add('Phone No.', 'phoneNo_');
        FieldMap.Add('Mobile Phone No.', 'mobilePhoneNo_');
        FieldMap.Add('E-Mail', 'email');
        FieldMap.Add('Invoice E-Mail', 'invoiceEmail');
        FieldMap.Add('Invoice E-Mail 2', 'invoiceEmail2');
        FieldMap.Add('Invoice CC E-Mail', 'invoiceCcEmail');
        FieldMap.Add('Invoice Contact Person', 'invoiceContactPerson');
        FieldMap.Add('Purchase Order Required', 'purchaseOrderRequired');
        FieldMap.Add('Purchase Order No.', 'purchaseOrderNo_');
        FieldMap.Add('Invoice Reference', 'invoiceReference');
        FieldMap.Add('Cost Center Code', 'costCenterCode');
        FieldMap.Add('External Project Code', 'externalProjectCode');
        FieldMap.Add('Is Physical Location', 'isPhysicalLocation');
        FieldMap.Add('Is Administrative Location', 'isAdministrativeLocation');
        FieldMap.Add('Is Invoice Destination', 'isInvoiceDestination');
        FieldMap.Add('Is Delivery Location', 'isDeliveryLocation');
        FieldMap.Add('Is Execution Location', 'isExecutionLocation');
        FieldMap.Add('Is Meeting Location', 'isMeetingLocation');
        FieldMap.Add('Is Temporary Location', 'isTemporaryLocation');
        FieldMap.Add('Capacity', 'capacity');
        FieldMap.Add('Default Duration', 'defaultDuration');
        FieldMap.Add('Requires Access Approval', 'requiresAccessApproval');
        FieldMap.Add('Parking Available', 'parkingAvailable');
        FieldMap.Add('Warehouse Location Code', 'warehouseLocationCode');
        FieldMap.Add('Latitude', 'latitude');
        FieldMap.Add('Longitude', 'longitude');
        FieldMap.Add('Navigation URL', 'navigationUrl');
        FieldMap.Add('Default Resource No.', 'defaultResourceNo_');
        FieldMap.Add('Preferred Vendor No.', 'preferredVendorNo_');
        FieldMap.Add('Planning Priority', 'planningPriority');
        FieldMap.Add('Time Zone', 'timeZone');
        FieldMap.Add('Created Date Time', 'createdDateTime');
        FieldMap.Add('Created By User', 'createdByUser');
        FieldMap.Add('Last Modified Date Time', 'lastModifiedDateTime');
        FieldMap.Add('Last Modified By User', 'lastModifiedByUser');
    end;
}
