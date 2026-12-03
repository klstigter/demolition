codeunit 60600 "GMC Graph Mail Connector" implements "Email Connector"
{
    Permissions = tabledata "GMC Graph Mail Account" = rimd;

    procedure Send(EmailMessage: Codeunit "Email Message"; AccountId: Guid)
    var
        GraphMailClient: Codeunit "GMC Graph Mail Client";
    begin
        GraphMailClient.Send(EmailMessage, AccountId);
    end;

    procedure GetAccounts(var Accounts: Record "Email Account")
    var
        GraphMailAccount: Record "GMC Graph Mail Account";
    begin
        if GraphMailAccount.FindSet() then
            repeat
                Accounts.Init();
                Accounts."Account Id" := GraphMailAccount."Account Id";
                Accounts.Name := GraphMailAccount.Name;
                Accounts."Email Address" := GraphMailAccount."Email Address";
                Accounts.Connector := Enum::"Email Connector"::"GMC Graph App-Only";
                Accounts.Insert();
            until GraphMailAccount.Next() = 0;
    end;

    procedure ShowAccountInformation(AccountId: Guid)
    var
        GraphMailAccount: Record "GMC Graph Mail Account";
    begin
        GraphMailAccount.Get(AccountId);
        GraphMailAccount.SetRecFilter();
        Page.Run(Page::"GMC Graph Mail Account", GraphMailAccount);
    end;

    procedure RegisterAccount(var EmailAccount: Record "Email Account"): Boolean
    var
        GraphMailAccount: Record "GMC Graph Mail Account";
        AccountWizard: Page "GMC Graph Mail Account Wizard";
    begin
        AccountWizard.RunModal();
        if not AccountWizard.CreateAccount(GraphMailAccount) then
            exit(false);

        EmailAccount."Account Id" := GraphMailAccount."Account Id";
        EmailAccount.Name := GraphMailAccount.Name;
        EmailAccount."Email Address" := GraphMailAccount."Email Address";
        exit(true);
    end;

    procedure DeleteAccount(AccountId: Guid): Boolean
    var
        GraphMailAccount: Record "GMC Graph Mail Account";
    begin
        if GraphMailAccount.Get(AccountId) then
            exit(GraphMailAccount.Delete(true));
        exit(false);
    end;

    procedure GetLogoAsBase64(): Text
    begin
        exit('');
    end;

    procedure GetDescription(): Text[250]
    var
        DescriptionTxt: Label 'Send from a Microsoft 365 mailbox through Microsoft Graph with an app-only token. Works without a signed-in user (API calls, job queue).';
    begin
        exit(DescriptionTxt);
    end;
}
