# DEC-354: With the keyboard on a pad or pin, a new window joins the float focused beneath

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->

Amended 2026-12-29 (IMP-265; user agreed): SL-045 lets a pad or the pins hold a floating
container, so the rejected alternative is now possible, and is taken in part. With the
keyboard on an overlay, a new window joins the float that has it when that is a floating
container, or a lone float `split-*` was used on. From any other lone float there it still goes to the
context beneath, by the window last focused there, as chosen above: a window launched
while an application's pad is focused must not land in that pad. A paste follows the same
rule. A claimed window and a dialog are unaffected.
