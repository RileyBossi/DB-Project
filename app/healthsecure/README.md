# HealthSecure — local classroom application

Uses the existing health_insurance database; does not create or reset it. Synthetic data only. Python 3.10+.

1. Correct your schema: `CREATE EXTENSION IF NOT EXISTS pgcrypto;`, `dob BYTEA NOT NULL`, `address BYTEA`, `member_phone_no VARCHAR(10) NOT NULL`. If tables already contain data, back up and migrate separately; do not blindly drop them. The app assumes these types and pgcrypto in public.
2. Run encryption_corrected.sql as database owner, then your insurance_roles.sql (or just missing grants if already applied). Create individual LOGIN accounts, grant exactly one group role to each, and use matching Employee.login records. Use SCRAM/password authentication for TCP connections, not trust. Do not use postgres or table owners as application accounts. Populate synthetic data using the same encryption key. IDs are manually entered. No sample data or audit triggers were supplied; audit screen reads existing logs only.
3. From this folder on your Mac:

```sh
python3 -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt
cp .env.example .env
```

Edit .env: set MEMBER_KEY to the same key used for encrypted sample data; set FLASK_SECRET to a random value (`python3 -c 'import secrets; print(secrets.token_hex(32))'`). Do not commit .env. Then run `python3 app.py` and open http://127.0.0.1:5000.

## Scope and limitations
- Local single-process demonstration, not production or real patient data. Credentials kept in process memory for 30 minutes, not in browser cookies; restart clears sessions. Local HTTP only; no TLS, rate limiting, external KMS or production session store. Database logging must not expose key parameters.
- Role determined from PostgreSQL memberships; all queries run under employee login. Parameterized values, fixed identifier allowlists, CSRF checks. UI only offers pending claim decisions, but your current database policy still allows reversing decisions via direct SQL. Strengthen it separately if desired.
- Representative submits claims using manually entered processor ID (no employee read grant). Database does not validate processor role. Administrator employee creation adds metadata only, not PostgreSQL login; login/role provisioning remains a database-owner task. Employee update UI only changes name to avoid identity mapping edits; your SQL grants remain broader.
- Direct member writes can bypass encryption under your existing grants. Address updates in the app encrypt the new value. Update forms replace all listed fields; enter current values for unchanged fields. No duplicate-payment or cumulative payment protection added. No audit trigger implementation supplied.
- Test with all four individual accounts, assigned/unassigned claims, encrypted members, denied writes, and audit logs. Live database integration has not been tested here.
