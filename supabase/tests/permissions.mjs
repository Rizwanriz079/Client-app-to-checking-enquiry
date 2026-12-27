import {PGlite} from '@electric-sql/pglite'
import fs from 'node:fs'
const pg=new PGlite()
await pg.exec(`create role service_role;create role authenticated; create role anon; create schema auth;create schema storage;
create table storage.buckets(id text,name text,public boolean,file_size_limit int,allowed_mime_types text[]);
create table storage.objects(bucket_id text,name text);
create table auth.users(id uuid primary key,email text,email_confirmed_at timestamptz default now());
create function auth.uid() returns uuid language sql as $$select current_setting('test.uid')::uuid$$;
insert into auth.users(id,email) select ('00000000-0000-0000-0000-00000000000'||i)::uuid,'user'||i||'@x.test' from generate_series(1,3)i;`)
await pg.exec(fs.readFileSync('supabase/migrations/202612270001_ridge.sql','utf8'))
await pg.exec('set role authenticated')
const call=async(i,op,d={})=>{await pg.exec("set test.uid='00000000-0000-0000-0000-00000000000"+i+"'");return (await pg.query('select public.ridge_api($1,$2) a',[op,JSON.stringify(d)])).rows[0].a}
const reject=async(...a)=>{try{await call(...a)}catch(e){console.log('Denied:',e.message);return}throw Error('allowed!')}
let a=await call(1,'register',{company:'Ashcrest',name:'Owner',commission:'5'})
await call(2,'register',{company:'other',name:'Owner 2'})
await call(1,'invite',{role:'Sales',name:'R',login:'user3@x.test',rights:['view','edit']})
let b=await call(3,'join')
await reject(3,'company',{})
let lead={id:1,name:'Ramani',site:'city',stage:'confirmed',repeat:true,due:1700000000000,history:[],extras:{source:'Freelancer',agreed:'1000'}}
await call(1,'save',lead)
await reject(3,'save',{...lead,_rev:1})
await reject(2,'assign',{id:1,_rev:1,employee:b.uid})
await call(1,'assign',{id:1,_rev:1,employee:b.uid})
await reject(1,'payment',{id:1,amount:'300',receipt:crypto.randomUUID()})
await call(1,'company',{company:'Ashcrest',payments:true,quality:true,voice:true,commission:6})
await call(1,'payment',{id:1,amount:'300',receipt:crypto.randomUUID()})
await call(3,'save',{...lead,_rev:2})
await reject(3,'save',{...lead,_rev:2})
let c=await call(1,'state')
if(c.tasks[0]._pct!==5||c.payments[0].amount!==300||(await call(3,'state')).payments.length|| (await call(2,'state')).tasks.length)throw Error('visibility')
await pg.exec('set role service_role');for(let i=0;i<2;i++)await pg.query("select public.ridge_meta($1,'355','Demo','123','Kochi')",[a.cid]);await pg.exec('set role authenticated');if((await call(1,'state')).tasks.length!==2)throw Error('Duplicate lead')
console.log('OK')
await pg.close()
