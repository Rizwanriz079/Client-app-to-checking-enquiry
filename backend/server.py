"""Single-host Ridge API. Run behind HTTPS. Database must be outside the web root."""
import hashlib, hmac, json, os, secrets, sqlite3, time
from contextlib import closing
from fastapi import FastAPI, HTTPException, Header
from fastapi.staticfiles import StaticFiles
from fastapi.middleware.cors import CORSMiddleware

app = FastAPI(docs_url=None, redoc_url=None, openapi_url=None)
if os.getenv("RIDGE_ORIGIN"):
    app.add_middleware(CORSMiddleware, allow_origins=[os.environ["RIDGE_ORIGIN"]],
                       allow_methods=["POST"], allow_headers=["authorization", "content-type"])
path = os.getenv("RIDGE_DB", "ridge.sqlite")
with closing(sqlite3.connect(path)) as db:
    db.executescript("""
    create table if not exists companies(id integer primary key, profile text not null);
    create table if not exists staff(id integer primary key, org integer, email text unique,
      salt blob, digest blob, name text, department text, role text, rights text, active integer);
    create table if not exists sessions(hash blob primary key, uid integer, expires integer);
    create table if not exists leads(org integer, id integer, owner integer, rev integer,
      body text, primary key(org,id));
    create table if not exists events(org integer, uid integer, action text, item integer, at integer);
    """)
ACTIONS = {'view','create','edit','delete','import','export','team'}
ROLES = {'Admin','Manager','Sales','Employee'}
def require(ok, msg="Access denied", code=403):
    if not ok:
        raise HTTPException(code, msg)

def password(p, salt):
    return hashlib.scrypt(p.encode(), salt=salt, n=2**15, r=8, p=3, maxmem=67108864)

def digest(token):
    return hashlib.sha256(token.encode()).digest()

def profile(d):
    result = {k:str(d.get(k,'')).strip()[:240] for k in ('company','address','phone','gst','email')}
    require(result['company'], 'Company name required', 422)
    return result

