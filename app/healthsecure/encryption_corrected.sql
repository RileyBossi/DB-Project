-- Run as database owner after correcting schema, before role grants.
CREATE EXTENSION IF NOT EXISTS pgcrypto;
CREATE OR REPLACE FUNCTION insert_member(p_member_ID INTEGER,p_name VARCHAR,p_dob DATE,p_address VARCHAR,p_phone VARCHAR,p_email VARCHAR,p_key TEXT)
RETURNS VOID LANGUAGE SQL SECURITY INVOKER AS $$
INSERT INTO public.members(member_id,name,dob,address,member_phone_no,member_email)
VALUES(p_member_ID,p_name,public.pgp_sym_encrypt(p_dob::text,p_key),public.pgp_sym_encrypt(p_address,p_key),p_phone,p_email);
$$;
CREATE OR REPLACE FUNCTION decrypt_member(p_member_ID INTEGER,p_key TEXT)
RETURNS TABLE(member_ID INTEGER,name VARCHAR,dob DATE,address TEXT)
LANGUAGE SQL SECURITY INVOKER AS $$
SELECT m.member_id,m.name,public.pgp_sym_decrypt(m.dob,p_key)::date,public.pgp_sym_decrypt(m.address,p_key) FROM public.members m WHERE m.member_id=p_member_ID;
$$;
REVOKE ALL ON FUNCTION insert_member(INTEGER,VARCHAR,DATE,VARCHAR,VARCHAR,VARCHAR,TEXT) FROM PUBLIC;
REVOKE ALL ON FUNCTION decrypt_member(INTEGER,TEXT) FROM PUBLIC;
