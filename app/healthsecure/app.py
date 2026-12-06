import os, secrets, time
from functools import wraps
from flask import Flask, render_template, request, redirect, url_for, session, flash, abort, g
import psycopg
from psycopg import sql
from psycopg.rows import dict_row
from dotenv import load_dotenv
load_dotenv()
app=Flask(__name__)
app.secret_key=os.getenv('FLASK_SECRET') or secrets.token_hex(32)
app.config.update(SESSION_COOKIE_HTTPONLY=True, SESSION_COOKIE_SAMESITE='Strict', MAX_CONTENT_LENGTH=65536)
# Local single-process demo: credentials remain in server memory, never in cookies.
accounts={}
roles={'administrator':'Administrator','claims_processor':'Claims Processor','representative':'Representative','auditor':'Auditor',
'cw_administrator':'Administrator (Clark-Wilson)','cw_claims_processor':'Claims Processor (Clark-Wilson)','cw_representative':'Representative (Clark-Wilson)','cw_auditor':'Auditor (Clark-Wilson)'}
# Fixed allowlist: table, readable columns, insert columns, update columns, primary key
spec={
'plans':('insurance_plans','plan_id plan_name deductible coverage_details','plan_id plan_name deductible coverage_details','plan_name deductible coverage_details','plan_id'),
'providers':('provider','provider_id provider_name speciality provider_phone provider_email','provider_id provider_name speciality provider_phone provider_email','provider_name speciality provider_phone provider_email','provider_id'),
'employees':('employee','employee_id name role login','employee_id name role login','name','employee_id'),
'claims':('claims','claim_id provider_id member_id policy_id employee_id claim_date amount status','claim_id provider_id member_id policy_id employee_id claim_date amount','status','claim_id'),
'payments':('payments','payment_id claim_id approved_amount payment_date','payment_id claim_id approved_amount payment_date','','payment_id'),
'members':('members','member_id name member_phone_no member_email','member_id name dob address member_phone_no member_email','address member_phone_no member_email','member_id'),
'policies':('member_policies','policy_id member_id plan_id effective_date expiration_date','policy_id member_id plan_id effective_date expiration_date','effective_date expiration_date','policy_id'),
'audit':('audit_logs','log_id employee_id action affected_record timestamp','','','log_id'),
'integrity':('claims_integrity_check','claim_id problem','','','claim_id')}
access={'administrator':{'plans':'riu','providers':'riu','employees':'riu','claims':'r','payments':'ri'},'claims_processor':{'claims':'ru','members':'r','policies':'r','plans':'r','providers':'r','payments':'r'},'representative':{'members':'riu','policies':'riu','plans':'r','providers':'r','claims':'i'},'auditor':{'claims':'r','payments':'r','audit':'r','integrity':'r'},
# The following are Clark-Wilson counterparts: the roles make the same reads, but claim changes go through the TPs in data(). Also, no payment inserts.
'cw_administrator':{'plans':'riu','providers':'riu','employees':'riu','claims':'r','payments':'r'},'cw_claims_processor':{'claims':'ru','members':'r','policies':'r','plans':'r','providers':'r','payments':'r'},'cw_representative':{'members':'riu','policies':'riu','plans':'r','providers':'r','claims':'i'},'cw_auditor':{'claims':'r','payments':'r','audit':'r','integrity':'r'}}
labels={'plans':'Insurance plans','providers':'Providers','employees':'Employees','claims':'Claims','payments':'Payments','members':'Members','policies':'Member policies','audit':'Audit logs','integrity':'Integrity check'}
def connect(user,password):
    return psycopg.connect(host=os.getenv('DB_HOST','127.0.0.1'),port=os.getenv('DB_PORT','5433'),dbname=os.getenv('DB_NAME','health_insurance'),user=user,password=password,connect_timeout=5,row_factory=dict_row)
