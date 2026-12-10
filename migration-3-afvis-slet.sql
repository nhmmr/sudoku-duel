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
