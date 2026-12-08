# IMP-107: Policy kind: placement policies become functions under a contract; built-in keywords become entries (REQ-041) — light slice

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

REQ-041, DEC-223, PRD-003 OQ-6. Today `*new-window-policy*` and
`*entry-policy*` hold keywords from closed sets (DEC-065, DEC-097). They
become entries of a policy kind: functions under a stated contract; the
built-in keywords become named entries. Changes governed behaviour and the
saved-state format (cf. CHR-024), so a light slice: design reviewed by the
user, no adversarial round.
