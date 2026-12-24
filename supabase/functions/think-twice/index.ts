import {avatarPayload} from './avatars.mjs';
import {buildDeck,buildMainPool,buildTiePool,QUESTIONS} from './questions.mjs';
const BASE=Deno.env.get('SUPABASE_URL')||'';
const envMap=(key:string)=>{try{return JSON.parse(Deno.env.get(key)||'{}');}catch{return {};}};
const ADMIN=envMap('SUPABASE_SECRET_KEYS').default||Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')||'';
const KEYS=new Set([...Object.values(envMap('SUPABASE_PUBLISHABLE_KEYS')).map((v:any)=>String(v).startsWith('sb_')?String(v):Deno.env.get(String(v))),Deno.env.get('SUPABASE_ANON_KEY')].filter(Boolean));
const ORIGINS=new Set(['https://spencergames.co.uk','https://www.spencergames.co.uk','https://rich126.github.io']);
const uuid=/^[a-f0-9]{8}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{12}$/i;
const hex=(a:Uint8Array)=>[...a].map(v=>v.toString(16).padStart(2,'0')).join('');
const hash=async(value:string)=>hex(new Uint8Array(await crypto.subtle.digest('SHA-256',new TextEncoder().encode(value))));
const knownQuestions=new Set([...QUESTIONS.flat().map(q=>q.id),...buildTiePool().map(q=>q.id)]);
const clean=(v:unknown,max:number)=>typeof v==='string'?v.replace(/[\u0000-\u001f\u007f]/g,'').trim().replace(/\s+/g,' ').slice(0,max):'';
function roomCode(){const chars='ABCDEFGHJKLMNPQRSTUVWXYZ23456789';return [...crypto.getRandomValues(new Uint8Array(6))].map(i=>chars[i%32]).join('');}
async function rpc(name:string,payload:unknown){const headers:Record<string,string>={apikey:ADMIN,'Content-Type':'application/json'};if(ADMIN.startsWith('eyJ'))headers.Authorization='Bearer '+ADMIN;const r=await fetch(BASE+'/rest/v1/rpc/'+name,{method:'POST',headers,body:JSON.stringify(payload)});const value=await r.json();if(!r.ok)throw Error('Database unavailable');return value;}
async function read(req:Request){if(!req.body)throw Error('Missing body');const reader=req.body.getReader(),parts:Uint8Array[]=[];let n=0;while(true){const v=await reader.read();if(v.done)break;n+=v.value.byteLength;if(n>393216){await reader.cancel();throw Error('Body too large');}parts.push(v.value);}const all=new Uint8Array(n);let at=0;for(const p of parts){all.set(p,at);at+=p.length;}return JSON.parse(new TextDecoder().decode(all));}
Deno.serve(async(req:Request)=>{const origin=req.headers.get('Origin')||'',headers:Record<string,string>={'Content-Type':'application/json','Cache-Control':'no-store','Vary':'Origin','Access-Control-Allow-Headers':'apikey, content-type, authorization','Access-Control-Allow-Methods':'POST, OPTIONS'};if(ORIGINS.has(origin))headers['Access-Control-Allow-Origin']=origin;const reply=(value:unknown,status=200)=>new Response(JSON.stringify(value),{status,headers});
 if(origin&&!ORIGINS.has(origin))return reply({error:'origin_denied'},403);
 if(req.method==='OPTIONS')return new Response(null,{status:204,headers});
 if(req.method!=='POST')return reply({error:'post_required'},405);
 if(!KEYS.has(req.headers.get('apikey')||''))return reply({error:'invalid_key'},401);
 let data:any;try{data=await read(req);}catch{return reply({error:'bad_request'},400);}
 if(!data||typeof data!=='object'||!['create','join','sync','leave','answer','start','next','pause','extend','reveal','void','lives','remove','restart','end','profile','avatars','watch'].includes(data.action))return reply({error:'bad_request'},400);
 try{
  if(data.action==='watch'){const code=String(data.code||'').toUpperCase().trim(),ids=data.player_ids??[];if(!/^[A-Z0-9]{6}$/.test(code)||!Array.isArray(ids)||ids.length>12||ids.some((id:any)=>typeof id!=='string'||!uuid.test(id)))return reply({error:'bad_request'},400);const value=await rpc('tt_watch',{p_code:code,p_ids:ids});return reply(value,value?.error?404:200);}
  let token=String(data.token||''),player:string|null=data.player_id||null,payload:any={};
  if(['create','join'].includes(data.action)){
   const name=clean(data.name,24);if(name.length<2)return reply({error:'invalid_name'},400);
   const ip=(req.headers.get('x-forwarded-for')||req.headers.get('x-real-ip')||'unknown').split(',')[0].trim();
   if(!await rpc('tt_gate',{p_key:await hash(data.action+':'+ip),p_seconds:data.action==='create'?3600:60,p_limit:data.action==='create'?20:120}))return reply({error:'wait'},429);
   token=hex(crypto.getRandomValues(new Uint8Array(32)));player=null;
   if(data.action==='create'){
    const seconds=data.seconds??30;if(![15,30,45,60].includes(seconds))return reply({error:'bad_request'},400);
    payload={name,title:clean(data.title,60)||'Think Twice Live',seconds,code:roomCode(),deck:buildDeck(crypto.getRandomValues(new Uint8Array(15)))};
   }else{payload={name,code:typeof data.code==='string'?data.code.toUpperCase().replace(/\s/g,''):''};if(!/^[A-Z0-9]{6}$/.test(payload.code))return reply({error:'invalid_code'},400);}
  }else{
   if(!uuid.test(player||'')||!/^[a-f0-9]{64}$/.test(token))return reply({error:'invalid_session'},401);
   if(data.action==='answer'){
    if(!Number.isInteger(data.game_no)||data.game_no<1||!Number.isInteger(data.question_index)||data.question_index<0||data.question_index>2147483646||typeof data.answer!=='string'||data.answer.length<1||data.answer.length>80)return reply({error:'bad_request'},400);
    payload={game_no:data.game_no,question_index:data.question_index,answer:data.answer};
   }
   if(['lives','remove'].includes(data.action)){if(!uuid.test(data.target_id||''))return reply({error:'bad_request'},400);payload.target_id=data.target_id;}
   if(data.action==='lives'){if(!Number.isInteger(data.lives)||data.lives<0||data.lives>2)return reply({error:'bad_request'},400);payload.lives=data.lives;}
   if(data.action==='next')payload.tie_pool=buildTiePool(crypto.getRandomValues(new Uint32Array(110)));
   if(data.action==='restart')payload.deck=buildDeck(crypto.getRandomValues(new Uint8Array(15)));
  }
  if(['create','join','restart'].includes(data.action)){if(data.seen_questions!==undefined&&(!Array.isArray(data.seen_questions)||data.seen_questions.length>4096||data.seen_questions.some((id:any)=>typeof id!=='string'||id.length>64)))return reply({error:'bad_request'},400);payload.seen_questions=[...new Set((data.seen_questions||[]).filter((id:string)=>knownQuestions.has(id)))];payload.question_pool=buildMainPool(crypto.getRandomValues(new Uint8Array(15)));}
  if(['create','join','profile'].includes(data.action)){const avatar=avatarPayload(data);if(!avatar)return reply({error:'invalid_avatar'},400);Object.assign(payload,avatar);}
  if(data.action==='avatars'){if(!Array.isArray(data.player_ids)||data.player_ids.length>12||data.player_ids.some((id:any)=>typeof id!=='string'||!uuid.test(id)))return reply({error:'bad_request'},400);payload.player_ids=data.player_ids;}
  let value:any;
  for(let attempt=0;attempt<3;attempt++){
   value=await rpc('tt_command',{p_action:data.action,p_player:player,p_token:await hash(token),p_payload:payload});
   if(value?.error!=='code_collision'||data.action!=='create')break;payload.code=roomCode();
  }
  if(value?.error)return reply(value,['invalid_session','session_expired'].includes(value.error)?401:value.error==='host_only'?403:409);
  return reply(['create','join'].includes(data.action)?{...value,token}:value);
 }catch{return reply({error:'unavailable'},503);}
});
