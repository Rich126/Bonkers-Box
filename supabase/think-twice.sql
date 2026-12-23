-- Think Twice Live: dedicated rooms, players and answers. No existing game rows are changed.
create table public.tt_rooms(
 id uuid primary key default gen_random_uuid(),code text unique not null check(code ~ '^[A-Z0-9]{6}$'),
 title text not null check(char_length(title) between 1 and 60),host_id uuid,deck jsonb not null check(jsonb_typeof(deck)='array' and jsonb_array_length(deck)=15),
 phase text not null default 'lobby' check(phase in('lobby','question','reveal','finished','closed')),
 game_no integer not null default 1,question_index integer not null default -1,seconds integer not null default 30 check(seconds between 15 and 120),
 deadline timestamptz,paused boolean not null default false,remaining_ms integer,voided boolean not null default false,end_reason text,notice jsonb,
 created_at timestamptz not null default now(),expires_at timestamptz not null default(now()+interval '24 hours')
);
create table public.tt_players(
 id uuid primary key default gen_random_uuid(),room_id uuid not null references public.tt_rooms(id) on delete cascade,
 token_hash text unique not null check(token_hash ~ '^[a-f0-9]{64}$'),name text not null check(char_length(name) between 2 and 24 and name=btrim(name) and name !~ '[[:cntrl:]]'),
 lives integer not null default 2 check(lives between 0 and 2),correct_count integer not null default 0,eligible boolean not null default false,
 joined_at timestamptz not null default now(),last_seen timestamptz not null default now(),left_at timestamptz
);
create unique index tt_active_name_idx on public.tt_players(room_id,lower(name)) where left_at is null;
create index tt_presence_idx on public.tt_players(room_id,left_at,last_seen);
create table public.tt_answers(
 room_id uuid not null references public.tt_rooms(id) on delete cascade,player_id uuid not null references public.tt_players(id) on delete cascade,
 game_no integer not null,question_index integer not null,answer text check(char_length(answer)<=80),given boolean not null default true,
 status text check(status in('correct','wrong','timeout','void')),submitted_at timestamptz default now(),graded_at timestamptz,
 primary key(room_id,player_id,game_no,question_index)
);
create index tt_answers_player_idx on public.tt_answers(player_id);
create table public.tt_room_signals(room_id uuid primary key references public.tt_rooms(id) on delete cascade,revision bigint not null default 1,updated_at timestamptz not null default now());
create table public.tt_rate_limits(key text not null,bucket bigint not null,hits integer not null default 1,created_at timestamptz not null default now(),primary key(key,bucket));
create index tt_rate_expiry_idx on public.tt_rate_limits(created_at);
alter table public.tt_rooms enable row level security;alter table public.tt_players enable row level security;alter table public.tt_answers enable row level security;alter table public.tt_room_signals enable row level security;alter table public.tt_rate_limits enable row level security;
revoke all on public.tt_rooms,public.tt_players,public.tt_answers,public.tt_room_signals,public.tt_rate_limits from public,anon,authenticated;
grant all on public.tt_rooms,public.tt_players,public.tt_answers,public.tt_room_signals,public.tt_rate_limits to service_role;
grant select on public.tt_room_signals to anon,authenticated;
create policy tt_rooms_server on public.tt_rooms for all to service_role using(true) with check(true);
create policy tt_players_server on public.tt_players for all to service_role using(true) with check(true);
create policy tt_answers_server on public.tt_answers for all to service_role using(true) with check(true);
create policy tt_signals_server on public.tt_room_signals for all to service_role using(true) with check(true);
create policy tt_rates_server on public.tt_rate_limits for all to service_role using(true) with check(true);
create policy tt_signals_read on public.tt_room_signals for select to anon,authenticated using(true);

create function public.tt_norm(p_answer text) returns text language sql immutable security invoker set search_path=pg_catalog,public as $$
 select regexp_replace(translate(upper(coalesce(p_answer,'')),'ÁÉÍÓÚÜÑ−','AEIOUUN-'),'[^A-Z0-9-]','','g')
$$;
create function public.tt_touch(p_room uuid) returns void language sql security invoker set search_path=pg_catalog,public as $$
 update public.tt_room_signals set revision=revision+1,updated_at=clock_timestamp() where room_id=p_room