@app.post('/api/{action}')
def api(action:str, d:dict, authorization:str=Header(default='')):
    with closing(sqlite3.connect(path,timeout=10)) as c, c:
        c.row_factory=sqlite3.Row
        c.execute('begin immediate')
        now=int(time.time())
        email=str(d.get('login','')).strip().lower()
        pwd=str(d.get('password',''))
        def add(org,role,rights):
            name=str(d.get('name','')).strip()
            require(name and '@' in email and 12<=len(pwd)<=256, 'Name, email and 12+ character password required',422)
            salt=secrets.token_bytes(16)
            try:
                return c.execute('insert into staff values(null,?,?,?,?,?,?,?,?,1)',
                    (org,email,salt,password(pwd,salt),name,d.get('department',''),role,json.dumps(sorted(rights)))).lastrowid
            except sqlite3.IntegrityError:
                raise HTTPException(409,'Login already registered')
        if action in ('register','login'):
            if action=='register':
                org=c.execute('insert into companies values(null,?)',(json.dumps(profile(d)),)).lastrowid
                uid=add(org,'Super Admin',ACTIONS)
            else:
                row=c.execute('select * from staff where email=?',(email,)).fetchone()
                check=password(pwd,row['salt'] if row else bytes(16))
                require(row and row['active'] and hmac.compare_digest(check,row['digest']),'Check login or contact your administrator',401)
                uid=row['id']
            token=secrets.token_urlsafe(32)
            c.execute('delete from sessions where expires<=?',(now,))
            c.execute('insert into sessions values(?,?,?)',(digest(token),uid,now+28800))
            return {'token':token}
        key=digest(authorization.removeprefix('Bearer '))
        me=c.execute('select * from sessions join staff on staff.id=sessions.uid where hash=? and expires>? and active=1',(key,now)).fetchone()
        require(me,'Sign in again',401)
        org,uid=me['org'],me['id']
        owner=me['role']=='Super Admin'
        rights=set(json.loads(me['rights']))
        item=d.get('id')
        def audit():
            c.execute('insert into events values(?,?,?,?,?)',(org,uid,action,item,now))
        def rows():
            require('view' in rights)
            return [dict(json.loads(r['body']),_rev=r['rev'],_owner=r['owner']) for r in
                    c.execute('select * from leads where org=? and (owner=? or ?) order by id desc',(org,uid,'team' in rights))]
        if action=='logout':
            c.execute('delete from sessions where hash=?',(key,))
            return {}
        if action=='state':
            users=[dict(u) for u in c.execute('select id,name,email,department,role,rights,active from staff where org=?',(org,))] if owner else []
            return dict(profile=json.loads(c.execute('select profile from companies where id=?',(org,)).fetchone()[0]),
                        role=me['role'],name=me['name'],uid=uid,rights=sorted(rights),users=users,
                        tasks=rows() if 'view' in rights else [])
        if action in ('company','invite','permissions'):
            require(owner)
            if action=='company':
                c.execute('update companies set profile=? where id=?',(json.dumps(profile(d)),org))
            else:
                role=d.get('role')
                grant=set(d.get('rights',[]))
                require(role in ROLES and grant<=ACTIONS and ('view' in grant or not grant),'Check role and view permission',422)
                if action=='invite':
                    item=add(org,role,grant)
                else:
                    require(c.execute("update staff set rights=?,role=?,department=?,active=? where org=? and id=? and role!='Super Admin'",
                      (json.dumps(sorted(grant)),role,d.get('department',''),int(d.get('active')==True),org,item)).rowcount)
                    c.execute('delete from sessions where uid=?',(item,))
        elif action=='export':
            require('export' in rights)
            audit()
            return {'tasks':rows()}
        elif action in ('save','delete','import'):
            require('view' in rights)
            if action=='import':
                require({'import','create'}<=rights and isinstance(d.get('tasks'),list) and 0<len(d['tasks'])<=500)
            for record in (d['tasks'] if action=='import' else [d]):
                require(isinstance(record,dict),'Invalid record',422)
                item=record.get('id')
                require(type(item)==int and 0<item<20000000,'Invalid ID',422)
                old=c.execute('select * from leads where org=? and id=?',(org,item)).fetchone()
                if old:
                    require('team' in rights or old['owner']==uid)
                rev=record.get('_rev',0)
                require((old['rev'] if old else 0)==rev and not(action=='import' and old),'Record changed. Refresh and retry.',409)
                if action=='delete':
                    require(old and 'delete' in rights)
                    c.execute('delete from leads where org=? and id=?',(org,item))
                else:
                    require(('edit' if old else 'create') in rights)
                    body={k:v for k,v in record.items() if not k.startswith('_')}
                    require(isinstance(body.get('name'),str) and body['name'].strip() and
                       isinstance(body.get('site'),str) and type(body.get('due'))==int and 0<body['due']<5000000000000 and
                       type(body.get('repeat'))==bool and isinstance(body.get('history'),list) and
                       all(isinstance(x,str) for x in body['history']) and isinstance(body.get('extras',{}),dict) and
                       body.get('stage') in 'enquiry missed interested quoted waiting visit confirmed roofing quality done closed rejected'.split()
                       and all(type(body.get(k,0)) in (int,float) and 0<=body.get(k,0)<1e10 for k in ('rate','area','labour'))
                       and all(isinstance(body.get(k,''),str) for k in ('phone','project')), 'Invalid lead',422)
                    x=body.get('extras',{})
                    require(all(isinstance(x.get(k,''),str) for k in ('company','note','date','referrer','gst','qc'))
                            and x.get('source','Direct') in ('Direct','Architect','Engineer','Dealer','Shop','Freelancer','Interior designer','Other')
                            and all(type(x.get(k,0)) in (int,float) and 0<=x.get(k,0)<1e10 for k in ('size','cover','min','max'))
                            and (not x.get('detailed') or (0.01<=x.get('cover',0)<=x.get('size',0) and x.get('min',0)<=x.get('max',0)))
                            and all(body.get(k) is None or isinstance(body[k],str) for k in ('received','followed','heat')),
                            'Invalid quotation fields',422)
                    c.execute('insert or replace into leads values(?,?,?,?,?)',(org,item,old['owner'] if old else uid,rev+1,json.dumps(body)))
                audit()
            return {'rev':rev+1}
        else:
            raise HTTPException(404)
        audit()
        return {}
if os.getenv('RIDGE_WEB'):
    app.mount('/', StaticFiles(directory=os.environ['RIDGE_WEB'],html=True))
