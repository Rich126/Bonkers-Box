-- Upgrade only Think Twice; existing rooms, answers and all other games are preserved.
alter table public.tt_rooms add column if not exists starting_players integer not null default 0 check(starting_players>=0);
alter table public.tt_rooms add column if not exists winner_id uuid;
alter table public.tt_answers add column if not exists lives_before integer check(lives_before between 0 and 2);
alter table public.tt_rooms drop constraint if exists tt_rooms_deck_check;
alter table public.tt_rooms add constraint tt_rooms_deck_check check(jsonb_typeof(deck)='array' and jsonb_array_length(deck)>=15);
update public.tt_rooms r set starting_players=(select count(*) from public.tt_players entrants where entrants.room_id=r.id) where r.phase<>'lobby' and r.starting_players=0;
-- An old shared finish can continue into the new tie-breaker.
update public.tt_rooms r set winner_id=(select entrant.id from public.tt_players entrant where entrant.room_id=r.id and entrant.left_at is null and entrant.lives>0 limit 1) where r.phase='finished' and r.end_reason='complete' and (select count(*) from public.tt_players entrant where entrant.room_id=r.id and entrant.left_at is null and entrant.lives>0)=1;
update public.tt_rooms r set phase='reveal',end_reason=null where r.phase='finished' and r.end_reason='complete' and r.expires_at>clock_timestamp() and (select count(*) from public.tt_players entrant where entrant.room_id=r.id and entrant.left_at is null and entrant.lives>0)>1;
update public.tt_rooms set end_reason='all_out' where phase='finished' and end_reason='complete' and winner_id is null;
update public.tt_room_signals set revision=revision+1,updated_at=clock_timestamp();
create or replace function public.tt_norm(p_answer text) returns text language sql immutable security invoker set search_path=pg_catalog,public as $$
 select regexp_replace(translate(upper(coalesce(p_answer,'')),'ÁÉÍÓÚÜÑ−','AEIOUUN-'),'[^A-Z0-9-]','','g')
$$;
create or replace function public.tt_touch(p_room uuid) returns void language sql security invoker set search_path=pg_catalog,public as $$
 update public.tt_room_signals set revision=revision+1,updated_at=clock_timestamp() where room_id=p_room
$$;
create or replace function public.tt_reap(p_room uuid) returns void language plpgsql security invoker set search_path=pg_catalog,public as $$
declare r public.tt_rooms;next_host uuid;gone integer;
begin
 select * into r from public.tt_rooms where id=p_room for update;if not found or r.phase='closed' then return;end if;
 update public.tt_players set left_at=clock_timestamp(),eligible=false where room_id=p_room and left_at is null and(last_seen<clock_timestamp()-interval '90 seconds' or r.expires_at<=clock_timestamp());get diagnostics gone=row_count;
 select id into next_host from public.tt_players where room_id=p_room and left_at is null order by joined_at,id limit 1;
 if next_host is null then update public.tt_rooms set phase='closed' where id=p_room;
 elsif not exists(select 1 from public.tt_players where id=r.host_id and left_at is null) then update public.tt_rooms set host_id=next_host,notice=jsonb_build_object('action','host_changed','name',(select name from public.tt_players where id=next_host)) where id=p_room;gone=gone+1;end if;
 if gone>0 or next_host is null then perform public.tt_touch(p_room);end if;
end $$;
create or replace function public.tt_outcome(p_room uuid) returns void language plpgsql security invoker set search_path=pg_catalog,public as $$
declare r public.tt_rooms;alive integer;sole uuid;
begin
 select * into r from public.tt_rooms where id=p_room for update;if not found or r.phase in('lobby','closed','finished') then return;end if;
 select count(*) into alive from public.tt_players where room_id=p_room and left_at is null and lives>0;
 if alive=0 then update public.tt_rooms set phase='finished',end_reason='all_out',winner_id=null,paused=false,deadline=null where id=p_room;perform public.tt_touch(p_room);
 elsif alive=1 and(r.starting_players>1 or(r.question_index>=14 and r.phase='reveal')) then
  select id into sole from public.tt_players where room_id=p_room and left_at is null and lives>0 limit 1;
  update public.tt_rooms set phase='finished',end_reason=case when r.question_index>=15 then 'tie_break' when r.question_index>=14 then 'complete' else 'last_standing' end,winner_id=sole,paused=false,deadline=null where id=p_room;perform public.tt_touch(p_room);
 end if;
