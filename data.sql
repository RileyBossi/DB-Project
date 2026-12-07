/*Populate Members Table*/
SELECT insert_member(
    501, 'John Smith', '1985-05-12',
    '123 Main Street, Hartford CT',
    '8605550101', 'john@example.com', :'member_key'
);

SELECT insert_member(
    502, 'Sarah Williams', '1992-08-23',
    '45 Oak Avenue, Bristol CT',
    '8605550102', 'sarah@example.com', :'member_key'
);

SELECT insert_member(
    503, 'Michael Davis', '1978-03-15',
    '78 Park Road, New Britain CT',
    '8605550103', 'michael@example.com', :'member_key'
);

/*Populate Insurance Plans*/
INSERT INTO Insurance_Plans
    (plan_ID, plan_name, deductible, coverage_details)
VALUES
    (1, 'Basic', 5000.00, 'Basic medical and emergency coverage'),
    (2, 'Standard', 2000.00, 'Medical, emergency and specialist coverage'),
    (3, 'Premium', 500.00, 'Comprehensive medical and specialist coverage');

/*Populate Providers*/
INSERT INTO Provider
    (provider_ID, provider_name, speciality,
     provider_phone, provider_email)
VALUES
    (101, 'Central Medical', 'Primary Care',
     '8605550201', 'central@example.com'),

    (102, 'Hartford Cardiology', 'Cardiology',
     '8605550202', 'cardiology@example.com'),

    (103, 'Oak Orthopedics', 'Orthopedics',
     '8605550203', 'ortho@example.com'),

    (104, 'Valley Dermatology', 'Dermatology',
     '8605550204', 'derm@example.com'),

    (105, 'Connecticut Imaging', 'Radiology',
     '8605550205', 'imaging@example.com');

/*Populate Employees*/
INSERT INTO Employee
    (employee_ID, role, name, login)
VALUES
    (1, 'Administrator', 'John Smith', 'jsmith'),
    (2, 'Claims Processor', 'Sarah Johnson', 'sjohnson'),
    (3, 'Claims Processor', 'Michael Brown', 'mbrown'),
    (4, 'Representative', 'Emily Davis', 'edavis'),
    (5, 'Representative', 'Jessica Wilson', 'jwilson'),
    (6, 'Auditor', 'James Miller', 'jmiller');

/*Populate Member Policies*/
INSERT INTO Member_Policies
    (policy_ID, member_ID, plan_ID,
     effective_date, expiration_date)
VALUES
    (301, 501, 1, '2026-01-01', '2027-01-01'),
    (302, 502, 2, '2026-01-01', '2027-01-01'),
    (303, 503, 3, '2026-01-01', '2027-01-01');

/*Populate Claims*/
INSERT INTO Claims
    (claim_ID, provider_ID, member_ID, policy_ID,
     employee_ID, claim_date, amount, status)
VALUES
    (1001, 101, 501, 301, 2, '2026-11-01', 250.00, 'Pending'),
    (1002, 102, 502, 302, 2, '2026-11-02', 1500.00, 'Approved'),
    (1003, 103, 503, 303, 3, '2026-11-03', 3200.00, 'Pending'),
    (1004, 104, 501, 301, 2, '2026-11-04', 450.00, 'Denied'),
    (1005, 105, 502, 302, 2, '2026-11-05', 850.00, 'Approved'),
    (1006, 101, 503, 303, 3, '2026-11-06', 175.00, 'Denied');

/*Populate Payments*/
INSERT INTO Payments
    (payment_ID, claim_ID, approved_amount, payment_date)
VALUES
    (701, 1002, 1200.00, '2026-11-07'),
    (702, 1005, 750.00, '2026-11-08');

/*Create Employee Login Accounts*/
/*Administrator*/
CREATE ROLE jsmith LOGIN PASSWORD 'passwordForJohn';
GRANT Administrator TO jsmith;

/* Claims Processors */
CREATE ROLE sjohnson LOGIN PASSWORD 'passwordForSarah';
GRANT Claims_processor TO sjohnson;

CREATE ROLE mbrown LOGIN PASSWORD 'passwordForMichael';
GRANT Claims_processor TO mbrown;

/* Representatives */
CREATE ROLE edavis LOGIN PASSWORD 'passwordForEmily';
GRANT Representative TO edavis;

CREATE ROLE jwilson LOGIN PASSWORD 'passwordForJessica';
GRANT Representative TO jwilson;

/* Auditor */
CREATE ROLE jmiller LOGIN PASSWORD 'passwordForJames';
GRANT Auditor TO jmiller;