$$;
create function public.tt_reap(p_room uuid) returns void language plpgsql security invoker set search_path=pg_catalog,public as $$
declare r public.tt_rooms;next_host uuid;gone integer;
begin
 select * into r from public.tt_rooms where id=p_room for update;if not found or r.phase='closed' then return;end if;
 update public.tt_players set left_at=clock_timestamp(),eligible=false where room_id=p_room and left_at is null and(last_seen<clock_timestamp()-interval '90 seconds' or r.expires_at<=clock_timestamp());get diagnostics gone=row_count;
 select id into next_host from public.tt_players where room_id=p_room and left_at is null order by joined_at,id limit 1;
 if next_host is null then update public.tt_rooms set phase='closed' where id=p_room;
 elsif not exists(select 1 from public.tt_players where id=r.host_id and left_at is null) then update public.tt_rooms set host_id=next_host,notice=jsonb_build_object('action','host_changed','name',(select name from public.tt_players where id=next_host)) where id=p_room;gone=gone+1;end if;
 if gone>0 or next_host is null then perform public.tt_touch(p_room);end if;
end $$;
create function public.tt_grade(p_room uuid,p_void boolean default false) returns void language plpgsql security invoker set search_path=pg_catalog,public as $$
declare r public.tt_rooms;p public.tt_players;a public.tt_answers;q jsonb;result text;
begin
 select * into r from public.tt_rooms where id=p_room for update;if not found or r.phase<>'question' then return;end if;q=r.deck->r.question_index;
 for p in select * from public.tt_players where room_id=p_room and eligible and left_at is null for update loop
  select * into a from public.tt_answers where room_id=p_room and player_id=p.id and game_no=r.game_no and question_index=r.question_index;
  if not found then insert into public.tt_answers(room_id,player_id,game_no,question_index,answer,given,submitted_at) values(p_room,p.id,r.game_no,r.question_index,null,false,null) returning * into a;end if;
  if a.graded_at is not null then continue;end if;
  if p_void then result='void';elsif not a.given then result='timeout';elsif exists(select 1 from jsonb_array_elements_text(q->'accepted') v where v=public.tt_norm(a.answer)) then result='correct';else result='wrong';end if;
  update public.tt_answers set status=result,graded_at=clock_timestamp() where room_id=p_room and player_id=p.id and game_no=r.game_no and question_index=r.question_index;
  update public.tt_players set lives=greatest(0,lives-case when result in('wrong','timeout') then 1 else 0 end),correct_count=correct_count+case when result='correct' then 1 else 0 end where id=p.id;
 end loop;
 update public.tt_rooms set phase=case when r.question_index>=14 or not exists(select 1 from public.tt_players where room_id=p_room and left_at is null and lives>0) then 'finished' else 'reveal' end,
 end_reason=case when r.question_index>=14 then 'complete' when not exists(select 1 from public.tt_players where room_id=p_room and left_at is null and lives>0) then 'all_out' else null end,paused=false,remaining_ms=null,voided=p_void where id=p_room;
 perform public.tt_touch(p_room);
end $$;
create function public.tt_sweep(p_room uuid) returns void language plpgsql security invoker set search_path=pg_catalog,public as $$
declare r public.tt_rooms;
begin
 perform public.tt_reap(p_room);select * into r from public.tt_rooms where id=p_room;
 if r.phase='question' and not r.paused and (r.deadline<=clock_timestamp() or not exists(select 1 from public.tt_players p where p.room_id=p_room and p.eligible and p.left_at is null and not exists(select 1 from public.tt_answers a where a.room_id=p_room and a.player_id=p.id and a.game_no=r.game_no and a.question_index=r.question_index and a.given))) then perform public.tt_grade(p_room,false);end if;
