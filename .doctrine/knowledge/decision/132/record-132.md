# DEC-132: A click during a pending switch discards the switch, then focuses the clicked window

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->

## Note, 2026-12-15 (SPEC-006)

SL-028 widened this rule from a pending switch to any gesture a mode serves. A
click that focuses a window also ends selection mode (`selection-mode`), through
`end-gesture` in `src/wm/mode.lisp`. It still leaves a mode that serves no
gesture as it is.
