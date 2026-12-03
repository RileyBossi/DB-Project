/*Create Administrator role and assign permissions*/
CREATE ROLE Administrator NOLOGIN;
GRANT SELECT, INSERT, UPDATE ON Insurance_plans TO Administrator;
GRANT SELECT, INSERT, UPDATE ON Provider TO Administrator;
GRANT SELECT ON Claims TO Administrator;
GRANT SELECT, INSERT ON Payments TO Administrator;
GRANT SELECT, INSERT, UPDATE ON Employee TO Administrator;

/*Create Claims_processor role and assign permissions*/
CREATE ROLE Claims_processor NOLOGIN;
GRANT SELECT ON Members TO Claims_processor;
GRANT SELECT ON Insurance_Plans TO Claims_processor;
GRANT SELECT ON Member_Policies TO Claims_processor;
GRANT SELECT ON Provider TO Claims_processor;
GRANT SELECT ON Claims TO Claims_processor;
GRANT UPDATE(status) ON Claims TO Claims_processor;
GRANT SELECT ON Payments TO Claims_processor;

/*Create Representative role and assign permissions*/
CREATE ROLE Representative NOLOGIN;
GRANT SELECT(member_ID, name, address, member_phone_no, member_email) ON Members TO Representative;
GRANT INSERT ON Members TO Representative;
GRANT UPDATE(address, member_phone_no, member_email)
ON Members TO Representative;
GRANT SELECT ON Insurance_Plans TO Representative;
GRANT SELECT ON Member_Policies TO Representative;
GRANT INSERT ON Member_Policies TO Representative;
GRANT UPDATE(effective_date, expiration_date) ON Member_Policies TO Representative;
GRANT SELECT ON Provider TO Representative;
GRANT INSERT ON Claims TO Representative;

/*Create Auditor role and assign permissions*/
CREATE ROLE Auditor NOLOGIN;
GRANT SELECT ON Claims TO Auditor;
GRANT SELECT ON Payments TO Auditor;
GRANT SELECT ON Audit_Logs TO Auditor;

/*Enable RLS*/
ALTER TABLE Members ENABLE ROW LEVEL SECURITY;
ALTER TABLE Member_Policies ENABLE ROW LEVEL SECURITY;
ALTER TABLE Claims ENABLE ROW LEVEL SECURITY;
ALTER TABLE Payments ENABLE ROW LEVEL SECURITY;

/*Administrator*/
/*Claims*/
CREATE POLICY administrator_claims_select ON Claims
FOR SELECT TO Administrator
USING (true);

/*Payments*/
CREATE POLICY adminstrator_payments_select ON Payments
FOR SELECT TO Administrator
USING (true);

CREATE POLICY adminstrator_payments_insert ON Payments
FOR INSERT TO Administrator
WITH CHECK (EXISTS (
  SELECT 1
  FROM Claims
  WHERE Claims.claim_ID = Payments.claim_ID
  AND Claims.status = 'Approved'
));


/*Claims Processor*/
/*Allow Claims Processors to decrypt member information*/
REVOKE ALL ON FUNCTION decrypt_member(INTEGER, TEXT)
FROM PUBLIC;

GRANT EXECUTE ON FUNCTION decrypt_member(INTEGER, TEXT)
TO Claims_processor;


-- Retrieve employee ID of current logged in user
CREATE FUNCTION get_employee_id()
RETURNS INTEGER
LANGUAGE SQL
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
    SELECT employee_ID
    FROM public.Employee
    WHERE login = session_user
    AND role = 'Claims Processor';
$$;

REVOKE ALL ON FUNCTION get_employee_id() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION get_employee_id() TO Claims_processor;

/*Members*/
CREATE POLICY claims_processor_members_select ON Members
FOR SELECT TO Claims_Processor
USING (EXISTS (
    SELECT 1
    FROM Claims
    WHERE Claims.member_ID = Members.member_ID
    AND Claims.employee_ID = get_employee_id()
  )
);

/*Member Policies*/
CREATE POLICY claims_processor_member_policies_select ON Member_Policies
FOR SELECT TO Claims_processor
USING (EXISTS (
        SELECT 1
        FROM Claims
        WHERE Claims.policy_ID = Member_Policies.policy_ID
        AND Claims.employee_ID = get_employee_id()
    )
);

/*Claims*/
CREATE POLICY claims_processor_claims_select ON Claims
FOR SELECT TO Claims_processor 
USING (
    employee_ID = get_employee_id()
);

CREATE POLICY claims_processor_claims_update ON Claims
FOR UPDATE TO Claims_processor
USING (employee_id = get_employee_id());

/*Payments*/
CREATE POLICY claims_processor_payments_select ON Payments
FOR SELECT TO Claims_processor 
USING (EXISTS(
    SELECT 1
    FROM Claims
    WHERE Claims.claim_ID = Payments.claim_ID
    AND Claims.employee_ID = get_employee_id()
));


/*Representative*/
/*Allow Representatives to insert encrypted member information*/
REVOKE ALL ON FUNCTION insert_member(
    INTEGER, VARCHAR, DATE, VARCHAR, VARCHAR, VARCHAR, TEXT
) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION insert_member(
    INTEGER, VARCHAR, DATE, VARCHAR, VARCHAR, VARCHAR, TEXT
) TO Representative;

/*Members*/
CREATE POLICY representative_members_select ON Members
FOR SELECT TO Representative
USING (true);

CREATE POLICY representative_members_insert ON Members
FOR INSERT TO Representative
WITH CHECK (true);

CREATE POLICY representative_members_update ON Members
FOR UPDATE TO Representative
USING (true);

/*Member policies*/
CREATE POLICY representative_member_policies_select ON Member_Policies
FOR SELECT TO Representative 
USING (true);

CREATE POLICY representative_member_policies_insert ON Member_Policies
FOR INSERT TO Representative
WITH CHECK (true);

CREATE POLICY representative_member_policies_update ON Member_Policies
FOR UPDATE TO Representative
USING (true);

/*Claims*/
CREATE POLICY representative_claims_insert ON Claims
FOR INSERT TO Representative
WITH CHECK (
    status = 'Pending'
);


/*Auditor*/
/*Claims*/
CREATE POLICY auditor_claims_select ON Claims
FOR SELECT TO Auditor
USING (true);

/*Payments*/
CREATE POLICY auditor_payments_select ON Payments
FOR SELECT TO Auditor
USING (true);