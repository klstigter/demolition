page 60601 "GMC Graph Mail Account Wizard"
{
    Caption = 'Set up Graph Mail Account (App-only)';
    PageType = StandardDialog;
    SourceTable = "GMC Graph Mail Account";
    SourceTableTemporary = true;
    UsageCategory = None;

    layout
    {
        area(Content)
        {
            group(General)
            {
                Caption = 'General';

                field(Name; Rec.Name)
                {
                    ApplicationArea = All;
                    ShowMandatory = true;
                    ToolTip = 'Specifies the name of the account as shown in Email Accounts.';
                }
                field("Email Address"; Rec."Email Address")
                {
                    ApplicationArea = All;
                    ShowMandatory = true;
                    ToolTip = 'Specifies the mailbox the e-mail is sent from. The application must be allowed to send as this mailbox.';
                }
                field("Save to Sent Items"; Rec."Save to Sent Items")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies whether Exchange keeps a copy in the Sent Items folder of the mailbox.';
                }
            }
            group(Application)
            {
                Caption = 'Microsoft Entra application';

                field("Tenant Id"; Rec."Tenant Id")
                {
                    ApplicationArea = All;
                    ShowMandatory = true;
                    ToolTip = 'Specifies the Directory (tenant) ID of the app registration.';
                }
                field("Client Id"; Rec."Client Id")
                {
                    ApplicationArea = All;
                    ShowMandatory = true;
                    ToolTip = 'Specifies the Application (client) ID. It needs the Microsoft Graph application permission Mail.Send with admin consent.';
                }
                field(ClientSecretField; ClientSecretTxt)
                {
                    ApplicationArea = All;
                    Caption = 'Client Secret';
                    ExtendedDatatype = Masked;
                    ShowMandatory = true;
                    ToolTip = 'Specifies the client secret Value (not the Secret ID).';
                }
            }
        }
    }

    var
        ClientSecretTxt: Text;
        Confirmed: Boolean;

    trigger OnOpenPage()
    begin
        Rec.Init();
        Rec.Insert();
    end;

    trigger OnQueryClosePage(CloseAction: Action): Boolean
    var
        SecretMissingErr: Label 'Fill in Client Secret.';
    begin
        if CloseAction <> Action::OK then
            exit(true);
        Rec.TestField(Name);
        Rec.CheckComplete();
        if ClientSecretTxt = '' then
            Error(SecretMissingErr);
        Confirmed := true;
        exit(true);
    end;

    /// Creates the real account from what was entered. Returns false when the dialog was cancelled.
    procedure CreateAccount(var GraphMailAccount: Record "GMC Graph Mail Account"): Boolean
    var
        ClientSecret: SecretText;
    begin
        if not Confirmed then
            exit(false);
        GraphMailAccount := Rec;
        GraphMailAccount."Account Id" := CreateGuid();
        GraphMailAccount.Insert(true);
        ClientSecret := DelChr(ClientSecretTxt, '<>', ' ');
        GraphMailAccount.SetClientSecret(ClientSecret);
        Clear(ClientSecretTxt);
        exit(true);
    end;
}