end $$;
create or replace function public.tt_grade(p_room uuid,p_void boolean default false) returns void language plpgsql security invoker set search_path=pg_catalog,public as $$
declare r public.tt_rooms;p public.tt_players;a public.tt_answers;q jsonb;result text;any_correct boolean;is_tie boolean;
begin
 select * into r from public.tt_rooms where id=p_room for update;if not found or r.phase<>'question' then return;end if;q=r.deck->r.question_index;is_tie=r.question_index>=15;
 select exists(select 1 from public.tt_answers given_answer join public.tt_players entrant on entrant.id=given_answer.player_id where given_answer.room_id=p_room and given_answer.game_no=r.game_no and given_answer.question_index=r.question_index and given_answer.given and entrant.eligible and entrant.left_at is null and exists(select 1 from jsonb_array_elements_text(q->'accepted') expected where expected=public.tt_norm(given_answer.answer))) into any_correct;
 for p in select * from public.tt_players where room_id=p_room and eligible and left_at is null for update loop
  select * into a from public.tt_answers where room_id=p_room and player_id=p.id and game_no=r.game_no and question_index=r.question_index;
  if not found then insert into public.tt_answers(room_id,player_id,game_no,question_index,answer,given,submitted_at) values(p_room,p.id,r.game_no,r.question_index,null,false,null) returning * into a;end if;
  if a.graded_at is not null then continue;end if;
  if p_void then result='void';elsif not a.given then result='timeout';elsif exists(select 1 from jsonb_array_elements_text(q->'accepted') expected where expected=public.tt_norm(a.answer)) then result='correct';else result='wrong';end if;
  update public.tt_answers set status=result,lives_before=p.lives,graded_at=clock_timestamp() where room_id=p_room and player_id=p.id and game_no=r.game_no and question_index=r.question_index;
  update public.tt_players set lives=case when result not in('wrong','timeout') then lives when not is_tie then greatest(0,lives-1) when any_correct then 0 else lives end,correct_count=correct_count+case when result='correct' then 1 else 0 end where id=p.id;
 end loop;
 update public.tt_rooms set phase='reveal',end_reason=null,winner_id=null,paused=false,remaining_ms=null,deadline=null,voided=p_void where id=p_room;
 perform public.tt_outcome(p_room);perform public.tt_touch(p_room);
end $$;
create or replace function public.tt_sweep(p_room uuid) returns void language plpgsql security invoker set search_path=pg_catalog,public as $$
declare r public.tt_rooms;
begin
 perform public.tt_reap(p_room);perform public.tt_outcome(p_room);select * into r from public.tt_rooms where id=p_room;
 if r.phase='question' and not r.paused and (r.deadline<=clock_timestamp() or not exists(select 1 from public.tt_players entrant where entrant.room_id=p_room and entrant.eligible and entrant.left_at is null and not exists(select 1 from public.tt_answers submitted where submitted.room_id=p_room and submitted.player_id=entrant.id and submitted.game_no=r.game_no and submitted.question_index=r.question_index and submitted.given))) then perform public.tt_grade(p_room,false);end if;
