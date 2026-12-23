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

