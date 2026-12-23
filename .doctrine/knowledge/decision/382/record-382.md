# DEC-382: The noctalia picker plugin owns each kind's default prompt, source, action and delete; a key opens it with a one-line request

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->

Note 2026-12-20 (RFC-008, OQ-1 and OQ-3): the user revisited "no default key for a
picker". Defaults may assume noctalia for something generic or for orrery's own
plugin, so picker keys may ship. OQ-2 chose `Super+j` for
contexts and `Super+Shift+t` for the tree (IMP-203). The window picker has no key of
its own, since `paste-windows` opens it.


Note 2026-12-23 (SL-050): a generic `rows` kind lists any command's JSON rows, under this decision's defaults-and-overrides rule. Its request contract is recorded beside this one: DEC-434 (keys), DEC-435 (row contract), DEC-436 (actions), DEC-437 (flag keys), DEC-438 (refresh), DEC-439 (sources off the WM thread), DEC-440 (fetch tickets).
