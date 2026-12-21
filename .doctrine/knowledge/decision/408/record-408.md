# DEC-408: SL-046 join treats a multi-window selection and a refusal as move does

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->

Amended 2026-12-21 (user: "as column, yes"): "keeps its arrangement" is judged by
`run-rule`, not by the old container's rule. Several windows taken from a
master-stack's side column stay a column (`share-v`), where today they become a
master-stack of their own. This holds for plain move as well as join.

Amended 2026-12-21 (user: "agree, yes"): a selection that *enters* a container of
its old container's rule stays one item there (RV-272 F-8). It still spreads when
it comes from a strip, when it never leaves its container, and when it leaves for
an outer container of the same rule, as move does today.
