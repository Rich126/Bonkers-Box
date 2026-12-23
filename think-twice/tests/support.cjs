const path=require('path'),fs=require('fs'),crypto=require('node:crypto');
const {PGlite}=require(process.env.THINK_TWICE_PGLITE_MODULE||path.resolve(__dirname,'../../.work/test-tools/node_modules/@electric-sql/pglite'));
async function makeDB(){const db=new PGlite();await db.exec('create role anon;create role authenticated;create role service_role bypassrls;');await db.exec(fs.readFileSync(path.resolve(__dirname,'../../supabase/think-twice.sql'),'utf8'));return db;}
const token=()=>crypto.randomBytes(32).toString('hex');
async function command(db,action,member=null,payload={}){return (await db.query('select public.tt_command($1,$2,$3,$4::jsonb) as data',[action,member?.id||null,member?.token||null,JSON.stringify(payload)])).rows[0].data;}
module.exports={makeDB,command,token,PGlite};
