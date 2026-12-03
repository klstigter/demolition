table 60600 "GMC Graph Mail Account"
{
    Caption = 'Graph Mail Account';
    DataClassification = CustomerContent;
    DrillDownPageId = "GMC Graph Mail Account";
    LookupPageId = "GMC Graph Mail Account";

    fields
    {
        field(1; "Account Id"; Guid)
        {
            Caption = 'Account Id';
            DataClassification = SystemMetadata;
        }
        field(2; Name; Text[250])
        {
            Caption = 'Account Name';
        }
        field(3; "Email Address"; Text[250])
        {
            Caption = 'Email Address (mailbox)';
            DataClassification = EndUserIdentifiableInformation;
            ExtendedDatatype = EMail;

            trigger OnValidate()
            var
                MailManagement: Codeunit "Mail Management";
            begin
                "Email Address" := CopyStr(DelChr("Email Address", '<>', ' '), 1, MaxStrLen("Email Address"));
                if "Email Address" <> '' then
                    MailManagement.CheckValidEmailAddress("Email Address");
            end;
        }
        field(4; "Tenant Id"; Text[100])
        {
            Caption = 'Directory (tenant) ID';
            DataClassification = OrganizationIdentifiableInformation;

            trigger OnValidate()
            begin
                "Tenant Id" := CopyStr(DelChr("Tenant Id", '<>', ' '), 1, MaxStrLen("Tenant Id"));
            end;
        }
        field(5; "Client Id"; Text[100])
        {
            Caption = 'Application (client) ID';
            DataClassification = OrganizationIdentifiableInformation;

            trigger OnValidate()
            begin
                "Client Id" := CopyStr(DelChr("Client Id", '<>', ' '), 1, MaxStrLen("Client Id"));
            end;
        }
        field(6; "Save to Sent Items"; Boolean)
        {
            Caption = 'Save to Sent Items';
            InitValue = true;
        }
    }

    keys
    {
        key(PK; "Account Id")
        {
            Clustered = true;
        }
    }

    trigger OnInsert()
    begin
        if IsNullGuid("Account Id") then
            "Account Id" := CreateGuid();
    end;

    trigger OnDelete()
    begin
        if IsolatedStorage.Contains(GetSecretKey(), DataScope::Module) then
            IsolatedStorage.Delete(GetSecretKey(), DataScope::Module);
    end;

    procedure SetClientSecret(ClientSecret: SecretText)
    begin
        if ClientSecret.IsEmpty() then begin
            if IsolatedStorage.Contains(GetSecretKey(), DataScope::Module) then
                IsolatedStorage.Delete(GetSecretKey(), DataScope::Module);
            exit;
        end;
        IsolatedStorage.Set(GetSecretKey(), ClientSecret, DataScope::Module);
    end;

    procedure GetClientSecret() ClientSecret: SecretText
    var
        NoSecretErr: Label 'No client secret is stored for Graph mail account %1. Open the account and fill in Client Secret (the secret''s Value, not its Secret ID).', Comment = '%1 = account name';
    begin
        if not IsolatedStorage.Get(GetSecretKey(), DataScope::Module, ClientSecret) then
            Error(NoSecretErr, Name);
    end;

    procedure HasClientSecret(): Boolean
    begin
        exit(IsolatedStorage.Contains(GetSecretKey(), DataScope::Module));
    end;

    procedure CheckComplete()
    begin
        TestField("Email Address");
        TestField("Tenant Id");
        TestField("Client Id");
    end;

    local procedure GetSecretKey(): Text
    begin
        exit('GMC-ClientSecret-' + Format("Account Id", 0, 4));
    end;
}
