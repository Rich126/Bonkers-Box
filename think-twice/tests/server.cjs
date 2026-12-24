const fs=require('fs'),path=require('path'),{stripTypeScriptTypes}=require('node:module'),{webcrypto}=require('node:crypto');
async function makeHandler(db,publicKey='sb_publishable_test'){
 const {avatarPayload}=await import('../../supabase/functions/think-twice/avatars.mjs');const {buildDeck,buildTieQuestion}=await import('../../supabase/functions/think-twice/questions.mjs');let handler;const failures=[];
 const env={SUPABASE_URL:'https://database.invalid',SUPABASE_SECRET_KEYS:JSON.stringify({default:'server-only-test-key'}),SUPABASE_PUBLISHABLE_KEYS:JSON.stringify({default:publicKey})};
 const Deno={env:{get:key=>env[key]},serve:fn=>{handler=fn;}};
 const fetchDB=async(url,options)=>{const name=new URL(url).pathname.split('/').at(-1),p=JSON.parse(options.body);try{let result;if(name==='tt_gate')result=await db.query('select public.tt_gate($1,$2,$3) as data',[p.p_key,p.p_seconds,p.p_limit]);else if(name==='tt_command')result=await db.query('select public.tt_command($1,$2,$3,$4::jsonb) as data',[p.p_action,p.p_player,p.p_token,JSON.stringify(p.p_payload)]);else throw Error('Unknown RPC');return new Response(JSON.stringify(result.rows[0].data),{status:200});}catch(error){failures.push(error);return new Response(JSON.stringify({error:'Database failure'}),{status:500});}};
 const source=stripTypeScriptTypes(fs.readFileSync(path.resolve(__dirname,'../../supabase/functions/think-twice/index.ts'),'utf8').replace(/^import .*\n/gm,''));new Function('Deno','fetch','crypto','buildDeck','buildTieQuestion','avatarPayload',source)(Deno,fetchDB,webcrypto,buildDeck,buildTieQuestion,avatarPayload);
 return {handler,failures,call:async(action,data={},headers={})=>handler(new Request('https://edge.invalid',{method:'POST',headers:{apikey:publicKey,Origin:'https://spencergames.co.uk','Content-Type':'application/json','x-forwarded-for':'127.0.0.1',...headers},body:JSON.stringify({action,...data})}))};
}
module.exports={makeHandler};
