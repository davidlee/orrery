<!--
Provenance: the charter author's response to an outside agent's review of
rfc-010-charter.md, received 2026-12-25 through the user as
charter-review.local.md (not committed). Evidence tier. The review has two
parts: an earlier discussion of agents and of the kli project, written before
the charter, and a review of the charter. Claims about kli were not checked.
-->

# RFC-010 charter review: dispositions

"Integrated" means the charter was changed; the section is named.

## The six requested revisions

| # | Review point | Disposition |
|---|---|---|
| 1 | An action is a command seen through a parameter role, not only its first parameter | **Integrated** (P3, 4.1). Every parameter of the type is a role by default. The review's `(:action …)` clause is not adopted as a contract: a title per role is listed under Q2, because nothing needs it yet. Added a limit the review did not raise: `string` and `delta` are value types, so only a type with a source has actions. |
| 2 | P5 overclaims: a window may show much besides the thing | **Integrated** (P5, 4.2). The review's five relationships are reduced to two links, *dedicated* and *shared*. "Current selection" and "displayed content" are both the shared link plus the owner half; "potential representation" is the charter's existing *potential* state, not a link. |
| 3 | "Only a durable reference may be stored" contradicts `zmx=NAME` and `emacs-frame=TOKEN`; a path is a durable name, not a durable thing; a buffer and its file are not one thing | **Integrated** (3.3, 3.5). The review is right on all three, and the contradiction was in the charter's own text. The review's invariant is adopted, with the two ways the existing attributes satisfy it. |
| 4 | P4 leaves no home for knowledge that belongs to neither orrery nor a window | **Integrated** (P4, section 1 "Two scopes", section 7). Attributes are the window manager's working copy. The wider store is declared out of scope, not designed. |
| 5 | Union and filter do not cover joins, grouping, time; compositions must not live in frontends | **Integrated** (4.3, 9.3). The charter's claim that nothing needed more was wrong on its own evidence: `bin/zmx-rows` already joins two sources. Composition is assigned to sources. No query language is added, as the review also advises. |
| 6 | Partial outcomes; operations that do not disturb the user | **Integrated** (4.2, 4.5). A fourth outcome, *partial*. Every showing action needs a form that leaves the focus alone; a background caller's default place is its origin. |

## Other points in the review of the charter

| Review point | Disposition |
|---|---|
| An agent is more than a frontend | **Integrated** (section 5, table). Each role maps to an existing one; only "adds behaviour for a while" is open. |
| Commands should declare effects and retry safety | **Parked** as Q9. No consumer yet (P10). |
| Actor identity and authority | **Parked** as Q10, and assigned to the participation investigation. |
| Stale facts are one case of a contribution's ownership, lifetime and withdrawal | **Integrated** as the wording of Q5; the design is parked. |
| Orrery the window manager against the wider environment | **Integrated** (section 1). |
| Experiment 10, an outside programmable participant | **Integrated** (section 11). |
| Keep the inventory beside the charter | Already so. |
| Split the work into three investigations | **Agreed in the charter** (section 10); creating the two new records is the user's decision. |

## The earlier discussion (agents, kli, the proposed addendum to the brief)

**Parked**, to the participation investigation. The charter takes from it only
what the review of the charter repeats. The proposed addendum to the brief is
not applied: the brief is the user's text. Nothing in orrery is changed to
make room for in-image agents; the review itself ends by preferring an
outside participant.

## Contested

Nothing. One prescription was narrowed (point 1's declaration clause) and one
classification reduced (point 2's five links to two), each for the reason
given.
