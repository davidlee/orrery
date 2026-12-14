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

1. The current pad (as its context id, or none) and the shown flag as saved
   state: a format bump (DEC-194; a mismatch starts fresh, once).
2. Restore repairs rather than refuses (DEC-262): an id that names no restored
   `:pad` comes back as no pad, hidden, with a note.
3. Focus restored onto a shown pad's window behaves as after a summon
   (DEC-283), or the design says why not.

## Non-Goals

- Per-tier visibility flags for own floats and the pin (IMP-127).
- Where the slot lives with several outputs (IMP-004).

## Summary

Done when a shown pad and a hidden current pad each come back as they were
after a restart, a dangling saved pad repairs to hidden with a note, and the
suites, lint and the default-perturbation run (POL-002) are green.

## Follow-Ups
