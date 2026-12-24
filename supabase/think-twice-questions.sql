-- Additive upgrade: preserve all active rooms, players, answers, decks and other games.
alter table public.tt_rooms add column if not exists question_history jsonb not null default '[]' check(jsonb_typeof(question_history)='array');
alter table public.tt_rooms add column if not exists question_bank jsonb;
-- Private question history contains identifiers only, never client-supplied answers.
create or replace function public.tt_merge_questions(p_a jsonb,p_b jsonb) returns jsonb language sql immutable security invoker set search_path=pg_catalog,public as $$
 select coalesce(jsonb_agg(id order by id),'[]'::jsonb) from(select distinct value as id from jsonb_array_elements_text((case when jsonb_typeof(p_a)='array' then p_a else '[]'::jsonb end)||(case when jsonb_typeof(p_b)='array' then p_b else '[]'::jsonb end)) where value ~ '^[a-z0-9-]{1,64}$') ids
$$;
create or replace function public.tt_pick_deck(p_pool jsonb,p_seen jsonb) returns jsonb language plpgsql immutable security invoker set search_path=pg_catalog,public as $$
declare chosen jsonb;result jsonb default '[]';i integer;
begin
 if jsonb_typeof(p_pool) is distinct from 'array' or jsonb_array_length(p_pool)<>15 then return null;end if;
 for i in 0..14 loop
  if jsonb_typeof(p_pool->i) is distinct from 'array' then return null;end if;
  select candidate.value into chosen from jsonb_array_elements(p_pool->i) with ordinality candidate(value,position) where jsonb_typeof(candidate.value)='object' and candidate.value->>'kind'='choice' and candidate.value->>'id' is not null and not(coalesce(p_seen,'[]') ? (candidate.value->>'id')) order by candidate.position limit 1;
  if chosen is null then return null;end if;result=result||jsonb_build_array(chosen);
 end loop;return result;
