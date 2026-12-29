# Ridge 1.4.1 / Supabase test build

This Flutter project targets the configured Supabase project snnczwraghdhwctuzcbd. The client uses a publishable key. No privileged API key should be compiled into an app. The SQLite pilot from 1.3 is no longer needed. No existing device data is copied into a company automatically.

## Installation

1. Review supabase/migrations/202612270001_ridge.sql and apply once in the intended Supabase SQL Editor or with the Supabase CLI. It installs new ridge_ tables, RPCs, RLS, a private bucket and the Realtime update signal. Do not reapply after success. Check that public.ridge_updates is in the supabase_realtime publication. Check existing Storage policies for broad grants before storing any customer media.
2. Enable verified email/password signups and configure the correct Auth site URL. Open Register company. Enter the company and Super Admin profile, commission default (blank disables tracking for new jobs), payment, inspection and voice options. Confirm the email and repeat Register company with the same details if asked. Credentials stay in Supabase Auth. One verified email belongs to one company in this version. Sessions are in memory. Sign in again on relaunch.
3. The owner opens Dashboard → Add employee. Select role, department and individual rights. Give View plus Create / Edit where needed. Team allows viewing all company leads. Assign permits changing the owner of visible leads. Finance controls payment records and commission summary. Catalogue editing requires Manager with Catalogue or Super Admin. Voice controls the microphone in the team UI. It cannot prevent keyboard dictation. Adding an employee reserves their email. It does not send email. The employee chooses Activate employee account, verifies that same email and signs in.
4. Dashboard → Roofing catalogue. Add a product, colour, category, dimensions, rates and photo. Use Quotes → client → Apply catalogue rates to copy values into the draft. The old quick estimate inside the lead editor is area-only. Review prices before sending.
5. Dashboard → Assignments & site updates. Assign employees, add a photo or MP4 up to 20 MiB, view a private signed link valid for five minutes and record payments if enabled. Set Agreed value in Edit client details. Commission is an estimate based on confirmed jobs and the percentage captured on first marking the lead as Freelancer. No payout ledger. Sales chart shows current conversion by assigned owner.
6. Enquiry dictation example: “name Ramani phone 9876543210 location Chennai area 400”. The quote mic for a selected client accepts “area 400 rate 80 labour 300 size 6 coverage 5.2 minimum 800 maximum 1600”. Use digits and labels. Review all fields before saving. Malayalam labels include പേര്, ഫോൺ, സ്ഥലം, വിസ്തീർണം, നിരക്ക്, കൂലി. This is field extraction, not general natural-language execution.
7. Test in two separate sessions. Watch Live on the main agenda. Realtime triggers a scoped refresh, with a 30 second fallback when the agenda is visible. Close forms or use Refresh records to fetch new data. Test disabling access, assignment, team scope, conflict handling and payment / inspection switches. Device-local and demo modes are independent of company access. Team data is online only. Team notifications while closed require a separate push setup. Verify OS permissions, voice, files and performance on hardware.

## Development

Run flutter pub get, flutter analyze lib test, flutter test and flutter build web --release. The generated build/web should be hosted at the site root with HTTPS. Override SUPABASE_URL and SUPABASE_PUBLISHABLE_KEY via --dart-define for a different build. Android APK displays Ridge and retains the existing upgrade identifier com.ridge.followups.preview. Flutter source defaults to com.ridge.followups. iOS media picker and PDF export are not wired. The supplied Android APK is a test distribution.

Use Node 24, npm install --prefix supabase/tests and node supabase/tests/permissions.mjs from the project root to run a disposable PostgreSQL test with stub Auth and Storage schemas. node supabase/tests/webhook.mjs tests the Meta function with mock requests. These tests never contact a live project.

## Optional services and rollout limits

The meta-leads Edge Function is for one Meta page routed to a configured company. Set META_VERIFY_TOKEN, META_APP_SECRET, META_PAGE_ID, META_PAGE_TOKEN, META_GRAPH_VERSION and META_COMPANY_ID privately in Edge Function secrets. Use the correct lead read permissions and subscription. Its service role stays inside the function. Deploy with gateway JWT verification disabled only for this webhook, which verifies the signature itself. Test duplicate lead deliveries. No live deployment or Meta subscription is included.

ridge_notification_queue stores new lead and assignment events. No FCM/APNs delivery yet. Register per-user device tokens, re-check assignment, active status and permissions before dispatch, use generic lock screen content and remove expired tokens. Configure Firebase for the exact Android package. Keep service credentials in managed secrets only.

Before production, review permissions and validation against direct API use, add rate limiting, account recovery, immutable audit and receipt reconciliation, test backups, and paginate large datasets. Company roles control lead access, not all individual fields. The checklist is optional and does not certify safety. Existing records may stay visible until a refresh. No GitHub push or live hosting is part of this archive.

## Startup and updates

Apply supabase/migrations/202612300001_company_setup.sql once for this single-company deployment before releasing the client. A fresh install checks the database and opens Admin / Employee login unless the project explicitly permits initial setup. Network failures and a missing migration default to login. Reinstalling, deleting a row or signing out cannot reopen setup. Only an administrative database reset (including truncation of the company table) reopens it. There is no client reset endpoint.

The 1.4.1 Android update uses versionCode 6 and the same preview application ID to preserve existing installs. A normal build uses the production ID. The signing key is not in Git. The bundled icons cover Android launcher densities, iOS app sizes and web. Keep the public Supabase project URL and publishable key separate from any privileged server-side secrets. The 202612270001 migration has already been applied on the configured project. Only apply it to new projects.

## Home screen icon

Settings → App icon offers Teal, Black, White, Atlantic and Terracotta. Follow app theme links Lagoon to Teal, Atlantic to Atlantic and Terracotta to Terracotta. The fixed choices are independent of the interface theme. The same picker is available from the grid icon on mobile registration and login. Android switches launcher aliases. iOS uses alternate icon sets and requires an Xcode build and device verification. The browser favicon stays fixed.
