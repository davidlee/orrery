# Persist the shown pad: the pad slot and its flag survive a restart

## User Impact

After a restart, the pad that was shown is shown again, and the pad that was
current but hidden is current again. Before this slice, pads and their windows
survive a restart (SL-030) but nothing is shown.

## Context

Cut from SL-030 on 2026-12-14 (user: no in-slice design for the save half).
SL-030 keeps every `:pad` context through save and restore; it does not save
which pad is current (`wm-current-pad`) or whether it is shown
(`wm-pad-shown-p`). See SL-030's DEC-279, DEC-282 and its notes, inq-9.

## Scope & Objectives

1. The current pad (as its context id, or none), the shown flag, and whether the
   primary seat's keyboard was in it, as saved state: one
   required body key, `:pad`, and format 4 (DEC-290). A format-3 file starts
   fresh, once (DEC-194).
2. A malformed `:pad` refuses the file. An id that names no restored `:pad`
   comes back as no pad, hidden, with a note (DEC-291, DEC-262).
3. Restore writes the slot and the flag directly; a hidden current pad comes
   back current and hidden (DEC-295).
4. The primary seat's keyboard returns to the shown pad when it was there, on
   that pad's most recent window that came back; else the base (DEC-296). The
   saved focus history keeps its order. It is not a summon (DEC-283): a restart
   puts the keyboard back where it was.

## Non-Goals

- Per-tier visibility flags for own floats and the pin (IMP-127).
- Where the slot lives with several outputs (IMP-004).
- Keyboard focus on the pinned context after a restart (DEC-261 stands).
- Migrating a format-3 file in `src`; the live file is CHR-041.

## Summary

Done when a shown pad and a hidden current pad each come back as they were
after a restart, the keyboard returns to the pad when it was there, a dangling
saved pad repairs to hidden with a note, and the suites, lint and the
default-perturbation run (POL-002) are green.

## Follow-Ups
