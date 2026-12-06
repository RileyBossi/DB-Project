/*Concurrency control on TPs:
   1. Lock while reading. The lock prevents a situtation
   where two calls read and act on same claim.
   SELECT FOR UPDATE makes the second call wait, then read the committed value.
   2. Avoid having a claim with two payments*/

/* 1. Lock the claim row while reading it. */
CREATE OR REPLACE FUNCTION approve_claim(p_claim_ID INTEGER)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_me INTEGER := current_employee_id();
    v_claim Claims%ROWTYPE;
BEGIN
    SELECT * INTO v_claim FROM Claims WHERE claim_ID = p_claim_ID
    FOR UPDATE; 

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Claim % does not exist', p_claim_ID;
    END IF;
    IF v_me IS NULL OR v_claim.employee_ID <> v_me THEN
        RAISE EXCEPTION 'Claim % is not assigned to you', p_claim_ID;
    END IF;
    IF v_claim.status <> 'Pending' THEN
        RAISE EXCEPTION 'Claim % is not pending', p_claim_ID;
    END IF;
    IF v_claim.submitted_by = v_me THEN
        RAISE EXCEPTION 'Separation of duties: you submitted claim %', p_claim_ID;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM Member_Policies
                   WHERE policy_ID = v_claim.policy_ID
                   AND v_claim.claim_date BETWEEN effective_date AND expiration_date) THEN
        RAISE EXCEPTION 'Policy % no longer covers claim %', v_claim.policy_ID, p_claim_ID;
    END IF;

    UPDATE Claims SET status = 'Approved', decided_by = v_me
    WHERE claim_ID = p_claim_ID;

    INSERT INTO Payments (claim_ID, approved_amount, payment_date)
    VALUES (p_claim_ID, v_claim.amount, CURRENT_DATE);

    INSERT INTO Audit_Logs (employee_ID, action, affected_record)
    VALUES (v_me, 'approve_claim', 'claims claim_id=' || p_claim_ID);
END;
$$;

CREATE OR REPLACE FUNCTION deny_claim(p_claim_ID INTEGER)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_me INTEGER := current_employee_id();
    v_claim Claims%ROWTYPE;
BEGIN
    SELECT * INTO v_claim FROM Claims WHERE claim_ID = p_claim_ID
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Claim % does not exist', p_claim_ID;
    END IF;
    IF v_me IS NULL OR v_claim.employee_ID <> v_me THEN
        RAISE EXCEPTION 'Claim % is not assigned to you', p_claim_ID;
    END IF;
    IF v_claim.status <> 'Pending' THEN
        RAISE EXCEPTION 'Claim % is not pending', p_claim_ID;
    END IF;

    UPDATE Claims SET status = 'Denied', decided_by = v_me
    WHERE claim_ID = p_claim_ID;

    INSERT INTO Audit_Logs (employee_ID, action, affected_record)
    VALUES (v_me, 'deny_claim', 'claims claim_id=' || p_claim_ID);
END;
$$;

/* 2. The database enforces one payment per claim. */
ALTER TABLE Payments
    ADD CONSTRAINT uq_payments_claim UNIQUE (claim_ID);
