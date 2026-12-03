# IMP-024: Rule-contract errors name the rule, contract and child, and keep the original condition

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

From the SL-003 audit, RV-010 F-31 (originally Codex RV-011 F-5).

src/model/plan.lisp reduces wrong result length, wrong element type and
out-of-range geometry to one error naming only the rule; `EVALUATE-OR-WARN`
(src/wm/wm.lisp) logs only the condition text, so an error signalled inside a
rule may not name it. Report rule, failing contract and child index; wrap and
preserve the original condition. Related: IMP-012 (name key and target when a
press command fails).