end $$;
create or replace function public.tt_snapshot(p_room uuid,p_self uuid) returns jsonb language plpgsql security invoker set search_path=pg_catalog,public as $$
declare r public.tt_rooms;p public.tt_players;q jsonb;a public.tt_answers;
begin
 select * into r from public.tt_rooms where id=p_room;select * into p from public.tt_players where id=p_self and room_id=p_room;
 if r.question_index>=0 then q=(r.deck->r.question_index)-'accepted';if r.phase='question' then q=q-'answer'-'explanation';end if;end if;
 select * into a from public.tt_answers where room_id=p_room and player_id=p_self and game_no=r.game_no and question_index=r.question_index;
 return jsonb_build_object('server_now',clock_timestamp(),
 'room',jsonb_build_object('id',r.id,'code',r.code,'title',r.title,'host_id',r.host_id,'phase',r.phase,'game_no',r.game_no,'question_index',r.question_index,'total',15,'tie_break',r.question_index>=15,'tie_break_round',greatest(0,r.question_index-14),'tie_break_pending',r.phase='reveal' and r.question_index>=14,'all_missed',r.question_index>=15 and r.phase='reveal' and not r.voided and not exists(select 1 from public.tt_answers final_answer where final_answer.room_id=p_room and final_answer.game_no=r.game_no and final_answer.question_index=r.question_index and final_answer.status='correct'),'seconds',r.seconds,'deadline',r.deadline,'paused',r.paused,'remaining_ms',r.remaining_ms,'voided',r.voided,'end_reason',r.end_reason,'notice',r.notice,'revision',(select revision from public.tt_room_signals where room_id=p_room)),
 'question',q,'self',jsonb_build_object('id',p.id,'name',p.name,'lives',p.lives,'correct',p.correct_count,'is_host',p.id=r.host_id,'eligible',p.eligible,'answer',a.answer,'answered',coalesce(a.given,false),'status',case when r.phase<>'question' then a.status else null end),
 'players',(select coalesce(jsonb_agg(jsonb_build_object('id',x.id,'name',x.name,'lives',x.lives,'correct',x.correct_count,'is_host',x.id=r.host_id,'eligible',x.eligible,'answered',exists(select 1 from public.tt_answers y where y.room_id=p_room and y.player_id=x.id and y.game_no=r.game_no and y.question_index=r.question_index and y.given),'status',case when r.phase<>'question' then(select y.status from public.tt_answers y where y.room_id=p_room and y.player_id=x.id and y.game_no=r.game_no and y.question_index=r.question_index) else null end) order by x.correct_count desc,x.lives desc,x.joined_at,x.id),'[]') from public.tt_players x where x.room_id=p_room and x.left_at is null),
 'winners',(select coalesce(jsonb_agg(jsonb_build_object('id',x.id,'name',x.name,'correct',x.correct_count,'lives',x.lives) order by x.joined_at,x.id),'[]') from public.tt_players x where x.room_id=p_room and x.id=r.winner_id and r.phase='finished'));
end $$;
create or replace function public.tt_gate(p_key text,p_seconds integer,p_limit integer) returns boolean language plpgsql security invoker set search_path=pg_catalog,public as $$
declare count integer;
begin insert into public.tt_rate_limits(key,bucket) values(p_key,floor(extract(epoch from clock_timestamp())/p_seconds)::bigint) on conflict(key,bucket) do update set hits=tt_rate_limits.hits+1 returning hits into count;return count<=p_limit;end $$;

