-- Any tyre order: preserve every existing result and the original v3 run issuer.
alter table public.pitstop_ranked_results drop constraint pitstop_ranked_results_ruleset_check;
alter table public.pitstop_ranked_results add constraint pitstop_ranked_results_ruleset_check check(ruleset in ('pitstop-v3','pitstop-v4'));
create function public.pitstop_ranked_begin_any_order(p_name text,p_device_hash text,p_token_hash text,p_order integer[],p_arrival_ms integer) returns jsonb
language plpgsql security invoker set search_path=pg_catalog,public as $$
declare a public.pitstop_ranked_attempts;
begin
 if array_length(p_order,1) is distinct from 4 or (select array_agg(x order by x) from unnest(p_order) x) is distinct from array[0,1,2,3] or p_arrival_ms not between 2000 and 5000 then raise exception 'Invalid challenge';end if;
 perform pg_advisory_xact_lock(hashtextextended(p_device_hash,0));
 if exists(select 1 from public.pitstop_ranked_attempts where device_hash=p_device_hash and started_at>clock_timestamp()-interval '2 seconds') or (select count(*) from public.pitstop_ranked_attempts where device_hash=p_device_hash and started_at>clock_timestamp()-interval '1 minute')>=12 then raise exception 'Please wait before starting another checked run' using errcode='P0001';end if;
 delete from public.pitstop_ranked_attempts where expires_at<clock_timestamp()-interval '1 day';
 update public.pitstop_ranked_attempts set ended_at=clock_timestamp() where device_hash=p_device_hash and ended_at is null;
 insert into public.pitstop_ranked_attempts(player_name,device_hash,token_hash,challenge)
 values(p_name,p_device_hash,p_token_hash,jsonb_build_object('ruleset','pitstop-v4','order',p_order,'arrival_ms',p_arrival_ms)) returning * into a;
 return jsonb_build_object('id',a.id,'challenge',a.challenge,'expires_at',a.expires_at);
end $$;
create or replace function public.pitstop_ranked_finish(p_id uuid,p_token_hash text,p_trace_hash text,p_raw_ms integer,p_early_count integer,p_duration_ms integer) returns jsonb
language plpgsql security invoker set search_path=pg_catalog,public as $$
declare a public.pitstop_ranked_attempts;r public.pitstop_ranked_results;elapsed_ms numeric;
begin
 select * into a from public.pitstop_ranked_attempts where id=p_id and token_hash=p_token_hash for update;
 if not found or a.expires_at<clock_timestamp() then raise exception 'Run expired or invalid';end if;
 if a.ended_at is not null then
  if a.trace_hash is distinct from p_trace_hash then raise exception 'This run was already used';end if;
  select * into r from public.pitstop_ranked_results where id=p_id;
  if not found then raise exception 'Run no longer active';end if;
  return to_jsonb(r);
 end if;
 if p_trace_hash !~ '^[a-f0-9]{64}$' or p_duration_ms is distinct from ((a.challenge->>'arrival_ms')::integer+p_raw_ms) then raise exception 'Invalid timing';end if;
 elapsed_ms=extract(epoch from (clock_timestamp()-a.started_at))*1000;
 if p_duration_ms>elapsed_ms+500 or elapsed_ms>p_duration_ms+60000 then raise exception 'Run timing could not be checked';end if;
 insert into public.pitstop_ranked_results(id,player_name,ruleset,raw_ms,early_count) values(a.id,a.player_name,a.challenge->>'ruleset',p_raw_ms,p_early_count) returning * into r;
 update public.pitstop_ranked_attempts set ended_at=clock_timestamp(),trace_hash=p_trace_hash where id=a.id;
 return to_jsonb(r);
end $$;
revoke all on function public.pitstop_ranked_begin_any_order(text,text,text,integer[],integer) from public,anon,authenticated;
grant execute on function public.pitstop_ranked_begin_any_order(text,text,text,integer[],integer) to service_role;
notify pgrst,'reload schema';