def identity(conn):
    with conn.cursor() as c:
        c.execute("SELECT r.rolname FROM pg_roles r WHERE r.rolname = ANY(%s) AND pg_has_role(session_user,r.oid,'USAGE')",(list(roles),))
        found=c.fetchall()
        c.execute('SELECT rolsuper, rolbypassrls FROM pg_roles WHERE rolname=session_user')
        flags=c.fetchone()
        if len(found)!=1 or flags['rolsuper'] or flags['rolbypassrls']: raise ValueError('Use an individual account with exactly one application role and no RLS bypass.')
        return found[0]['rolname']
@app.before_request
def before():
    now=time.monotonic()
    for k,v in list(accounts.items()):
        if now-v[2]>1800: accounts.pop(k,None)
    g.account=accounts.get(session.get('sid'))
    if request.method=='POST' and not secrets.compare_digest(str(session.get('csrf','')),request.form.get('csrf','!')): abort(400)
    if 'csrf' not in session: session['csrf']=secrets.token_hex(24)
@app.context_processor
def context():
    return dict(nav=access.get(getattr(g,'role',None),{}),labels=labels,role_name=roles.get(getattr(g,'role',None)),csrf=session.get('csrf'))
def protected(f):
    @wraps(f)
    def wrapper(*a,**kw):
        if not g.account: return redirect(url_for('login'))
        try:
            with connect(*g.account[:2]) as conn:
                g.conn=conn; g.role=identity(conn)
                return f(*a,**kw)
        except (psycopg.Error,ValueError) as e:
            # Avoid exposing SQL, credentials or encryption keys in error messages.
            # Clark-Wilson procedures error code is P0001 when an exception is raised. The message from the exception should be shown to the user to specify the error instead of just showing an error that can be interpreted as any other database error.
            state=getattr(e,'sqlstate',None)
            flash('Database operation rejected: '+(e.diag.message_primary if state=='P0001' else state or 'connection or role error'),'error')
            return render_template('error.html'),400
    return wrapper
@app.route('/login',methods=['GET','POST'])
def login():
    if request.method=='POST':
        user=request.form['username']; password=request.form['password']
        try:
            with connect(user,password) as conn: identity(conn)
            accounts.pop(session.get('sid'),None); session.clear(); sid=secrets.token_hex(32); accounts[sid]=(user,password,time.monotonic()); session.update(sid=sid,csrf=secrets.token_hex(24)); return redirect(url_for('dashboard'))
        except (psycopg.Error,ValueError): flash('Login failed. Check database credentials and role membership.','error')
    return render_template('login.html')
@app.post('/logout')
def logout():
    accounts.pop(session.get('sid'),None); session.clear(); return redirect(url_for('login'))
def query(q,params=()):
    with g.conn.cursor() as c:
        c.execute(q,params); return c.fetchall() if c.description else c.rowcount
def key():
    k=os.getenv('MEMBER_KEY')
    if not k: raise ValueError('Encryption key missing')
    return k
@app.route('/')
@protected
def dashboard():
    counts=[]
    for name,mode in access[g.role].items():
        if 'r' in mode:
            table,cols,*_=spec[name]; first=cols.split()[0]
            n=query(sql.SQL('SELECT count({}) AS n FROM {}').format(sql.Identifier(first),sql.Identifier(table)))[0]['n']; counts.append((labels[name],n))
    return render_template('dashboard.html',counts=counts,user=g.account[0])