end $$;
create function public.tt_snapshot(p_room uuid,p_self uuid) returns jsonb language plpgsql security invoker set search_path=pg_catalog,public as $$
declare r public.tt_rooms;p public.tt_players;q jsonb;a public.tt_answers;
begin
 select * into r from public.tt_rooms where id=p_room;select * into p from public.tt_players where id=p_self and room_id=p_room;
 if r.question_index>=0 then q=(r.deck->r.question_index)-'accepted';if r.phase='question' then q=q-'answer'-'explanation';end if;end if;
 select * into a from public.tt_answers where room_id=p_room and player_id=p_self and game_no=r.game_no and question_index=r.question_index;
 return jsonb_build_object('server_now',clock_timestamp(),
 'room',jsonb_build_object('id',r.id,'code',r.code,'title',r.title,'host_id',r.host_id,'phase',r.phase,'game_no',r.game_no,'question_index',r.question_index,'total',15,'seconds',r.seconds,'deadline',r.deadline,'paused',r.paused,'remaining_ms',r.remaining_ms,'voided',r.voided,'end_reason',r.end_reason,'notice',r.notice,'revision',(select revision from public.tt_room_signals where room_id=p_room)),
 'question',q,'self',jsonb_build_object('id',p.id,'name',p.name,'lives',p.lives,'correct',p.correct_count,'is_host',p.id=r.host_id,'eligible',p.eligible,'answer',a.answer,'answered',coalesce(a.given,false),'status',case when r.phase<>'question' then a.status else null end),
 'players',(select coalesce(jsonb_agg(jsonb_build_object('id',x.id,'name',x.name,'lives',x.lives,'correct',x.correct_count,'is_host',x.id=r.host_id,'eligible',x.eligible,'answered',exists(select 1 from public.tt_answers y where y.room_id=p_room and y.player_id=x.id and y.game_no=r.game_no and y.question_index=r.question_index and y.given),'status',case when r.phase<>'question' then(select y.status from public.tt_answers y where y.room_id=p_room and y.player_id=x.id and y.game_no=r.game_no and y.question_index=r.question_index) else null end) order by x.correct_count desc,x.lives desc,x.joined_at,x.id),'[]') from public.tt_players x where x.room_id=p_room and x.left_at is null),
 'winners',(select coalesce(jsonb_agg(jsonb_build_object('id',x.id,'name',x.name) order by x.joined_at,x.id),'[]') from public.tt_players x where x.room_id=p_room and x.left_at is null and x.lives>0 and r.phase='finished' and r.end_reason='complete'));
end $$;
create function public.tt_gate(p_key text,p_seconds integer,p_limit integer) returns boolean language plpgsql security invoker set search_path=pg_catalog,public as $$
declare count integer;
begin insert into public.tt_rate_limits(key,bucket) values(p_key,floor(extract(epoch from clock_timestamp())/p_seconds)::bigint) on conflict(key,bucket) do update set hits=tt_rate_limits.hits+1 returning hits into count;return count<=p_limit;end $$;

