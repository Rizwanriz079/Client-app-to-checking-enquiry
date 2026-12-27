# Ridge 1.3 pilot server

Use Python 3.12. From the project root, extract the supplied web archive to build/web so build/web/index.html exists, or build with Flutter. Run these commands on a development machine.

```sh
python3 -m venv .venv
. .venv/bin/activate
python -m pip install -r backend/requirements.txt httpx
python backend/check.py
export RIDGE_WEB="$PWD/build/web"
export RIDGE_DB="$PWD/backend/ridge.sqlite"
python -m uvicorn server:app --app-dir backend --host 127.0.0.1 --port 8000
```

Open http://127.0.0.1:8000 on the same machine. Settings → Team sign in → Register company. The server URL is the origin only, without /api. Create a test company and a Super Admin with a unique login email and at least 12 password characters. The company starts empty. For the disposable offline examples use Settings → Try demo data before signing in. Local mode is independent and is not password protected.

For Android, put the server behind a trusted HTTPS reverse proxy, serving the web root and /api on the same domain. Enter that origin in Team sign in. Never expose the database or project folder as static content. For a separate web origin set RIDGE_ORIGIN to the exact HTTPS web origin. Bind the database to persistent private disk on one host. Use one worker. Back up using SQLite's backup API and test restores. For multi-server use, plan a PostgreSQL migration. Do not share the preview key or ship preview builds to production.

In Dashboard add an employee, then use a second browser profile to sign in. The employee must have view, create and edit to work with their records. Without team scope they see only their own. Test disabling access and re-login. Refresh records manually after changes elsewhere. Optimistic revisions prevent overwriting concurrent edits. Employee role names are labels, with explicit grants for the leads module. Super Admin alone manages employees. JSON import accepts new IDs only (up to 500 rows). Export controls the bulk endpoint, not screenshots or copying from a visible record. API sessions live for eight hours, remain in memory in the client and are invalidated on permission changes. Previously viewed client data can remain visible until refresh or exit.

This is a test environment. Before real onboarding restrict public signup, enable verification and account recovery, add rate and body limits, stronger validation and logging, use employee invite and password rotation instead of administrator-issued shared passwords, and complete a security and device review. Local reminders don't become team push notifications. Team mode uses in-app reminders and session-only defaults. Local records do not migrate automatically. There is no iOS PDF handler yet.