end $$;
-- Recover identifiers for questions already shown in each room's current game.
update public.tt_rooms r set question_history=public.tt_merge_questions(r.question_history,(select coalesce(jsonb_agg(case when q->>'id' like 'tie-%' and array_length(string_to_array(q->>'id','-'),1)=case split_part(q->>'id','-',2) when '3' then 11 when '0' then 7 when '2' then 7 else 6 end then regexp_replace(q->>'id','(-[0-9]+){3}$','') else q->>'id' end),'[]') from jsonb_array_elements(r.deck) with ordinality shown(q,n) where n<=r.question_index+1));
create or replace function public.tt_command(p_action text,p_player uuid,p_token text,p_payload jsonb) returns jsonb language plpgsql security invoker set search_path=pg_catalog,public as $$
declare r public.tt_rooms;p public.tt_players;a public.tt_answers;target public.tt_players;v_name text;new_lives integer;seen jsonb;pool jsonb;fresh jsonb;tie jsonb;
begin
 if p_action in('create','join') then
  v_name=p_payload->>'name';if v_name is null or char_length(v_name) not between 2 and 24 or v_name<>btrim(v_name) or v_name ~ '[[:cntrl:]]' or coalesce(p_token,'') !~ '^[a-f0-9]{64}$' then return jsonb_build_object('error','invalid_name');end if;
  if p_action='create' then
   if jsonb_typeof(p_payload->'deck') is distinct from 'array' or jsonb_array_length(p_payload->'deck')<>15 or exists(select 1 from jsonb_array_elements(p_payload->'deck') q where jsonb_typeof(q->'accepted') is distinct from 'array' or jsonb_array_length(q->'accepted')<1) then return jsonb_build_object('error','invalid_deck');end if;
   if coalesce(p_payload->>'code','') !~ '^[A-Z0-9]{6}$' or char_length(coalesce(p_payload->>'title','')) not between 1 and 60 or (p_payload->>'seconds')::integer not between 15 and 120 then return jsonb_build_object('error','bad_request');end if;
   if exists(select 1 from public.tt_rooms where code=p_payload->>'code') then return jsonb_build_object('error','code_collision');end if;
   seen=public.tt_merge_questions('[]',p_payload->'seen_questions');pool=p_payload->'question_pool';fresh=p_payload->'deck';
   if pool is not null then fresh=public.tt_pick_deck(pool,seen);if fresh is null then return jsonb_build_object('error','question_bank_exhausted');end if;end if;
   perform public.tt_cleanup();
   begin insert into public.tt_rooms(code,title,deck,seconds,question_history,question_bank) values(p_payload->>'code',p_payload->>'title',fresh,(p_payload->>'seconds')::integer,seen,pool) returning * into r;exception when unique_violation then return jsonb_build_object('error','code_collision');end;
  else
   select * into r from public.tt_rooms where code=p_payload->>'code' for update;if not found then return jsonb_build_object('error','invalid_code');end if;
   perform public.tt_sweep(r.id);select * into r from public.tt_rooms where id=r.id;
   if r.phase='closed' then return jsonb_build_object('error','invalid_code');end if;
   if r.phase<>'lobby' then return jsonb_build_object('error','game_started');end if;
   if exists(select 1 from public.tt_players where room_id=r.id and left_at is null and lower(name)=lower(v_name)) then return jsonb_build_object('error','name_taken');end if;
   if (select count(*) from public.tt_players where room_id=r.id and left_at is null)>=60 then return jsonb_build_object('error','room_full');end if;
   seen=public.tt_merge_questions(r.question_history,p_payload->'seen_questions');pool=coalesce(p_payload->'question_pool',r.question_bank);
   if pool is not null then fresh=public.tt_pick_deck(pool,seen);if fresh is null then return jsonb_build_object('error','question_bank_exhausted');end if;update public.tt_rooms set deck=fresh,question_bank=pool,question_history=seen where id=r.id;end if;
  end if;
  insert into public.tt_players(room_id,token_hash,name,avatar_style,avatar_image,avatar_version) values(r.id,p_token,v_name,coalesce(p_payload->'avatar_style','{"preset":0,"colour":0}'::jsonb),p_payload->>'avatar_image',case when p_payload->>'avatar_image' is not null then gen_random_uuid() else null end) returning * into p;
  if p_action='create' then update public.tt_rooms set host_id=p.id where id=r.id;insert into public.tt_room_signals(room_id) values(r.id);else perform public.tt_touch(r.id);end if;
  return public.tt_snapshot(r.id,p.id);
 end if;
 select * into p from public.tt_players where id=p_player and token_hash=p_token;if not found then return jsonb_build_object('error','invalid_session');end if;
 select * into r from public.tt_rooms where id=p.room_id for update;perform public.tt_sweep(r.id);select * into r from public.tt_rooms where id=r.id;select * into p from public.tt_players where id=p.id;
 if r.phase='closed' then return jsonb_build_object('closed',true);end if;if p.left_at is not null then return jsonb_build_object('error','session_expired');end if;
 update public.tt_players set last_seen=clock_timestamp() where id=p.id;
 if p_action='avatars' then
  if jsonb_typeof(p_payload->'player_ids') is distinct from 'array' or jsonb_array_length(p_payload->'player_ids')>12 then return jsonb_build_object('error','bad_request');end if;
  return jsonb_build_object('images',(select coalesce(jsonb_agg(jsonb_build_object('id',portrait.id,'version',portrait.avatar_version,'image',portrait.avatar_image)),'[]') from public.tt_players portrait where portrait.room_id=r.id and(portrait.left_at is null or portrait.id=r.winner_id) and portrait.avatar_image is not null and portrait.id::text in(select jsonb_array_elements_text(p_payload->'player_ids'))));
 end if;
 if p_action='profile' then
  update public.tt_players set avatar_style=coalesce(p_payload->'avatar_style','{"preset":0,"colour":0}'::jsonb),avatar_image=p_payload->>'avatar_image',avatar_version=case when p_payload->>'avatar_image' is not null then gen_random_uuid() else null end where id=p.id;
  perform public.tt_touch(r.id);return public.tt_snapshot(r.id,p.id);
 end if;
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
   if jsonb_typeof(p_payload->'tie_pool')='array' then
    select candidate.value into tie from jsonb_array_elements(p_payload->'tie_pool') with ordinality candidate(value,position) where candidate.value->>'kind'='choice' and candidate.value->>'id' is not null and not(r.question_history ? (candidate.value->>'id')) order by candidate.position limit 1;
    if tie is null then return jsonb_build_object('error','tie_bank_exhausted');end if;
   else tie=p_payload->'tie_question';end if;
   if jsonb_typeof(tie) is distinct from 'object' or tie->>'kind' is distinct from 'choice' or jsonb_typeof(tie->'accepted') is distinct from 'array' or jsonb_array_length(tie->'accepted')<>1 then return jsonb_build_object('error','tie_question_required');end if;
   if r.question_history ? (tie->>'id') then return jsonb_build_object('error','question_repeat');end if;
   update public.tt_rooms set deck=deck||jsonb_build_array(tie||jsonb_build_object('stage',r.question_index+2)) where id=r.id;
  elsif r.question_bank is not null and r.question_history ? (r.deck->(r.question_index+1)->>'id') then return jsonb_build_object('error','question_repeat');end if;
  update public.tt_rooms set phase='question',question_index=question_index+1,starting_players=case when p_action='start' then(select count(*) from public.tt_players entrants where entrants.room_id=r.id and entrants.left_at is null and entrants.lives>0) else starting_players end,deadline=clock_timestamp()+make_interval(secs=>r.seconds),paused=false,remaining_ms=null,voided=false,notice=null,end_reason=null,winner_id=null where id=r.id;
  update public.tt_rooms set question_history=public.tt_merge_questions(question_history,jsonb_build_array(deck->question_index->>'id')) where id=r.id;
  update public.tt_players set eligible=lives>0 where room_id=r.id and left_at is null;
 elsif p_action='restart' then
  if jsonb_typeof(p_payload->'deck') is distinct from 'array' or jsonb_array_length(p_payload->'deck')<>15 then return jsonb_build_object('error','invalid_deck');end if;
  seen=public.tt_merge_questions(r.question_history,p_payload->'seen_questions');pool=coalesce(p_payload->'question_pool',r.question_bank);fresh=p_payload->'deck';
  if pool is not null then fresh=public.tt_pick_deck(pool,seen);if fresh is null then return jsonb_build_object('error','question_bank_exhausted');end if;end if;
  update public.tt_rooms set phase='lobby',game_no=game_no+1,question_index=-1,starting_players=0,winner_id=null,deck=fresh,question_bank=pool,question_history=seen,deadline=null,paused=false,remaining_ms=null,voided=false,end_reason=null,notice=null where id=r.id;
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
revoke all on function public.tt_merge_questions(jsonb,jsonb),public.tt_pick_deck(jsonb,jsonb) from public,anon,authenticated;
grant execute on function public.tt_merge_questions(jsonb,jsonb),public.tt_pick_deck(jsonb,jsonb) to service_role;
update public.tt_room_signals set revision=revision+1,updated_at=clock_timestamp();
