# IMP-144: A second seat's focus: the layout and the switcher serve it as they serve the primary seat

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Raised 2026-12-12 from SL-029's design review (RV-122, F-1 and F-3). The user
agreed to limit SL-029 to the primary seat and file the rest here.

A seat is one user's keyboard and pointer. Focus is kept per seat, but the layout
follows the primary seat only (DEC-008), so a second seat meets two gaps, with or
without pinned windows:

- **Hidden focus.** Its keyboard can be on a window the layout hides: a tab behind
  the open one, or one under a maximised window.
- **Missing candidates.** The switcher and `focus-last` list the windows a seat
  remembers. An arriving window is remembered by the commanding seat only, and
  restore gives the saved history to the primary seat only.
