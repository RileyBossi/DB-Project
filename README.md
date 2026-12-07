
# Health Insurance Management System

## 1. Database Setup

Requires Docker, the `cs460-postgres` container, and Python 3.

Run the following commands from the project root directory:

```bash
docker start cs460-postgres

docker exec cs460-postgres psql -U postgres -c "CREATE DATABASE health_insurance;"

docker exec -i cs460-postgres psql -U postgres -d health_insurance -v ON_ERROR_STOP=1 -f - < insurance.sql

docker exec -i cs460-postgres psql -U postgres -d health_insurance -v ON_ERROR_STOP=1 -f - < encryption.sql

docker exec -i cs460-postgres psql -U postgres -d health_insurance -v ON_ERROR_STOP=1 -f - < insurance_roles.sql

docker exec -i cs460-postgres psql -U postgres -d health_insurance -v ON_ERROR_STOP=1 -v member_key=member_key -f - < data.sql

docker exec -i cs460-postgres psql -U postgres -d health_insurance -v ON_ERROR_STOP=1 -f - < auditing.sql

docker exec -i cs460-postgres psql -U postgres -d health_insurance -v ON_ERROR_STOP=1 -f - < clark_wilson.sql

docker exec -i cs460-postgres psql -U postgres -d health_insurance -v ON_ERROR_STOP=1 -f - < concurrency.sql
```

Run the scripts in order and stop if any errors occur.

## 2. Application Setup

```bash
cd app/healthsecure
python3 -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt
```

Generate a Flask secret:

```bash
python3 -c "import secrets; print(secrets.token_hex(32))"
```

Create a `.env` file in the application directory:

```env
DB_HOST=127.0.0.1
DB_PORT=5433
DB_NAME=health_insurance
MEMBER_KEY=member_key
FLASK_SECRET=replace_with_generated_secret
```

Replace the Flask secret with the generated value.

Start the application:

```bash
python3 app.py
```

Navigate to http://127.0.0.1:5000.

## 3. Login Credentials

| Role | RBAC | Clark-Wilson | Password |
|---|---|---|---|
| Administrator | jsmith | cw_jsmith | passwordForJohn |
| Claims Processor | sjohnson | cw_sjohnson | passwordForSarah |
| Claims Processor | mbrown | cw_mbrown | passwordForMichael |
| Representative | edavis | cw_edavis | passwordForEmily |
| Representative | jwilson | cw_jwilson | passwordForJessica |
| Auditor | jmiller | cw_jmiller | passwordForJames |

## 4. SQL Injection Demo

Log in as `sjohnson` and navigate to:

http://127.0.0.1:5000/injection-demo

Test input:

```sql
' OR '1'='1' --
```
