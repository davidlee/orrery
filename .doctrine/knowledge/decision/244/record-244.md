SL-025 was scoped on three meanings of `current-cell`: what is shown, what a command acts on, and the sequence. The 2026-12-10 research round found the sequence meaning has no cell-taking site at all — that code asks `current-context` (23 uses) and takes `context-cell` where it needs a cell. Two names therefore suffice, and RFC-003 §2.1 had already fixed the first of them.

`showing-cell (window)` — the cell that holds WINDOW as shown: the sites that resolve a window they are about to act on.

`presented-cell` — the cell the coming pass presents: the sites that read the cell itself.

Which site takes which name is SL-025's design, in its site-by-site table. The file a site sits in decides nothing.

`current-cell` is retired everywhere: `src/`, `t/` (286 occurrences, a mechanical rename) and the user's config (`~/.config/orrery/init.lisp:29`). No alias survives.

`presented-cell`'s body stays `(context-cell (current-context wm))` until a second context can be shown; its docstring must say so rather than claim more than the body does.

## Note, 2026-12-10 (SL-025 design review, RV-115)

The body first assigned the two names to whole files — the 21 sites in `src/commands/commands.lisp`, and the 10 pass and pointer sites in `src/wm/wm.lisp`, `src/wm/seat.lisp` and `src/wm/drag.lisp`. SL-025's design splits by site instead, and the two cannot both stand. Amended on the user's assent: the site table is authoritative.