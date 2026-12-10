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
