# REV REV-037 — reconcile SL-032

Revision — a pending revise-intent against authored governance/spec
truth. The structured `[[change]]` payload lives in the sister `revision-NNN.toml`;
this prose companion carries the rationale and the free-text before/after excerpts
for prose-body section edits.

## Rationale

SL-032 saves the current pad, whether it is shown, and whether the primary seat's
keyboard was in it, in restart-state format 4. The specs and requirements still
described format 3 and a restore that clears the pad. The user approved every row on
2026-12-15, with the one addition marked below.

## Reconcile narrative

- [RV-174 F-1] SPEC-004: what is saved, the file grammar, format 4, the malformed and
  repaired cases of `:pad`, install steps 2 and 3, the snapshot, the direct-write
  concern and the SPEC-003 interaction note. The open question on the shown pad goes.
- [RV-174 F-1] SPEC-003: restore writes the saved slot and flag and clears the
  summoner. Before: it "resets them". The open question on the shown pad goes.
- [RV-174 F-1] SPEC-006: `seat-stored-cell` and its writer, which only a restore uses.
- [RV-174 F-1, RV-173 F-8] REQ-054, third criterion. Before: "the keyboard starts in the
  current context's cell on its most recent saved entry." After: in the shown pad when it
  was there and a window that pad owns came back with a saved focus entry; in every other
  case, as before (DEC-296).
- [user, 2026-12-15; not in the audit brief] REQ-054, a new criterion: the current pad
  comes back current, shown or hidden as it was saved. No requirement said so.
- [RV-174 F-1, RV-173 F-8] REQ-055: a `:pad` id that names no restored pad comes back as
  no current pad, hidden, with a note (DEC-291).

Landed directly, outside this REV (it refuses DEC targets): a dated note on DEC-285 and
on DEC-261.
