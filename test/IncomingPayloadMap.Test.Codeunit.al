codeunit 60035 "Incoming Payload Map Test"
{
    // Verifies the payload field map (GetPayloadFieldMap) of every custom API page that logs incoming requests:
    //  A) every map key is a real field of the page's source table,
    //  B) logging with all API names "sent" yields exactly the API names (as spelled on the page), no table field names,
    //  C) logging with nothing sent yields an empty JSON object.
    // The logger is called directly with a RecordRef (as the API page triggers do); API pages cannot be driven via TestPage.
    Subtype = Test;
    TestPermissions = Disabled;

    [Test]
    procedure P50603_KeysAreFields()
    begin
        AssertKeysAreFields(50603, 'JobApi Opt', GetMap50603(), Database::"Job");
    end;

    [Test]
    procedure P50603_PayloadNames()
    begin
        AssertPayloadNames(50603, 'JobApi Opt', GetMap50603(), Database::"Job");
    end;

    [Test]
    procedure P50603_NothingSent()
    begin
        AssertNothingSent(50603, 'JobApi Opt', GetMap50603(), Database::"Job");
    end;

    [Test]
    procedure P50605_KeysAreFields()
    begin
        AssertKeysAreFields(50605, 'JobTaskApi Opt', GetMap50605(), Database::"Job Task");
    end;

    [Test]
    procedure P50605_PayloadNames()
    begin
        AssertPayloadNames(50605, 'JobTaskApi Opt', GetMap50605(), Database::"Job Task");
    end;

    [Test]
    procedure P50605_NothingSent()
    begin
        AssertNothingSent(50605, 'JobTaskApi Opt', GetMap50605(), Database::"Job Task");
    end;

    [Test]
    procedure P50674_KeysAreFields()
    begin
        AssertKeysAreFields(50674, 'DayPlanning Header Opt', GetMap50674(), Database::"Job Task");
    end;

    [Test]
    procedure P50674_PayloadNames()
    begin
        AssertPayloadNames(50674, 'DayPlanning Header Opt', GetMap50674(), Database::"Job Task");
    end;

    [Test]
    procedure P50674_NothingSent()
    begin
        AssertNothingSent(50674, 'DayPlanning Header Opt', GetMap50674(), Database::"Job Task");
    end;

    [Test]
    procedure P50675_KeysAreFields()
    begin
        AssertKeysAreFields(50675, 'DayPlanning Line Opt', GetMap50675(), Database::"Day Planning");
    end;

    [Test]
    procedure P50675_PayloadNames()
    begin
        AssertPayloadNames(50675, 'DayPlanning Line Opt', GetMap50675(), Database::"Day Planning");
    end;

    [Test]
    procedure P50675_NothingSent()
    begin
        AssertNothingSent(50675, 'DayPlanning Line Opt', GetMap50675(), Database::"Day Planning");
    end;

    [Test]
    procedure P50606_KeysAreFields()
    begin
        AssertKeysAreFields(50606, 'DayPlanningApi Opt', GetMap50606(), Database::"Day Planning");
    end;

    [Test]
    procedure P50606_PayloadNames()
    begin
        AssertPayloadNames(50606, 'DayPlanningApi Opt', GetMap50606(), Database::"Day Planning");
    end;

    [Test]
    procedure P50606_NothingSent()
    begin
        AssertNothingSent(50606, 'DayPlanningApi Opt', GetMap50606(), Database::"Day Planning");
    end;

    [Test]
    procedure P50611_KeysAreFields()
    begin
        AssertKeysAreFields(50611, 'Resource API Optimization', GetMap50611(), Database::"Resource");
    end;

    [Test]
    procedure P50611_PayloadNames()
    begin
        AssertPayloadNames(50611, 'Resource API Optimization', GetMap50611(), Database::"Resource");
    end;

    [Test]
    procedure P50611_NothingSent()
    begin
        AssertNothingSent(50611, 'Resource API Optimization', GetMap50611(), Database::"Resource");
    end;

    [Test]
    procedure P50615_KeysAreFields()
    begin
        AssertKeysAreFields(50615, 'Resource Group API Opt.', GetMap50615(), Database::"Resource Group");
    end;

    [Test]
    procedure P50615_PayloadNames()
    begin
        AssertPayloadNames(50615, 'Resource Group API Opt.', GetMap50615(), Database::"Resource Group");
    end;

    [Test]
    procedure P50615_NothingSent()
    begin
        AssertNothingSent(50615, 'Resource Group API Opt.', GetMap50615(), Database::"Resource Group");
    end;

    [Test]
    procedure P50616_KeysAreFields()
    begin
        AssertKeysAreFields(50616, 'JobJournal Opt', GetMap50616(), Database::"Job Journal Batch");
    end;

    [Test]
    procedure P50616_PayloadNames()
    begin
        AssertPayloadNames(50616, 'JobJournal Opt', GetMap50616(), Database::"Job Journal Batch");
    end;

    [Test]
    procedure P50616_NothingSent()
    begin
        AssertNothingSent(50616, 'JobJournal Opt', GetMap50616(), Database::"Job Journal Batch");
    end;

    [Test]
    procedure P50623_KeysAreFields()
    begin
        AssertKeysAreFields(50623, 'Job Journal Line API Opt.', GetMap50623(), Database::"Job Journal Line");
    end;

    [Test]
    procedure P50623_PayloadNames()
    begin
        AssertPayloadNames(50623, 'Job Journal Line API Opt.', GetMap50623(), Database::"Job Journal Line");
    end;

    [Test]
    procedure P50623_NothingSent()
    begin
        AssertNothingSent(50623, 'Job Journal Line API Opt.', GetMap50623(), Database::"Job Journal Line");
    end;

    [Test]
    procedure P50649_KeysAreFields()
    begin
        AssertKeysAreFields(50649, 'ApiProjectTypeOpt', GetMap50649(), Database::"Project Type Opt.");
    end;

    [Test]
    procedure P50649_PayloadNames()
    begin
        AssertPayloadNames(50649, 'ApiProjectTypeOpt', GetMap50649(), Database::"Project Type Opt.");
    end;

    [Test]
    procedure P50649_NothingSent()
    begin
        AssertNothingSent(50649, 'ApiProjectTypeOpt', GetMap50649(), Database::"Project Type Opt.");
    end;

    [Test]
    procedure P50658_KeysAreFields()
    begin
        AssertKeysAreFields(50658, 'CustomersOpt', GetMap50658(), Database::"Customer");
    end;

    [Test]
    procedure P50658_PayloadNames()
    begin
        AssertPayloadNames(50658, 'CustomersOpt', GetMap50658(), Database::"Customer");
    end;

    [Test]
    procedure P50658_NothingSent()
    begin
        AssertNothingSent(50658, 'CustomersOpt', GetMap50658(), Database::"Customer");
    end;

    [Test]
    procedure P50659_KeysAreFields()
    begin
        AssertKeysAreFields(50659, 'VendorOpt', GetMap50659(), Database::"Vendor");
    end;

    [Test]
    procedure P50659_PayloadNames()
    begin
        AssertPayloadNames(50659, 'VendorOpt', GetMap50659(), Database::"Vendor");
    end;

    [Test]
    procedure P50659_NothingSent()
    begin
        AssertNothingSent(50659, 'VendorOpt', GetMap50659(), Database::"Vendor");
    end;

    [Test]
    procedure P50671_KeysAreFields()
    begin
        AssertKeysAreFields(50671, 'SkillCodeApi Opt', GetMap50671(), Database::"Skill Code");
    end;

    [Test]
    procedure P50671_PayloadNames()
    begin
        AssertPayloadNames(50671, 'SkillCodeApi Opt', GetMap50671(), Database::"Skill Code");
    end;

    [Test]
    procedure P50671_NothingSent()
    begin
        AssertNothingSent(50671, 'SkillCodeApi Opt', GetMap50671(), Database::"Skill Code");
    end;

    [Test]
    procedure P50672_KeysAreFields()
    begin
        AssertKeysAreFields(50672, 'ResourceSkillApi Opt', GetMap50672(), Database::"Resource Skill");
    end;

    [Test]
    procedure P50672_PayloadNames()
    begin
        AssertPayloadNames(50672, 'ResourceSkillApi Opt', GetMap50672(), Database::"Resource Skill");
    end;

    [Test]
    procedure P50672_NothingSent()
    begin
        AssertNothingSent(50672, 'ResourceSkillApi Opt', GetMap50672(), Database::"Resource Skill");
    end;

    [Test]
    procedure P50673_KeysAreFields()
    begin
        AssertKeysAreFields(50673, 'CapacityApi Opt', GetMap50673(), Database::"Res. Capacity Entry");
    end;

    [Test]
    procedure P50673_PayloadNames()
    begin
        AssertPayloadNames(50673, 'CapacityApi Opt', GetMap50673(), Database::"Res. Capacity Entry");
    end;

    [Test]
    procedure P50673_NothingSent()
    begin
        AssertNothingSent(50673, 'CapacityApi Opt', GetMap50673(), Database::"Res. Capacity Entry");
    end;

    [Test]
    procedure P50698_KeysAreFields()
    begin
        AssertKeysAreFields(50698, 'OrderIntakeHeaderApi Opt', GetMap50698(), Database::"Order Intake Header Opt.");
    end;

    [Test]
    procedure P50698_PayloadNames()
    begin
        AssertPayloadNames(50698, 'OrderIntakeHeaderApi Opt', GetMap50698(), Database::"Order Intake Header Opt.");
    end;

    [Test]
    procedure P50698_NothingSent()
    begin
        AssertNothingSent(50698, 'OrderIntakeHeaderApi Opt', GetMap50698(), Database::"Order Intake Header Opt.");
    end;

    [Test]
    procedure P50699_KeysAreFields()
    begin
        AssertKeysAreFields(50699, 'ProjectLocationApi Opt', GetMap50699(), Database::"Project Location");
    end;

    [Test]
    procedure P50699_PayloadNames()
    begin
        AssertPayloadNames(50699, 'ProjectLocationApi Opt', GetMap50699(), Database::"Project Location");
    end;

    [Test]
    procedure P50699_NothingSent()
    begin
        AssertNothingSent(50699, 'ProjectLocationApi Opt', GetMap50699(), Database::"Project Location");
    end;

    [Test]
    procedure P50700_KeysAreFields()
    begin
        AssertKeysAreFields(50700, 'RegisterAbsenceApi Opt', GetMap50700(), Database::"Register Absence");
    end;

    [Test]
    procedure P50700_PayloadNames()
    begin
        AssertPayloadNames(50700, 'RegisterAbsenceApi Opt', GetMap50700(), Database::"Register Absence");
    end;

    [Test]
    procedure P50700_NothingSent()
    begin
        AssertNothingSent(50700, 'RegisterAbsenceApi Opt', GetMap50700(), Database::"Register Absence");
    end;

    [Test]
    procedure P50701_KeysAreFields()
    begin
        AssertKeysAreFields(50701, 'DayPlanningJournalLineApi Opt', GetMap50701(), Database::"DayPlanning Journal Line");
    end;

    [Test]
    procedure P50701_PayloadNames()
    begin
        AssertPayloadNames(50701, 'DayPlanningJournalLineApi Opt', GetMap50701(), Database::"DayPlanning Journal Line");
    end;

    [Test]
    procedure P50701_NothingSent()
    begin
        AssertNothingSent(50701, 'DayPlanningJournalLineApi Opt', GetMap50701(), Database::"DayPlanning Journal Line");
    end;

    [Test]
    procedure P50729_KeysAreFields()
    begin
        AssertKeysAreFields(50729, 'JobBatch Line Opt', GetMap50729(), Database::"Job");
    end;

    [Test]
    procedure P50729_PayloadNames()
    begin
        AssertPayloadNames(50729, 'JobBatch Line Opt', GetMap50729(), Database::"Job");
    end;

    [Test]
    procedure P50729_NothingSent()
    begin
        AssertNothingSent(50729, 'JobBatch Line Opt', GetMap50729(), Database::"Job");
    end;

    [Test]
    procedure P50728_KeysAreFields()
    begin
        AssertKeysAreFields(50728, 'JobBatch Header Opt', GetMap50728(), Database::"Name/Value Buffer");
    end;

    [Test]
    procedure P50728_PayloadNames()
    begin
        AssertPayloadNames(50728, 'JobBatch Header Opt', GetMap50728(), Database::"Name/Value Buffer");
    end;

    [Test]
    procedure P50728_NothingSent()
    begin
        AssertNothingSent(50728, 'JobBatch Header Opt', GetMap50728(), Database::"Name/Value Buffer");
    end;

    [Test]
    procedure P50731_KeysAreFields()
    begin
        AssertKeysAreFields(50731, 'JobTaskBatch Line Opt', GetMap50731(), Database::"Job Task");
    end;

    [Test]
    procedure P50731_PayloadNames()
    begin
        AssertPayloadNames(50731, 'JobTaskBatch Line Opt', GetMap50731(), Database::"Job Task");
    end;

    [Test]
    procedure P50731_NothingSent()
    begin
        AssertNothingSent(50731, 'JobTaskBatch Line Opt', GetMap50731(), Database::"Job Task");
    end;

    [Test]
    procedure P50730_KeysAreFields()
    begin
        AssertKeysAreFields(50730, 'JobTaskBatch Header Opt', GetMap50730(), Database::"Name/Value Buffer");
    end;

    [Test]
    procedure P50730_PayloadNames()
    begin
        AssertPayloadNames(50730, 'JobTaskBatch Header Opt', GetMap50730(), Database::"Name/Value Buffer");
    end;

    [Test]
    procedure P50730_NothingSent()
    begin
        AssertNothingSent(50730, 'JobTaskBatch Header Opt', GetMap50730(), Database::"Name/Value Buffer");
    end;

    local procedure GetMap50603(): Dictionary of [Text, Text]
    var
        ApiPage: Page "JobApi Opt";
    begin
        exit(ApiPage.GetPayloadFieldMap());
    end;

    local procedure GetMap50605(): Dictionary of [Text, Text]
    var
        ApiPage: Page "JobTaskApi Opt";
    begin
        exit(ApiPage.GetPayloadFieldMap());
    end;

    local procedure GetMap50674(): Dictionary of [Text, Text]
    var
        ApiPage: Page "DayPlanning Header Opt";
    begin
        exit(ApiPage.GetPayloadFieldMap());
    end;

    local procedure GetMap50675(): Dictionary of [Text, Text]
    var
        ApiPage: Page "DayPlanning Line Opt";
    begin
        exit(ApiPage.GetPayloadFieldMap());
    end;

    local procedure GetMap50606(): Dictionary of [Text, Text]
    var
        ApiPage: Page "DayPlanningApi Opt";
    begin
        exit(ApiPage.GetPayloadFieldMap());
    end;

    local procedure GetMap50611(): Dictionary of [Text, Text]
    var
        ApiPage: Page "Resource API Optimization";
    begin
        exit(ApiPage.GetPayloadFieldMap());
    end;

    local procedure GetMap50615(): Dictionary of [Text, Text]
    var
        ApiPage: Page "Resource Group API Opt.";
    begin
        exit(ApiPage.GetPayloadFieldMap());
    end;

    local procedure GetMap50616(): Dictionary of [Text, Text]
    var
        ApiPage: Page "JobJournal Opt";
    begin
        exit(ApiPage.GetPayloadFieldMap());
    end;

    local procedure GetMap50623(): Dictionary of [Text, Text]
    var
        ApiPage: Page "Job Journal Line API Opt.";
    begin
        exit(ApiPage.GetPayloadFieldMap());
    end;

    local procedure GetMap50649(): Dictionary of [Text, Text]
    var
        ApiPage: Page "ApiProjectTypeOpt";
    begin
        exit(ApiPage.GetPayloadFieldMap());
    end;

    local procedure GetMap50658(): Dictionary of [Text, Text]
    var
        ApiPage: Page "CustomersOpt";
    begin
        exit(ApiPage.GetPayloadFieldMap());
    end;

    local procedure GetMap50659(): Dictionary of [Text, Text]
    var
        ApiPage: Page "VendorOpt";
    begin
        exit(ApiPage.GetPayloadFieldMap());
    end;

    local procedure GetMap50671(): Dictionary of [Text, Text]
    var
        ApiPage: Page "SkillCodeApi Opt";
    begin
        exit(ApiPage.GetPayloadFieldMap());
    end;

    local procedure GetMap50672(): Dictionary of [Text, Text]
    var
        ApiPage: Page "ResourceSkillApi Opt";
    begin
        exit(ApiPage.GetPayloadFieldMap());
    end;

    local procedure GetMap50673(): Dictionary of [Text, Text]
    var
        ApiPage: Page "CapacityApi Opt";
    begin
        exit(ApiPage.GetPayloadFieldMap());
    end;

    local procedure GetMap50698(): Dictionary of [Text, Text]
    var
        ApiPage: Page "OrderIntakeHeaderApi Opt";
    begin
        exit(ApiPage.GetPayloadFieldMap());
    end;

    local procedure GetMap50699(): Dictionary of [Text, Text]
    var
        ApiPage: Page "ProjectLocationApi Opt";
    begin
        exit(ApiPage.GetPayloadFieldMap());
    end;

    local procedure GetMap50700(): Dictionary of [Text, Text]
    var
        ApiPage: Page "RegisterAbsenceApi Opt";
    begin
        exit(ApiPage.GetPayloadFieldMap());
    end;

    local procedure GetMap50701(): Dictionary of [Text, Text]
    var
        ApiPage: Page "DayPlanningJournalLineApi Opt";
    begin
        exit(ApiPage.GetPayloadFieldMap());
    end;

    local procedure GetMap50729(): Dictionary of [Text, Text]
    var
        ApiPage: Page "JobBatch Line Opt";
    begin
        exit(ApiPage.GetPayloadFieldMap());
    end;

    local procedure GetMap50728(): Dictionary of [Text, Text]
    var
        ApiPage: Page "JobBatch Header Opt";
    begin
        exit(ApiPage.GetPayloadFieldMap());
    end;

    local procedure GetMap50731(): Dictionary of [Text, Text]
    var
        ApiPage: Page "JobTaskBatch Line Opt";
    begin
        exit(ApiPage.GetPayloadFieldMap());
    end;

    local procedure GetMap50730(): Dictionary of [Text, Text]
    var
        ApiPage: Page "JobTaskBatch Header Opt";
    begin
        exit(ApiPage.GetPayloadFieldMap());
    end;

    local procedure AssertKeysAreFields(PageId: Integer; PageName: Text; FieldMap: Dictionary of [Text, Text]; TableId: Integer)
    var
        RecRef: RecordRef;
        FRef: FieldRef;
        TableFieldName: Text;
    begin
        if FieldMap.Count() = 0 then
            Error('Page %1 (%2): the payload field map is empty.', PageId, PageName);
        RecRef.Open(TableId);
        foreach TableFieldName in FieldMap.Keys() do
            if not FindField(RecRef, TableFieldName, FRef) then
                Error('Page %1 (%2): map key "%3" is not a field of table %4.', PageId, PageName, TableFieldName, RecRef.Name());
        RecRef.Close();
    end;

    local procedure AssertPayloadNames(PageId: Integer; PageName: Text; FieldMap: Dictionary of [Text, Text]; TableId: Integer)
    var
        RecRef: RecordRef;
        FRef: FieldRef;
        SentFields: List of [Text];
        Expected: List of [Text];
        Payload: JsonObject;
        TableFieldName: Text;
        ApiNames: Text;
        ApiName: Text;
        PayloadKey: Text;
    begin
        RecRef.Open(TableId);
        RecRef.Init();
        foreach TableFieldName in FieldMap.Keys() do begin
            FieldMap.Get(TableFieldName, ApiNames);
            foreach ApiName in ApiNames.Split('|') do begin
                if (ApiName = '') or (ApiName.Contains(' ')) or (ApiName.Contains('.')) then
                    Error('Page %1 (%2): API name "%3" (table field "%4") is empty or contains a space or dot.', PageId, PageName, ApiName, TableFieldName);
                SentFields.Add(ApiName);
                if FindField(RecRef, TableFieldName, FRef) then
                    if (FRef.Class = FieldClass::Normal) and not (FRef.Type in [FieldType::Blob, FieldType::Media, FieldType::MediaSet]) then
                        Expected.Add(ApiName);
            end;
        end;

        LogAndRead(PageId, PageName, RecRef, FieldMap, SentFields, Payload);

        foreach ApiName in Expected do
            if not Payload.Contains(ApiName) then
                Error('Page %1 (%2): payload is missing API name "%3".', PageId, PageName, ApiName);
        foreach PayloadKey in Payload.Keys() do
            if not Expected.Contains(PayloadKey) then
                Error('Page %1 (%2): payload has unexpected key "%3".', PageId, PageName, PayloadKey);
        if Payload.Keys().Count() <> Expected.Count() then
            Error('Page %1 (%2): payload has %3 keys, expected %4.', PageId, PageName, Payload.Keys().Count(), Expected.Count());
        RecRef.Close();
    end;

    local procedure AssertNothingSent(PageId: Integer; PageName: Text; FieldMap: Dictionary of [Text, Text]; TableId: Integer)
    var
        RecRef: RecordRef;
        SentFields: List of [Text];
        Payload: JsonObject;
    begin
        RecRef.Open(TableId);
        RecRef.Init();
        LogAndRead(PageId, PageName, RecRef, FieldMap, SentFields, Payload);
        if Payload.Keys().Count() <> 0 then
            Error('Page %1 (%2): nothing was sent but the payload has %3 keys.', PageId, PageName, Payload.Keys().Count());
        RecRef.Close();
    end;

    local procedure LogAndRead(PageId: Integer; PageName: Text; var RecRef: RecordRef; FieldMap: Dictionary of [Text, Text]; SentFields: List of [Text]; var Payload: JsonObject)
    var
        LogEntry: Record "Incoming Request Log Entry";
        IncomingRequestLogger: Codeunit "Incoming Request Logger";
        Extra: JsonObject;
    begin
        SetCapture(true);
        LogEntry.DeleteAll();
        IncomingRequestLogger.SetSynchronousForTest(true);
        IncomingRequestLogger.LogRequestWithExtra('POST', PageId, CopyStr(PageName, 1, 100), RecRef, Extra, FieldMap, SentFields);
        if not LogEntry.FindLast() then
            Error('Page %1 (%2): no log entry was written.', PageId, PageName);
        if not Payload.ReadFrom(LogEntry.GetPayloadText()) then
            Error('Page %1 (%2): payload is not valid JSON.', PageId, PageName);
    end;

    local procedure FindField(var RecRef: RecordRef; FieldName: Text; var FRef: FieldRef): Boolean
    var
        i: Integer;
    begin
        for i := 1 to RecRef.FieldCount() do begin
            FRef := RecRef.FieldIndex(i);
            if FRef.Name = FieldName then
                exit(true);
        end;
        case FieldName of
            'SystemId':
                FRef := RecRef.Field(2000000000);
            'SystemCreatedAt':
                FRef := RecRef.Field(2000000001);
            'SystemCreatedBy':
                FRef := RecRef.Field(2000000002);
            'SystemModifiedAt':
                FRef := RecRef.Field(2000000003);
            'SystemModifiedBy':
                FRef := RecRef.Field(2000000004);
            else
                exit(false);
        end;
        exit(true);
    end;

    local procedure SetCapture(Capture: Boolean)
    var
        DailyOptimizerSetup: Record "Daily Optimizer Setup";
    begin
        if not DailyOptimizerSetup.Get() then begin
            DailyOptimizerSetup.Init();
            DailyOptimizerSetup.Insert();
        end;
        DailyOptimizerSetup."Capture Incoming Payload" := Capture;
        DailyOptimizerSetup.Modify();
    end;
}
