-- Room codes grant read-only TV access, with no participant row or administrative token.
create or replace function public.tt_watch(p_code text,p_ids jsonb default '[]') returns jsonb language plpgsql security invoker set search_path=pg_catalog,public as $$
declare r public.tt_rooms;s jsonb;
begin
 select * into r from public.tt_rooms where code=p_code;
 if not found or r.expires_at<=clock_timestamp() or r.phase='closed' then return jsonb_build_object('error','invalid_code');end if;
 if jsonb_typeof(p_ids) is distinct from 'array' or jsonb_array_length(p_ids)>12 then return jsonb_build_object('error','bad_request');end if;
 perform public.tt_sweep(r.id);select * into r from public.tt_rooms where id=r.id;
 if r.phase='closed' then return jsonb_build_object('closed',true);end if;
 s=public.tt_snapshot(r.id,null)-'self';
 return s||jsonb_build_object('images',(select coalesce(jsonb_agg(jsonb_build_object('version',p.avatar_version,'image',p.avatar_image)),'[]') from public.tt_players p where p.room_id=r.id and(p.left_at is null or p.id=r.winner_id) and p.avatar_image is not null and p.id::text in(select jsonb_array_elements_text(p_ids))));
end $$;
revoke all on function public.tt_watch(text,jsonb) from public,anon,authenticated;
grant execute on function public.tt_watch(text,jsonb) to service_role;
