/* Changes are written to Audit_Logs.*/
/* Auto-increments log_id*/
ALTER TABLE Audit_Logs
    ALTER COLUMN log_ID ADD GENERATED ALWAYS AS IDENTITY;

ALTER TABLE Audit_Logs
    ALTER COLUMN timestamp SET DEFAULT now();

/* Identities who is behind a login. It does not supports Clark-Wilson. An equivalent
function is added by the Clark-Wilson module.*/
CREATE FUNCTION current_employee_id()
RETURNS INTEGER
LANGUAGE SQL
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
    SELECT employee_ID
    FROM Employee
    WHERE login = session_user;
$$;

REVOKE ALL ON FUNCTION current_employee_id() FROM PUBLIC;

/* Trigger function: one log row for every row inserted, updated or deleted.
   The SECURITY DEFINER makes sure that log_change can write to Audit_Logs. 
   No one else is allowed to directly write to Audit_Lo.
   TG_ARGV[0] refers to the name of the table's key column.*/
CREATE FUNCTION log_change()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_row JSONB;
BEGIN
    IF TG_OP = 'DELETE' THEN
        v_row := to_jsonb(OLD);
    ELSE
        v_row := to_jsonb(NEW);
    END IF;

    INSERT INTO Audit_Logs (employee_ID, action, affected_record)
    VALUES (
        current_employee_id(),
        TG_OP || ' ' || TG_TABLE_NAME,
        TG_TABLE_NAME || ' ' || TG_ARGV[0] || '=' || (v_row ->> TG_ARGV[0])
    );

    RETURN NULL; 
END;
$$;

REVOKE ALL ON FUNCTION log_change() FROM PUBLIC;

/* Create the trigger on table that security sentitive. */
CREATE TRIGGER trg_claims_audit
AFTER INSERT OR UPDATE OR DELETE ON Claims
FOR EACH ROW EXECUTE FUNCTION log_change('claim_id');

CREATE TRIGGER trg_payments_audit
AFTER INSERT OR UPDATE OR DELETE ON Payments
FOR EACH ROW EXECUTE FUNCTION log_change('payment_id');

CREATE TRIGGER trg_members_audit
AFTER INSERT OR UPDATE OR DELETE ON Members
FOR EACH ROW EXECUTE FUNCTION log_change('member_id');

CREATE TRIGGER trg_member_policies_audit
AFTER INSERT OR UPDATE OR DELETE ON Member_Policies
FOR EACH ROW EXECUTE FUNCTION log_change('policy_id');

/* The table is append-only, so no role can INSERT, UPDATE or DELETE.*/
REVOKE INSERT, UPDATE, DELETE ON Audit_Logs FROM PUBLIC;
