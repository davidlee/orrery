Found the hard way on SL-025 (RV-118 F-5): `scripts/perturb-defaults.lisp` stayed
under `undeclared` through two rounds of `selector add` because the row said
`intent = "scope-relevant"`.

The registry is `[[selector]]` rows in `.doctrine/slice/NNN/slice-NNN.toml`, and
`doctrine slice selector add|rm` is the verb that maintains them (editing prose in
`design.md §6` changes nothing — conformance reads the registry).

- `intent = "design-target"`: a path the slice commits to delivering. A delivered
  path matching one of these is classified `conformant`, and its arrow names the
  selector.
- `intent = "scope-relevant"`: in scope, not delivered. It classifies **nothing**
  — it only keeps a glob off the `undelivered` axis.

So a changed file that must count as delivered needs a `design-target` row.
Symptom of getting it wrong: the path sits in `undeclared` while `selector list`
shows your row exactly right, `selector doctor` reports only `redundant` (never
`unmatched`), and no diagnostic names the intent as the problem. Verify against
another slice that declares the same path (`doctrine slice conformance 24`) and
compare intents.

Prefer one literal row with a `--note` over a directory glob: a glob declares
every untouched file under it delivered — and a `scripts/**` row would drag
`scripts/lint.lisp` under POL-001.
