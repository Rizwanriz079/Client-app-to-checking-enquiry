import os,tempfile,secrets
from fastapi.testclient import TestClient
with tempfile.TemporaryDirectory() as folder:
    os.environ['RIDGE_DB']=folder+'/check.db'
    import server
    c=TestClient(server.app)
    def call(endpoint,token='',status=200,**body):
        r=c.post('/api/'+endpoint,json=body,headers={'Authorization':'Bearer '+token})
        assert r.status_code==status,(endpoint,r.text)
        return r.json()
    pwd=secrets.token_hex(14)
    def company(email):
        return call('register',company='Roof',name='Tester',login=email,password=pwd)['token']
    a,b=company('a@example.org'),company('b@example.org')
    credentials=dict(login='employee@example.org',password=pwd)
    call('invite',a,name='Sales',role='Sales',rights=['view','create'],**credentials)
    s=call('login',**credentials)['token']
    lead=dict(id=1,name='Test',site='Test',due=1800000000000,stage='enquiry',history=[],repeat=True)
    call('save',s,**lead)
    assert not call('state',b)['tasks']
    assert len(call('state',a)['tasks'])==1
    call('invite',s,403)
    call('export',s,403)
    call('save',s,403,_rev=1,**lead)
    call('save',a,409,**lead)
    call('save',a,_rev=1,**lead)
    user=call('state',a)['users'][-1]['id']
    call('permissions',b,403,id=user,role='Admin',rights=['view'])
    call('permissions',a,id=user,role='Admin',rights=['view'],active=False)
    call('state',s,401)
    call('login',status=401,**credentials)
    call('delete',a,id=1,_rev=2)
    call('import',a,tasks=[lead])
    assert len(call('export',a)['tasks'])==1
    call('logout',a)
    call('state',a,401)
    print('API checks passed')