create or replace function public.tt_command(p_action text,p_player uuid,p_token text,p_payload jsonb) returns jsonb language plpgsql security invoker set search_path=pg_catalog,public as $$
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
  if r.question_index>=14 then
   if jsonb_typeof(p_payload->'tie_question') is distinct from 'object' or p_payload->'tie_question'->>'kind' is distinct from 'choice' or jsonb_typeof(p_payload->'tie_question'->'accepted') is distinct from 'array' or jsonb_array_length(p_payload->'tie_question'->'accepted')<>1 then return jsonb_build_object('error','tie_question_required');end if;
   update public.tt_rooms set deck=deck||jsonb_build_array((p_payload->'tie_question')||jsonb_build_object('stage',r.question_index+2)) where id=r.id;
  end if;
  update public.tt_rooms set phase='question',question_index=question_index+1,starting_players=case when p_action='start' then(select count(*) from public.tt_players entrants where entrants.room_id=r.id and entrants.left_at is null and entrants.lives>0) else starting_players end,deadline=clock_timestamp()+make_interval(secs=>r.seconds),paused=false,remaining_ms=null,voided=false,notice=null,end_reason=null,winner_id=null where id=r.id;
  update public.tt_players set eligible=lives>0 where room_id=r.id and left_at is null;
 elsif p_action='restart' then
  if jsonb_typeof(p_payload->'deck') is distinct from 'array' or jsonb_array_length(p_payload->'deck')<>15 then return jsonb_build_object('error','invalid_deck');end if;
  update public.tt_rooms set phase='lobby',game_no=game_no+1,question_index=-1,starting_players=0,winner_id=null,deck=p_payload->'deck',deadline=null,paused=false,remaining_ms=null,voided=false,end_reason=null,notice=null where id=r.id;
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
   update public.tt_players x set lives=case when refunded.status in('wrong','timeout') then least(2,greatest(x.lives,coalesce(refunded.lives_before,x.lives+1))) else x.lives end,correct_count=greatest(0,x.correct_count-case when refunded.status='correct' then 1 else 0 end) from public.tt_answers refunded where refunded.room_id=r.id and refunded.player_id=x.id and refunded.game_no=r.game_no and refunded.question_index=r.question_index;
   update public.tt_answers set status='void' where room_id=r.id and game_no=r.game_no and question_index=r.question_index;
   update public.tt_rooms set voided=true,phase='reveal',end_reason=null,winner_id=null where id=r.id;perform public.tt_outcome(r.id);
  end if;
 elsif p_action='lives' then
  if r.phase='lobby' then return jsonb_build_object('error','wrong_phase');end if;new_lives=(p_payload->>'lives')::integer;
  if new_lives not between 0 and 2 then return jsonb_build_object('error','bad_request');end if;
  select * into target from public.tt_players where id=(p_payload->>'target_id')::uuid and room_id=r.id and left_at is null;if not found then return jsonb_build_object('error','player_missing');end if;
  update public.tt_players set lives=new_lives,eligible=case when r.phase='question' then new_lives>0 else eligible end where id=target.id;
  update public.tt_rooms set notice=jsonb_build_object('action','lives','name',target.name,'lives',new_lives),phase=case when r.phase='finished' and r.end_reason<>'ended' then 'reveal' else phase end,end_reason=case when r.end_reason='ended' then 'ended' else null end,winner_id=null where id=r.id;perform public.tt_sweep(r.id);
 elsif p_action='remove' then
  select * into target from public.tt_players where id=(p_payload->>'target_id')::uuid and room_id=r.id and left_at is null;if not found then return jsonb_build_object('error','player_missing');end if;if target.id=p.id then return jsonb_build_object('error','use_leave');end if;
  update public.tt_players set left_at=clock_timestamp(),eligible=false where id=target.id;update public.tt_rooms set notice=jsonb_build_object('action','removed','name',target.name) where id=r.id;perform public.tt_sweep(r.id);
 elsif p_action='end' then
  if r.phase='question' then perform public.tt_grade(r.id,true);end if;update public.tt_rooms set phase='finished',end_reason='ended',winner_id=null,paused=false,deadline=null where id=r.id;
 else return jsonb_build_object('error','bad_request');end if;
 perform public.tt_touch(r.id);return public.tt_snapshot(r.id,p.id);
end $$;
revoke all on function public.tt_norm(text),public.tt_touch(uuid),public.tt_reap(uuid),public.tt_outcome(uuid),public.tt_grade(uuid,boolean),public.tt_sweep(uuid),public.tt_snapshot(uuid,uuid),public.tt_gate(text,integer,integer),public.tt_command(text,uuid,text,jsonb) from public,anon,authenticated;
grant execute on function public.tt_norm(text),public.tt_touch(uuid),public.tt_reap(uuid),public.tt_outcome(uuid),public.tt_grade(uuid,boolean),public.tt_sweep(uuid),public.tt_snapshot(uuid,uuid),public.tt_gate(text,integer,integer),public.tt_command(text,uuid,text,jsonb) to service_role;
do $$ begin if exists(select 1 from pg_publication where pubname='supabase_realtime') and not exists(select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename='tt_room_signals') then alter publication supabase_realtime add table public.tt_room_signals;end if;end $$;
notify pgrst,'reload schema';
