# IDE-028: A seat selection that outlives the edits and focus changes that void it today

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## Where it stands (2026-12-23)

From the scope:v1 status sweep: read-only pi workers checked the item
against slices, commits and code. [read] marks a claim seen in the code;
[inferred] marks one deduced.

- **Out of date in the text below:** "once IMP-058 has landed" is stale—IMP-058 resolved and SL-031 landed identity naming; DEC-069/083/CPT-005 references remain current.


Split from IMP-058 on 2026-12-09 (RFC-004 T4's enumeration). Not scheduled.

A seat selection is transient by decision. DEC-069 voids it when the cell's
tree is no longer `eq` to the tree it was taken in, so a window-level command
(`swap-last`, `group`, a rule verb with an explicit target) voids it with no
per-command rule. DEC-083 voids it on any focus change. CPT-005 gives the
transient kind the policy "void".

The question: should a selection outlive some of those? For instance, stay on
a container while focus moves inside it, or survive a `group` elsewhere in the
tree.

- This revisits DEC-069 and DEC-083. It is a question about the ideal and
  needs the user.
- It is cheap to try once IMP-058 has landed: a selection named by container
  id no longer needs the `eq` tree to say which container it means, so the
  lifetime rule becomes one check that can be relaxed and tried live.
- Judge it by using it, not on paper.
