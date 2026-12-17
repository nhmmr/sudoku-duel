-- Sudoku-duel: man kan skjule gamle dueller fra sin liste.
-- Kør i Supabase > SQL Editor. Kan køres flere gange.
alter table public.players add column if not exists hidden text[] not null default '{}';
