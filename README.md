# Sudoku-duel

Udfordr dine venner på præcis det samme Sudoku-bræt. Alle spiller når det passer dem, hurtigste tid vinder.

- 4 sværhedsgrader (Let, Mellem, Svær, Ekspert), unikke løsninger
- Login med e-mail og adgangskode (Supabase Auth), vennekoder, dueller 1-mod-1 eller i grupper
- Blyantsnoter, visk ud, fortryd, pause
- Rangliste, statistik, streaks og badges, revanche-knap, invitationslink

## Opsætning

1. Opret et gratis projekt på [supabase.com](https://supabase.com).
2. Kør `supabase.sql` i **SQL Editor**.
3. Under **Authentication > URL Configuration**: sæt *Site URL* til `https://nhmmr.github.io/sudoku-duel/` og tilføj samme adresse under *Redirect URLs*.
4. Indsæt projektets URL og anon/public key i `config.js`.
5. Appen hostes med GitHub Pages fra `main`-grenen.

Alt kører i browseren; der er ingen server ud over Supabase.
