# DEC-491: Derived presentation attaches through marks: a registered classifier's name and value on a window, derived each manage sequence, with style keyed on it declaratively

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->


## Amendment, 2026-12-26: the word is "classification", not "mark"

The fields above say "mark" and `:marks`. That word already names a stored
per-window flag in orrery: the zoom marks of SL-013 (`zoom-mark`, `marks`,
`with-mark`) and "the minimised mark" in the glossary (PRD-002). This
decision is about a derived value, so the two must not share a word.

Read "mark" above as **classification**: what a registered classifier
returns for a window, its name with its value, written `(state "blocked")`.
Nothing else in the choice changes. The style setting that lists
classifications and their changes is named in SL-056's design; `:classified`
is the working name.

Decided by the user, 2026-12-26: "classification is the least worst of
these i think".