create function public.tt_command(p_action text,p_player uuid,p_token text,p_payload jsonb) returns jsonb language plpgsql security invoker set search_path=pg_catalog,public as $$
declare r public.tt_rooms;p public.tt_players;a public.tt_answers;target public.tt_players;v_name text;new_lives integer;
begin
 if p_action in('create','join') then
  v_name=p_payload->>'name';if v_name is null or char_length(v_name) not between 2 and 24 or v_name<>btrim(v_name) or v_name ~ '[[:cntrl:]]' or coalesce(p_token,'') !~ '^[a-f0-9]{64}$' then return jsonb_build_object('error','invalid_name');end if;
  if p_action='create' then
   if jsonb_typeof(p_payload->'deck') is distinct from 'array' or jsonb_array_length(p_payload->'deck')<>15 or exists(select 1 from jsonb_array_elements(p_payload->'deck') q where jsonb_typeof(q->'accepted') is distinct from 'array' or jsonb_array_length(q->'accepted')<1) then return jsonb_build_object('error','invalid_deck');end if;
   if coalesce(p_payload->>'code','') !~ '^[A-Z0-9]{6}$' or char_length(coalesce(p_payload->>'title','')) not between 1 and 60 or (p_payload->>'seconds')::integer not between 15 and 120 then return jsonb_build_object('error','bad_request');end if;
   if exists(select 1 from public.tt_rooms where code=p_payload->>'code') then return jsonb_build_object('error','code_collision');end if;
   delete from public.tt_rooms where phase='closed' and expires_at<clock_timestamp()-interval '7 days';delete from public.tt_rate_limits where created_at<clock_timestamp()-interval '1 day';
   begin insert into public.tt_rooms(code,title,deck,seconds) values(p_payload->>'code',p_payload->>'title',p_payload->'deck',(p_payload->>'seconds')::integer) returning * into r;exception when unique_violation then return jsonb_build_object('error','code_collision');end;
  else
   select * into r from public.tt_rooms where code=p_payload->>'code' for update;if not found then return jsonb_build_object('error','invalid_code');end if;
   perform public.tt_sweep(r.id);select * into r from public.tt_rooms where id=r.id;
   if r.phase='closed' then return jsonb_build_object('error','invalid_code');end if;
   if r.phase<>'lobby' then return jsonb_build_object('error','game_started');end if;
   if exists(select 1 from public.tt_players where room_id=r.id and left_at is null and lower(name)=lower(v_name)) then return jsonb_build_object('error','name_taken');end if;
   if (select count(*) from public.tt_players where room_id=r.id and left_at is null)>=60 then return jsonb_build_object('error','room_full');end if;
  end if;
  insert into public.tt_players(room_id,token_hash,name) values(r.id,p_token,v_name) returning * into p;
  if p_action='create' then update public.tt_rooms set host_id=p.id where id=r.id;insert into public.tt_room_signals(room_id) values(r.id);else perform public.tt_touch(r.id);end if;
  return public.tt_snapshot(r.id,p.id);
 end if;
 select * into p from public.tt_players where id=p_player and token_hash=p_token;if not found then return jsonb_build_object('error','invalid_session');end if;
 select * into r from public.tt_rooms where id=p.room_id for update;perform public.tt_sweep(r.id);select * into r from public.tt_rooms where id=r.id;select * into p from public.tt_players where id=p.id;
 if r.phase='closed' then return jsonb_build_object('closed',true);end if;if p.left_at is not null then return jsonb_build_object('error','session_expired');end if;
 update public.tt_players set last_seen=clock_timestamp() where id=p.id;
 if p_action='sync' then return public.tt_snapshot(r.id,p.id);end if;
 if p_action='leave' then update public.tt_players set left_at=clock_timestamp(),eligible=false where id=p.id;perform public.tt_sweep(r.id);perform public.tt_touch(r.id);return jsonb_build_object('left',true);end if;
 if p_action='answer' then
  if (p_payload->>'game_no')::integer is distinct from r.game_no or (p_payload->>'question_index')::integer is distinct from r.question_index then return jsonb_build_object('error','stale_round');end if;
  select * into a from public.tt_answers where room_id=r.id and player_id=p.id and game_no=r.game_no and question_index=r.question_index;
  if found and a.given then if a.answer is not distinct from p_payload->>'answer' then return public.tt_snapshot(r.id,p.id);else return jsonb_build_object('error','already_answered');end if;end if;
  if r.phase<>'question' then return jsonb_build_object('error','answers_closed');end if;if r.paused then return jsonb_build_object('error','paused');end if;
  if p.lives<=0 or not p.eligible then return jsonb_build_object('error','out');end if;
  if char_length(coalesce(p_payload->>'answer','')) not between 1 and 80 then return jsonb_build_object('error','empty_answer');end if;
  insert into public.tt_answers(room_id,player_id,game_no,question_index,answer) values(r.id,p.id,r.game_no,r.question_index,p_payload->>'answer');
  perform public.tt_sweep(r.id);perform public.tt_touch(r.id);return public.tt_snapshot(r.id,p.id);
 end if;
 if p.id<>r.host_id then return jsonb_build_object('error','host_only');end if;
 if p_action in('start','next') then
  if p_action='start' and r.phase<>'lobby' or p_action='next' and r.phase<>'reveal' then return jsonb_build_object('error','wrong_phase');end if;
  if not exists(select 1 from public.tt_players where room_id=r.id and left_at is null and lives>0) then return jsonb_build_object('error','no_players');end if;
  update public.tt_rooms set phase='question',question_index=question_index+1,deadline=clock_timestamp()+make_interval(secs=>r.seconds),paused=false,remaining_ms=null,voided=false,notice=null,end_reason=null where id=r.id;
  update public.tt_players set eligible=lives>0 where room_id=r.id and left_at is null;
 elsif p_action='restart' then
  if jsonb_typeof(p_payload->'deck') is distinct from 'array' or jsonb_array_length(p_payload->'deck')<>15 then return jsonb_build_object('error','invalid_deck');end if;
  update public.tt_rooms set phase='lobby',game_no=game_no+1,question_index=-1,deck=p_payload->'deck',deadline=null,paused=false,remaining_ms=null,voided=false,end_reason=null,notice=null where id=r.id;
  update public.tt_players set lives=2,correct_count=0,eligible=false where room_id=r.id and left_at is null;
 elsif p_action='pause' then
  if r.phase<>'question' then return jsonb_build_object('error','wrong_phase');end if;
  if r.paused then update public.tt_rooms set paused=false,deadline=clock_timestamp()+make_interval(secs=>r.remaining_ms/1000.0),remaining_ms=null where id=r.id;
  else update public.tt_rooms set paused=true,remaining_ms=greatest(0,ceil(extract(epoch from(r.deadline-clock_timestamp()))*1000)::integer) where id=r.id;end if;
 elsif p_action='extend' then
  if r.phase<>'question' then return jsonb_build_object('error','wrong_phase');end if;
  if r.paused then update public.tt_rooms set remaining_ms=least(120000,remaining_ms+15000) where id=r.id;else update public.tt_rooms set deadline=least(clock_timestamp()+interval '120 seconds',deadline+interval '15 seconds') where id=r.id;end if;
 elsif p_action='reveal' then
  if r.phase<>'question' then return jsonb_build_object('error','wrong_phase');end if;perform public.tt_grade(r.id,false);
 elsif p_action='void' then
  if r.question_index<0 or r.voided or r.phase not in('question','reveal','finished') or r.end_reason='ended' then return jsonb_build_object('error','wrong_phase');end if;
  if r.phase='question' then perform public.tt_grade(r.id,true);
  else
   update public.tt_players x set lives=least(2,x.lives+case when refunded.status in('wrong','timeout') then 1 else 0 end),correct_count=greatest(0,x.correct_count-case when refunded.status='correct' then 1 else 0 end) from public.tt_answers refunded where refunded.room_id=r.id and refunded.player_id=x.id and refunded.game_no=r.game_no and refunded.question_index=r.question_index;
   update public.tt_answers set status='void' where room_id=r.id and game_no=r.game_no and question_index=r.question_index;
   update public.tt_rooms set voided=true,phase=case when r.question_index>=14 or not exists(select 1 from public.tt_players where room_id=r.id and left_at is null and lives>0) then 'finished' else 'reveal' end,end_reason=case when r.question_index>=14 then 'complete' when not exists(select 1 from public.tt_players where room_id=r.id and left_at is null and lives>0) then 'all_out' else null end where id=r.id;
  end if;
 elsif p_action='lives' then
  if r.phase='lobby' then return jsonb_build_object('error','wrong_phase');end if;new_lives=(p_payload->>'lives')::integer;
  if new_lives not between 0 and 2 then return jsonb_build_object('error','bad_request');end if;
  select * into target from public.tt_players where id=(p_payload->>'target_id')::uuid and room_id=r.id and left_at is null;if not found then return jsonb_build_object('error','player_missing');end if;
  update public.tt_players set lives=new_lives,eligible=case when r.phase='question' then new_lives>0 else eligible end where id=target.id;
  update public.tt_rooms set notice=jsonb_build_object('action','lives','name',target.name,'lives',new_lives),phase=case when r.phase='finished' and r.end_reason='all_out' and r.question_index<14 and new_lives>0 then 'reveal' else phase end,end_reason=case when r.phase='finished' and r.end_reason='all_out' and r.question_index<14 and new_lives>0 then null else end_reason end where id=r.id;
 elsif p_action='remove' then
  select * into target from public.tt_players where id=(p_payload->>'target_id')::uuid and room_id=r.id and left_at is null;if not found then return jsonb_build_object('error','player_missing');end if;if target.id=p.id then return jsonb_build_object('error','use_leave');end if;
  update public.tt_players set left_at=clock_timestamp(),eligible=false where id=target.id;update public.tt_rooms set notice=jsonb_build_object('action','removed','name',target.name) where id=r.id;perform public.tt_sweep(r.id);
 elsif p_action='end' then
  if r.phase='question' then perform public.tt_grade(r.id,true);end if;update public.tt_rooms set phase='finished',end_reason='ended',paused=false where id=r.id;
 else return jsonb_build_object('error','bad_request');end if;
 perform public.tt_touch(r.id);return public.tt_snapshot(r.id,p.id);
end $$;
revoke all on function public.tt_norm(text),public.tt_touch(uuid),public.tt_reap(uuid),public.tt_grade(uuid,boolean),public.tt_sweep(uuid),public.tt_snapshot(uuid,uuid),public.tt_gate(text,integer,integer),public.tt_command(text,uuid,text,jsonb) from public,anon,authenticated;
grant execute on function public.tt_norm(text),public.tt_touch(uuid),public.tt_reap(uuid),public.tt_grade(uuid,boolean),public.tt_sweep(uuid),public.tt_snapshot(uuid,uuid),public.tt_gate(text,integer,integer),public.tt_command(text,uuid,text,jsonb) to service_role;
do $$ begin if exists(select 1 from pg_publication where pubname='supabase_realtime') and not exists(select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename='tt_room_signals') then alter publication supabase_realtime add table public.tt_room_signals;end if;end $$;
notify pgrst,'reload schema';
