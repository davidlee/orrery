Decided in SL-004 design (inq-plan-freshness, option B; 2026-12-04). Raised by a Codex review the user conveyed.

Fact (src/wm/bindings.lisp press-binding, src/wm/wm.lisp manage): a key press captures its target as a thunk and queues it. Commands run one after another when manage drains the mailbox, before reap, adopt and arrange. So a command that follows a move or a focus change in the same drain would read a stored plan of the old tree, or of the old focus history (an overlay's visible tab).

Plan-reading commands (directional focus, directional group) evaluate the current cell's tree when they run, in wm-area, with the primary seat's focus history, as arrange does. The invoking seat supplies the focused window; the distinction matters when two seats have different overlay histories. The result is temporary: it is not stored and sends no river requests. With no area, or when evaluation fails, the command does nothing.

What 'fresh' means: a command sees the edits and focus changes of earlier commands in the same drain. Pending closes and new windows still await reap and adoption.

The stored plan keeps its two writers. render is its only production reader; cell-plan also serves the REPL and tests. SL-003's note that commands read the last stored plan no longer applies to these commands. ADR-004 §6 says directional focus reads the published plan: a wording revision for reconciliation.

Verification, added to DEC-031 (compositor-free, command level; in both, the stored plan is still the same object afterwards):
- Tree freshness: publish the row a b c with focus on a. Run move-right, then focus-right, without arranging. The row is b a c, so focus lands on c; the old plan would pick b. Same setup with group-right: a is grouped with c.
- Visibility freshness: in tabs-in-row, publish with b visible and focused. Run focus-next twice (c, then d), then focus-left, without arranging. It picks c; the published plan still shows b.

Rejected: the stored plan with a documented lag (A); a stale flag on the cell with a lazy replan (C), which adds state and a third plan writer and must also track focus changes.