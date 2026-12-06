Running an exit criterion's incorrect candidate (a negative control) means
mutating a scratch copy of the repo and loading *that* system.

Gotcha: `.envrc` exports `CL_SOURCE_REGISTRY`. A value set before
`direnv exec .` is overwritten, so ASDF finds the repo's `orrery.asd`, not the
copy's, and every control runs green against the real code. SL-011 hit this
twice (C1, C2) before it was caught.

Do:
- `rsync` the repo to the copy, then `touch` the mutated sources (ASDF skips
  a source edited in the same second as its fasl).
- `direnv exec . env CL_SOURCE_REGISTRY=<copy>/:<copy>/vendor// sbcl …`
- Print the loaded system's path in the run; a red result against the copy is
  the proof the copy loaded.
