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
