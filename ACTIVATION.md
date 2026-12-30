# Employee activation · 1.14.4+21

Apply to a test project first. The client depends on the new RPC. Keep the existing company, users and data.

1. Apply the earlier project migrations in order if missing, including the single-company setup lock. Run [202612300002_activation.sql](supabase/migrations/202612300002_activation.sql) in Supabase SQL Editor, then run [staff delegation](supabase/migrations/202612300003_staff_delegation.sql). It checks the issuing owner or authorized manager inside the Auth insert transaction. Only server-managed app metadata triggers staff creation. The CRM row remains unlinked until email verification and password replacement. No employee password is stored in CRM tables.
2. Deploy from the repository root with the Supabase CLI using `supabase functions deploy add-employee --project-ref snnczwraghdhwctuzcbd --no-verify-jwt` for the configured project. The function validates the bearer token via Auth getUser and checks the caller's employee creation permission before using its server key. Never put the server key in Flutter. Do not disable gateway verification on unrelated functions.
3. Under Authentication enable Email and Confirm email. Set up custom SMTP with a verified sender for delivery to employees. Copy [code.html](supabase/templates/code.html) into both Confirm signup and Reset password templates. Use a subject such as “Your Ashcrest verification code”. Do not include a confirmation URL. The app accepts 6–10 digits. This flow uses signup resend and password recovery, not Magic Link.
4. Set Site URL to your real HTTPS site. Add `ashcrestroofings://auth/return` to Redirect URLs. The optional Android shortcut only reopens the app. It carries no credentials and does not verify the account. Some mail apps block custom schemes. Switch back manually and enter the latest code. A cold restart requires starting sign-in again. Web users stay in the original tab.
5. Run Flutter analysis and tests with the project SDK, then build with the existing production application ID and signing setup. Install on a test phone before rollout.

## Checks

- Add an employee with a unique work email and a temporary password of at least 12 characters. Share it privately outside email. Admin roles use Admin, other staff use Employee. A wrong password must never create a user. Confirm the new Auth user and unlinked staff row exist.
- Enter the code from the first sign-in email. An empty code must disable Verify. Closing the new-password dialog must sign out. On another login, require matching new passwords again. Check that the temporary password fails after the change and the new password works.
- Existing confirmed accounts keep their passwords. For an earlier unlinked active employee with no Auth account, submit Add employee with the same email and a temporary password. Existing role and permissions are retained. If an Auth account already exists, use its password or recovery. Never overwrite it.
- Confirm managers can review their grants but cannot add employees without explicit Add employees permission or edit the device theme and icon. Verify the owner's Settings still offers both on Android.
- Before rollout test signup, resend, recovery, delayed or expired email, and Android app return on the target mail client. No existing email link is rewritten by these changes.
