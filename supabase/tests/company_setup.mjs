import {PGlite} from '@electric-sql/pglite';
import fs from 'node:fs';
import assert from 'node:assert/strict';
let db=new PGlite();
let sql=fs.readFileSync('supabase/migrations/202612300001_company_setup.sql','utf8');
await db.exec("create role anon; create role authenticated; create table public.ridge_companies(name text);insert into public.ridge_companies values('Existing');");
async function check(expected){
await db.exec("set role anon");
assert.equal((await db.query('select public.ashcrest_setup_open() as v')).rows[0].v,expected);
await assert.rejects(db.exec("select * from ashcrest_private.setup_lock"));
await assert.rejects(db.exec("truncate public.ridge_companies"));
await db.exec("reset role");}
await db.exec(sql);await db.exec(sql);await check(false);
const add="insert into public.ridge_companies values ('First')";
await assert.rejects(db.exec(add),/already registered/);
await db.exec("delete from public.ridge_companies");await check(false);
await db.exec("truncate public.ridge_companies");await check(true);
await db.exec("begin;"+add+";rollback");await check(true);
await db.exec(add);await check(false);await assert.rejects(db.exec(add),/already registered/);
console.log("Setup tests passed");await db.close();
