-- Sudoku-duel: tabeller og adgangsregler. Kør hele scriptet i Supabase > SQL Editor.

create table if not exists public.players (
  id uuid primary key references auth.users(id) on delete cascade,
  nick text not null check (char_length(nick) between 1 and 20),
  code text not null unique,
  friends uuid[] not null default '{}',
  removed uuid[] not null default '{}',
  created_at timestamptz not null default now()
);

create table if not exists public.links (
  from_id uuid not null references public.players(id) on delete cascade,
  to_id uuid not null references public.players(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (from_id, to_id)
);

create table if not exists public.duels (
  id text primary key check (id ~ '^[a-z0-9]{8}$'),
  puzzle text not null check (char_length(puzzle) = 81),
  solution text not null check (char_length(solution) = 81),
  diff text not null check (diff in ('let','mellem','svaer','ekspert')),
  created_by uuid not null references public.players(id) on delete cascade,
  created_at bigint not null,
  members uuid[] not null
);
create index if not exists duels_members_idx on public.duels using gin (members);

create table if not exists public.results (
  duel text not null references public.duels(id) on delete cascade,
  uid uuid not null references public.players(id) on delete cascade,
  ms integer not null check (ms > 0),
  diff text not null,
  created_at bigint not null,
  day text not null,
  size integer not null,
  primary key (duel, uid)
);
create index if not exists results_uid_idx on public.results (uid);

alter table public.players enable row level security;
alter table public.links   enable row level security;
alter table public.duels   enable row level security;
alter table public.results enable row level security;

-- players: alle loggede ind kan læse (til vennekoder og navne), kun man selv kan oprette/ændre sin egen
drop policy if exists players_read on public.players;
create policy players_read on public.players for select to authenticated using (true);
drop policy if exists players_insert on public.players;
create policy players_insert on public.players for insert to authenticated with check (id = auth.uid());
drop policy if exists players_update on public.players;
create policy players_update on public.players for update to authenticated using (id = auth.uid()) with check (id = auth.uid());

-- links: man ser links til og fra sig selv, og opretter/sletter kun sine egne
drop policy if exists links_read on public.links;
create policy links_read on public.links for select to authenticated using (from_id = auth.uid() or to_id = auth.uid());
drop policy if exists links_insert on public.links;
create policy links_insert on public.links for insert to authenticated with check (from_id = auth.uid());
drop policy if exists links_delete on public.links;
create policy links_delete on public.links for delete to authenticated using (from_id = auth.uid());

-- duels: alle loggede ind kan læse (så en kode/et link kan åbnes), man opretter kun dueller man selv er med i
drop policy if exists duels_read on public.duels;
create policy duels_read on public.duels for select to authenticated using (true);
drop policy if exists duels_insert on public.duels;
create policy duels_insert on public.duels for insert to authenticated
  with check (created_by = auth.uid() and auth.uid() = any(members));

-- results: alle loggede ind kan læse, man gemmer kun sin egen tid i en duel man er med i
drop policy if exists results_read on public.results;
create policy results_read on public.results for select to authenticated using (true);
drop policy if exists results_insert on public.results;
create policy results_insert on public.results for insert to authenticated
  with check (uid = auth.uid() and exists (select 1 from public.duels d where d.id = duel and auth.uid() = any(d.members)));

-- at deltage i en duel: tilføjer kun én selv til members
create or replace function public.join_duel(duel_id text) returns void
language sql security definer set search_path = public as $$
  update public.duels set members = array_append(members, auth.uid())
  where id = duel_id and auth.uid() is not null and not (auth.uid() = any(members));
$$;
revoke all on function public.join_duel(text) from public, anon;
grant execute on function public.join_duel(text) to authenticated;

-- diagnose: hvem ser databasen mig som?
create or replace function public.whoami() returns json
language sql stable as $$ select json_build_object('role', auth.role(), 'uid', auth.uid()) $$;
grant execute on function public.whoami() to anon, authenticated;
-- Sudoku-duel: tilføjer varianter (Mini 4x4, Mini 6x6, Diagonal, Puslespil).
-- Kør hele scriptet i Supabase > SQL Editor. Kan køres flere gange.

alter table public.duels drop constraint if exists duels_puzzle_check;
alter table public.duels drop constraint if exists duels_solution_check;
alter table public.duels drop constraint if exists duels_size_check;
alter table public.duels add constraint duels_size_check
  check (char_length(puzzle) in (16, 36, 81) and char_length(solution) = char_length(puzzle));

alter table public.duels add column if not exists variant text not null default 'klassisk';
alter table public.duels drop constraint if exists duels_variant_check;
alter table public.duels add constraint duels_variant_check
  check (variant in ('klassisk','mini4','mini6','diagonal','puslespil'));
alter table public.duels add column if not exists layout text;

alter table public.results add column if not exists variant text not null default 'klassisk';
-- Sudoku-duel: man kan afvise en udfordring eller slette et spil, man ikke har gjort færdigt.
-- Kør i Supabase > SQL Editor. Kan køres flere gange.
create or replace function public.leave_duel(duel_id text) returns void
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then raise exception 'Ikke logget ind'; end if;
  if exists (select 1 from public.results r where r.duel = duel_id and r.uid = auth.uid()) then
    raise exception 'Du har allerede løst denne duel';
  end if;
  update public.duels set members = array_remove(members, auth.uid())
    where id = duel_id and auth.uid() = any(members);
  delete from public.duels where id = duel_id and cardinality(members) = 0;
end $$;
revoke all on function public.leave_duel(text) from public, anon;
grant execute on function public.leave_duel(text) to authenticated;
-- Sudoku-duel: udfordr venner ind i en eksisterende duel (samme bræt).
-- Kør i Supabase > SQL Editor. Kan køres flere gange.
create or replace function public.invite_to_duel(duel_id text, uids uuid[]) returns void
language plpgsql security definer set search_path = public as $$
declare my_friends uuid[];
begin
  if auth.uid() is null then raise exception 'Ikke logget ind'; end if;
  if not exists (select 1 from public.duels d where d.id = duel_id and auth.uid() = any(d.members)) then
    raise exception 'Du er ikke med i denne duel';
  end if;
  select friends into my_friends from public.players where id = auth.uid();
  if not (uids <@ coalesce(my_friends, '{}')) then raise exception 'Du kan kun udfordre dine venner'; end if;
  update public.duels d
     set members = (select array_agg(distinct m) from unnest(d.members || uids) as m)
   where d.id = duel_id;
end $$;
revoke all on function public.invite_to_duel(text, uuid[]) from public, anon;
grant execute on function public.invite_to_duel(text, uuid[]) to authenticated;
-- Sudoku-duel: man kan skjule gamle dueller fra sin liste.
-- Kør i Supabase > SQL Editor. Kan køres flere gange.
alter table public.players add column if not exists hidden text[] not null default '{}';