@app.route('/data/<name>',methods=['GET','POST'])
@protected
def data(name):
    mode=access[g.role].get(name,'')
    if not mode: abort(403)
    table,read,insert,update,pk=spec[name]; cols=read.split(); ins=insert.split(); upd=update.split()
    if request.method=='POST':
        action=request.form.get('action'); fields=ins if action=='insert' else upd
        if action not in ('insert','update') or ('i' if action=='insert' else 'u') not in mode: abort(403)
        values=[request.form.get(x) or None for x in fields]
        if name=='claims' and g.role.startswith('cw_'):
            # Clark-Wilson: TPs handle claims changes
            if action=='insert':
                query('SELECT submit_claim(%s::integer,%s::integer,%s::integer,%s::integer,%s::integer,%s::date,%s::numeric)',values)
            else:
                if values[0] not in ('Approved','Denied'): abort(400)
                query('SELECT approve_claim(%s::integer)' if values[0]=='Approved' else 'SELECT deny_claim(%s::integer)',[request.form['record_id']])
            n=1
        elif name=='members' and action=='insert':
            query('SELECT insert_member(%s::integer,%s::varchar,%s::date,%s::varchar,%s::varchar,%s::varchar,%s::text)',values+[key()]); n=1
        elif name=='members':
            n=query('UPDATE members SET address=pgp_sym_encrypt(%s::text,%s), member_phone_no=%s, member_email=%s WHERE member_id=%s',[values[0],key(),*values[1:],request.form['record_id']])
        elif action=='insert':
            n=query(sql.SQL('INSERT INTO {} ({}) VALUES ({})').format(sql.Identifier(table),sql.SQL(',').join(map(sql.Identifier,fields)),sql.SQL(',').join(sql.Placeholder()*len(fields))),values)
        else:
            if name=='claims':
                if values[0] not in ('Approved','Denied'): abort(400)
                n=query("UPDATE claims SET status=%s WHERE claim_id=%s AND status='Pending'",[values[0],request.form['record_id']])
            else:
                n=query(sql.SQL('UPDATE {} SET {} WHERE {}=%s').format(sql.Identifier(table),sql.SQL(',').join(sql.SQL('{}=%s').format(sql.Identifier(x)) for x in fields),sql.Identifier(pk)),values+[request.form['record_id']])
        flash('Saved.' if n else 'No accessible matching row changed.','ok'); return redirect(url_for('data',name=name))
    rows=[]
    if 'r' in mode:
        if name=='members' and g.role in ('representative','cw_representative'):
            cols=cols+['address']; rows=query('SELECT member_id,name,member_phone_no,member_email,pgp_sym_decrypt(address,%s) AS address FROM members ORDER BY member_id',(key(),))
        else: rows=query(sql.SQL('SELECT {} FROM {} ORDER BY {}').format(sql.SQL(',').join(map(sql.Identifier,cols)),sql.Identifier(table),sql.Identifier(pk)))
    return render_template('data.html',name=name,title=labels[name],mode=mode,cols=cols,rows=rows,ins=ins,upd=upd,pk=pk)
@app.post('/member/decrypt')
@protected
def decrypt():
    if g.role not in ('claims_processor','cw_claims_processor'): abort(403)
    rows=query('SELECT * FROM decrypt_member(%s::integer,%s::text)',(request.form['member_id'],key()))
    return render_template('data.html',name='decrypted',title='Authorized member details',mode='r',cols=['member_id','name','dob','address'],rows=rows,ins=[],upd=[],pk='member_id')

@app.route('/injection-demo', methods=['GET', 'POST'])
@protected
def injection_demo():
    if g.role != 'claims_processor':
        abort(403)

    rows = []
    statement = ''

    if request.method == 'POST':
        member = request.form.get('member_name', '')
        mode = request.form.get('mode')

        if mode == 'unsafe':
            # Intentionally vulnerable query
            statement = (
                "SELECT member_id, name, member_email "
                "FROM members "
                f"WHERE name = '{member}'"
            )
            rows = query(statement)

        elif mode == 'safe':
            # Secure parameterized query
            statement = (
                "SELECT member_id, name, member_email "
                "FROM members "
                "WHERE name = %s"
            )
            rows = query(statement, (member,))

    return render_template(
        'injection.html',
        rows=rows,
        statement=statement
    )
    
if __name__=='__main__': app.run(host='127.0.0.1',port=5000,debug=False)