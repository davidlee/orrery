# Amending a locked design run

Editing `design.md` and calling `doctrine design adopt` fails while the run is
locked ("run is locked; adopt refuses ... regress to reviewing first"). Calling
`design apply` fails too, once the file diverges from the run's watermark
("design.md has been edited outside this run"). Neither verb will move first, so
the sequence is:

1. Keep your edited copy (`cp design.md /tmp/...`), revert the file
   (`GIT_GUARD=off git checkout -- <path>`; the git-guard refuses an overwriting
   checkout otherwise).
2. `doctrine design apply <slice> --input -` with
   `{"run_uid": ..., "known_revision": <n>, "submission_id": ..., "stage": {"to": "reviewing", "reason": ...}}`.
3. Restore the edited file, then `doctrine design adopt <slice> --dry-run --diff`
   (read the diff), then `--expect <whole-document fingerprint>` for real.
4. `declare` one `att-<section>` per reviewed section, all in one submission
   (`[{"subject":"att-tests","attests":"sec-tests","reviewer":"human"}, ...]`) —
   this is what records `section-reviewed` coverage; a `checkpoint_act` with
   `act: "section-reviewed"` is refused because it carries no per-section coverage.
5. `checkpoint_act` `review-disposed` with `disposition: {"conducted": {"review": "RV-NNN"}}`,
   then `checkpoint_act` `design-accepted`.
6. `stage: {"to": "locked"}` once `design show <slice> --format status` reads
   `forward ... ready`.

Fingerprints (`design show --format prompt`, one per section) change for edited
sections only, and the run opens a new review pass (RV) for the amendment.
`[[extracted]]` fingerprints in a commitment ledger must follow, and every quote
taken from an edited section must be re-extracted — a quote is verbatim, so a
design edit is never an edit of the quote.
