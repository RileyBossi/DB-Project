/*Insert a member with encryption*/
CREATE FUNCTION insert_member(
    p_member_ID INTEGER,
    p_name VARCHAR,
    p_dob DATE,
    p_address VARCHAR,
    p_phone VARCHAR
    p_address VARCHAR,
    p_phone_no VARCHAR,
    p_email VARCHAR,
    p_key TEXT
)
RETURNS VOID
LANGUAGE SQL
AS $$
    INSERT INTO MEMBERS (
       member_ID,
       name,
       dob,
       address,
       member_phone_no,
       member_email
    )
    VALUES (
        p_member_ID,
        p_name,
        pgp_sys_encrypt(p_dob::TEXT, p_key),
        pgp_sys_encrypt(p_address::TEXT, p_key),
        p_phone,
        p_email
    );
$$;

/*Decrypt sensitive member information*/
CREATE FUNCTION decrypt_member(
    p_member_ID INTEGER,
    p_key TEXT
)
RETURNS TABLE (
    member_ID INTEGER,
    name VARCHAR,
    dob DATE,
    address TEXT
)
LANGUAGE SQL
SECURITY INVOKER
AS $$
    SELECT
        Members.member_ID,
        Members.name,
        pgp_sym_decrypt(Members.dob, p_key)::DATE,
        pgp_sym_decrypt(Members.address, p_key)
    FROM Members
    WHERE Members.member_ID = p_member_ID;
$$;

