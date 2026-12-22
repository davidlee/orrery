`doctrine slice conformance` reads phase ranges from
`.doctrine/state/slice/NNN/boundaries.toml`. After a rebase (SL-048 was rebased
under IMP-218), the recorded oids are pre-rebase, and a range whose end was
taken late (PHASE-05: e80e6ac2..2996f5b0) includes other sessions' commits.
Conformance then reports their backlog files as undeclared.

Fix: `doctrine slice record-delta <N> PHASE-NN --start <a> --end <b>` per
phase, ending at the phase's last code commit (not its doctrine record). A
phase with no in-repo delta can be recorded empty (`--start X --end X`).
Check with `slice conformance <N> --against <first>..<last>` first.
