# CHR-061: Chrome cleanup: test-only entry points, stale docstrings and undocumented style slots

Found while writing SPEC-010 (CHR-039), by reading the code and the docs. Nothing here
changes what is drawn.

1. **Two entry points that only tests use.** `desired-chrome` (`src/model/chrome.lisp`)
   and `wm-desired-chrome` (`src/wm/wm.lisp`) have no caller in `src`. `render` goes
   through `tier-chrome` and `chrome-parts`. `desired-chrome` also takes no `:split`, so
   it cannot draw a pending split. Either have `render` use them, or move them to
   `t/fixtures/` (STD-003). The header of `src/wm/chrome.lisp` names `desired-chrome` too.
2. **Stale docstrings.**
   - `make-style` names `LAYOUT-GLYPHS`, `GLYPH-SIZE` and `BAR-GLYPH`; they are
     `layout-icons`, `icon-size` and `bar-icon`. It does not say an icon may be drawn.
   - `chrome-item` lists an origin `(:window window dx dy)`. The applier accepts only
     `:window-below` and `:screen` (DEC-242 removed the other).
3. **Style slots missing from the user docs.** The table "What you can set" in
   `docs/configuration.md` leaves out `:title-bars`, `:bar-focused`, `:bar-active`,
   `:pad-dim`, `:float-offset`, `:float-margin`, `:float-shadow`, `:strip-centre`,
   `:strip-centre-fitting`, `:title-badge`, `:layout-icons`, `:icon-size` and `:pinned`.
   Some are mentioned elsewhere in the docs, but not described as slots.
4. **The slots are listed five times in `style.lisp`**: the constructor's arguments, the
   structure, `make-style`'s arguments and body, and `style-with`. A new slot must be added
   to each. One table of slot, default and check could give all five. Optional; it is a
   design change, so agree a sketch first.

When done, remove the entry from SPEC-010 § Concerns.

## Outcome (2026-12-26)

All four parts are done, as sketched and agreed.

1. `desired-chrome` moved to `t/fixtures/chrome.lisp` and takes `:split`.
   `wm-desired-chrome` is gone; the fixtures `tier-chromes-of` and `desired-chrome-of`
   call `tier-chrome` with `shown-focus`, as `render` does. (`tier-chromes-of` used
   `keyboard-focus`.)
2. The docstrings of `chrome-item`, `make-style` and `tier-chrome` say what the code does.
3. `docs/configuration.md` describes all 35 slots. The test
   `the-user-docs-describe-every-style-slot-once` compares its table with `+style-slots+`.
4. `define-style` in `src/model/style.lisp` is the one table: slot, default, check,
   meaning. Every check now takes the slot and the value.

Checked: unit tests, integration, `just perturb`, and lint from an empty cache.
