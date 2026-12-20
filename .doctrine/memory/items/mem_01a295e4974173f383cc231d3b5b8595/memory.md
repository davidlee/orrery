When a phase is flipped to `completed`, the code's end OID is captured as
HEAD. A source commit made after that (for example, a refactor asked for after
the phase closed) is outside the phase's recorded delta.

Moving the delta's end with `slice record-delta --start/--end` also takes in
the doctrine-only commit between them. `slice conformance` then reports
`notes.md` and `slice-NNN.toml` as undeclared. A range cannot exclude a commit
in its middle.

Options:
- Make the change before flipping the phase to `completed`. Or flip it back to
  `in_progress`, commit the code before any doctrine commit, then complete it
  again.
- Otherwise, leave the range as it is and record the commit as a tolerated
  audit finding, with evidence that it is behaviour-neutral (SL-044 RV-269
  F-4).
