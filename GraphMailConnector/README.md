# Graph Mail Connector (App-only) - part of DailyOptimizer

Email connector for Business Central 29 that sends through Microsoft Graph
(`POST /users/{mailbox}/sendMail`) with an **app-only token (client credentials)**.

Why: an SMTP account with OAuth 2.0 needs a signed-in (delegated) user. A request coming in through the API as the
Entra application "Access to NL_Test" (app reg BC_NL_TEST_API) has no such user, so the e-mail ended in Email Outbox
with `Failed to acquire access token. HTTP Status: 401`. This connector never needs a user, so it works from API
calls, job queue entries and normal users alike.

Objects (ID 60600-60601, inside the DailyOptimizer range): table/page `GMC Graph Mail Account`, page `GMC Graph Mail Account Wizard`, codeunits
`GMC Graph Mail Connector` (implements `Email Connector`) and `GMC Graph Mail Client`, enumextension on
`Email Connector` (value "Microsoft Graph (App-only)"), their permissions are in permission set `Demolition`.
The client secret is kept in isolated storage (module scope), never in the table.

## 1. Entra ID (portal.azure.com, tenant strong.tv)

Use a dedicated app registration (recommended, e.g. "BC Graph Mail") or BC_NL_TEST_API.

1. **Certificates & secrets** > New client secret. Copy the **Value** (not the Secret ID). Note the expiry date.
2. Pick **one** way to allow sending:
   - **A. Recommended - RBAC for Applications in Exchange (only the chosen mailbox):** do NOT add Mail.Send in Entra
     (an Entra grant is tenant-wide and adds up with the Exchange scope). In Exchange Online PowerShell:

     ```powershell
     Connect-ExchangeOnline
     # ObjectId = Object ID of the Enterprise application (service principal), not of the app registration
     New-ServicePrincipal -AppId <client-id> -ObjectId <enterprise-app-object-id> -DisplayName "BC Graph Mail"
     New-ManagementScope -Name "BC Mail Senders" -RecipientRestrictionFilter "PrimarySmtpAddress -eq 'dynamics@strong.tv'"
     New-ManagementRoleAssignment -App <client-id> -Role "Application Mail.Send" -CustomResourceScope "BC Mail Senders"
     Test-ServicePrincipalAuthorization -Identity <client-id> -Resource dynamics@strong.tv
     ```

   - **B. Simple - Entra permission:** API permissions > Add > Microsoft Graph > **Application permissions** >
     `Mail.Send` > Grant admin consent. The app can then send as **any** mailbox in the tenant.

`SMTP.SendAsApp` and the delegated `SMTP.Send` are not used by this connector.

## 2. Business Central (NL_Test)

1. Publish DailyOptimizer (it contains this connector).
2. Sandbox only: Extension Management > this extension > Configure > **Allow HttpClient Requests** = on.
3. Email Accounts > Add an email account > **Microsoft Graph (App-only)**: name, mailbox
   (e.g. `dynamics@strong.tv`), Tenant ID `a60762e1-df10-4e4b-8f44-174c51589110`, Client ID, Client Secret (Value).
4. Make it the default account, or assign it to the scenario "Sales Invoice" (Email Scenario Assignment).
5. Permission set **DEMOLITION** to the Entra application card **Access to NL_Test**
   (Microsoft Entra Applications > User Permission Sets) and to the users who send e-mail.
6. Email Accounts > select the new row > **Send Test Email**, then repeat the API call.

## Errors you may see in Email Outbox

| Message | Cause |
| --- | --- |
| Microsoft Graph could not be reached or no token was received... | wrong secret (Secret ID instead of Value / expired), wrong tenant or client ID, or HttpClient requests not allowed in the sandbox |
| HTTP 401 | token not accepted: Mail.Send (application) missing or not consented |
| HTTP 403 ErrorAccessDenied | the app may not send as this mailbox (RBAC scope / application access policy) |
| HTTP 404 | mailbox not found in this tenant |
| attachments are ... KB | the attachments are larger than 3 MB; one sendMail request cannot carry them |
