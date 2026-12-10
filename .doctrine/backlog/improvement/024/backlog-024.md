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

## Obligations from RFC-004, 2026-12-10

RFC-004 closed its T rows after this item was written. They add what IDE-024
owes; the shape is unchanged.

- **T4, identity.** Structural container-id selection (IMP-058) is enough until
  this lands. Here a selection must name **which host leaf** it is in — the
  occurrence identity — and `select-parent` needs a stated meaning at a leaf
  boundary: stop at the leaf, or step into the embedded context's root.
- **T9 and T10, boundary and write-through.** Does a tree-move out of an
  embedded context detach from the target context and re-attach in the host, or
  stop at the leaf's root? Is a structural edit through a leaf legal (a
  write-through to the embedded context's tree) or refused? T9's premise
  vocabulary and T10's stored-versus-derived children are the same questions at
  this boundary.
- **T5, fallback.** `.smut/c19` assumed a bad or cyclic reference could fall
  back on `evaluate-cell` returning an empty plan. That is superseded: IMP-123
  refuses the change that would make a layout fail, and IMP-124 lays a failing
  container out by a fallback rule and records the failure in the plan. A bad
  reference leaf fails **locally**, with a fallback and a plan record — never a
  blank cell.
- Root-only strips are already cost 4 below (`show-camera` reads only the plan
  root, `src/model/plan.lisp:443`). That is why a strip *host* holding
  reference leaves works and an embedded strip context cannot be built yet.
