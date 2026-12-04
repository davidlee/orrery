# IMP-035: Rule-author API: decide whether handler defaults and master-and-stack belong in the orrery facade

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Found by the SL-004 audit (RV-021 F-9). `orrery.model` exports the
rule-author helpers `default-move-edge`, `default-step`, `default-beside`,
`default-entry`, `rule-handler` and `master-and-stack` (`src/packages.lisp`;
`master-and-stack` sits under the `;; built-in rules` comment though it is a
helper). The `orrery` facade exports none of them; it has what the SL-004
design lists (trait readers, `rule-axis`, `axis-step`, `entry-anchor`). A
custom handler that falls back to a default must use `orrery.model:` names.
Decide which package is the rule-author API, and label the exports to match.
