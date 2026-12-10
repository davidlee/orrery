An inventory of call sites ("`current-cell` in 35 places", "wm-rendered-cell at
wm.lisp:626") is evidence about a tree at one moment. It decays on the next
refactor, and a naive count is wrong on the first try.

Two failures seen in this repo:

- `grep -c container-p` matched `container-params`, reporting 58 against a
  real 31. The Dec-8 audit's "49" was the same artefact.
- Line numbers in RFC-003, the audit and IMP-114 moved twice in three days
  (SL-024 relocated `wm.lisp` and added `container-p` sites), so every one of
  them was wrong by the time it was read.

Rule: any slice whose design rests on an inventory regenerates it at start with
a word-boundary match (`grep -rwn` / `rg -w`), excluding the definition and the
package export, and writes **symbol names** in prose — function names, test
names, file names. A line number is acceptable only where it is derived
mechanically and names a symbol beside it.
