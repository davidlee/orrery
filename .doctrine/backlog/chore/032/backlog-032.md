# CHR-032: Re-audit SL-025's site classification once a second context is shown

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

From SL-025's design (DEC-247). With one context presented, `showing-cell` and
`presented-cell` answer the same cell, so a misclassified site passes every
test. Two-cell behaviour tests catch the window-taking sites; the census keeps
the table complete. What nothing catches is the sites acting on the focused
window, whose subject comes from the presented cell's focus history — under
either name they answer the same cell today, and they diverge only once a
second context is shown.

When IMP-114 shows a second context (a pinned layer or a pad), read SL-025's
classification table against the running system and correct what is wrong. The
user's expectation, 2026-12-10: the errors show up quickly then, and finding
nearly all of them is cheap.
