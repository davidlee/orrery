# SL-058: rows of the design's tables, and the test that shows each

Verdicts. **own**: a test about this rule, which fails when only it changes. **table**: a row with its
own label in a table-driven test. **shared**: asserted on a line of its own in a test of several rules.
Files are in `t/`. Checked by 61 one-line mutants of the
source against the unit suite, in memory; the "mutant" column says how many tests failed for each, where
one was made (not counting tests that fail without a mutant or by load). Where it is more than one, the
others use the rule as a step to something else.

## Section 2, "What is worked out, never stored"

| row | test | verdict |
|---|---|---|
| `focused-monitor` | monitor-model: the-focused-monitor-is-the-first-connected-else-the-first-without-a-host | own |
| `shared-context` | monitor: what-each-monitor-shows-is-its-held-context-or-the-shared-one ("a hold does not change the shared one") | shared |
| `monitor-context` | monitor-model: a-monitor-shows-the-context-it-holds-else-the-shared-one | own |
| `current-context` | monitor: what-each-monitor-shows-… (two lines); events: the-current-context-is-the-one-the-focused-monitor-shows, for a snapshot | shared |
| `presented-cell` of a monitor | monitor: what-each-monitor-shows-… (a line for each of follows, holds) | shared |
| `presented-cell` by default | the same, with the display used last away | shared |

## Section 2, "Two arguments on purpose"

| the caller means | test | verdict |
|---|---|---|
| the cell where the user is | commands: a-window-floated-on-one-display-changes-that-displays-cell | own |
| the cell that holds the item | commands: a-window-is-taken-from-the-cell-that-shows-it | own |
| every cell of the context | monitor: a-context-whose-only-window-is-on-the-second-monitor-is-not-blank-and-is-kept | own |
| the cell where it arrives | commands: a-move-from-a-held-display-lands-on-the-display-that-shows-the-context | own |

## Section 2, "Where a window lands" (a list)

All in monitor: landing-monitor-takes-the-first-that-would-show-the-context, a table.

| rule | label in the table | verdict | mutant |
|---|---|---|---|
| 1. where it comes from | :from-qualifies, :from-held-on-this-context | table | 5 |
| 2. the context's `last-monitor` | :from-held-last-qualifies, :last-unplugged | table | 2 |
| 3. the one used last | :most-recent-first | table | 1 |
| an overlay lands anywhere | :overlay | table | 1 |
| none qualifies: where it comes from | :none-qualifies, :none-qualifies-off-the-focused-display | table | 1 |

## Section 5, "Moves name cells"

| row | test | verdict | mutant |
|---|---|---|---|
| `move-to-context` | commands: a-move-from-a-held-display-lands-…, label :move-to-context | table | 4 |
| `carry-to-context` | the same, label :carry-to-context | table | 4 |
| the two with a travelling pad's name (ruling 5) | pads: a-move-to-a-pad-that-travels-names-the-cell-where-the-pad-is; the carry is refused, floating-containers: carry-to-context-refuses-a-pad-and-the-pins | own | 2 |
| `move-to-output`, held or not | outputs: a-held-display-takes-the-window-into-the-context-it-holds; not held, move-to-output-sends-the-window-and-leaves-the-keyboard | own | 3 |
| `carry-to-output`, not held | outputs: carry-to-output-takes-the-keyboard-with-the-window | own | |
| `carry-to-output`, held | outputs: a-held-display-takes-the-window-into-the-context-it-holds | own | 3 |
| a pin sent to an output is a pin there | outputs: a-pin-sent-to-a-display-is-a-pin-there-and-in-no-other-cell | own | 2 |
| a move by direction off the edge | direction: move-enters-the-context-a-display-holds-and-leaves-its-pending-split; its place in the root, move-crosses-at-the-end-of-the-root-into-the-first-or-last-place | own | 2 |

## Section 5, what a switch focuses (a list)

Table T is context: switching-focuses-the-first-display-that-follows.

| rule | test | verdict | mutant |
|---|---|---|---|
| all held: refused | context: switching-is-refused-with-every-display-held-and-changes-nothing | own | 8 |
| the display of the caller's window | T, :caller, :caller-held, :caller-focused | table | 3 |
| the context's `last-monitor` | T, :last-follows, :last-held, :last-unplugged | table | 3 |
| the focused one | T, :never-used | table | 2 |
| the one used last | T, :then-used-last, :never-used-most-recent | table | 3 |
| the keyboard stays on a pin, or in a shown pad | context: the-keyboard-stays-on-a-pin-of-a-focused-display-that-follows, the-keyboard-stays-in-a-shown-pad-of-… | own | 1, 1 |
| asked from a held display for the shared context | context: asking-a-held-display-for-the-shared-context-moves-the-focus-only | own | |
| `last-context` goes to the shared one | context: a-held-display-lists-its-context-first-and-last-context-goes-to-the-shared-one | own | 1 |
| `toggle-hold` sets and clears | outputs: toggle-hold-holds-the-context-the-focused-display-shows-held-or-shared | own | |
| and says so (ruling 11) | events: a-hold-and-its-end-are-told-in-place-of-the-context-s-name | own | |

## Section 5, "Reaching a window that is not shown" (a chart)

Table J is outputs: a-jump-behind-a-hold-does-what-the-option-says: eight cases, by option and command.

| box | test | verdict | mutant |
|---|---|---|---|
| shown: focus it | outputs: a-jump-to-a-window-that-needs-no-release-asks-no-option, :shown-in-… | table | |
| not held: switch | commands: every-jump-goes-through-show-cell-to-the-windows-display | own | |
| `:release` | J, :release | table | 10 |
| `:bring` | J, :bring | table | 10 |
| `:bring`, every display held | J, :every-display-on-others | table | |
| `:refuse`, and its text | J, :refuse | table | 6 |
| a cell not behind a hold is preferred | context: a-context-is-reached-in-a-cell-whose-display-is-not-held-elsewhere | own | 3 |
| a pad left by `raise-or-run` (ruling 9) | outputs: raise-or-run-from-a-pad-hides-it-only-for-a-jump-to-its-display | own | |

## Section 6, "Pads"

Table P is pads: a-pad-that-travels-comes-to-the-display-that-summons-it-and-any-other-does-not.

| row | travels | does not | verdict | mutants |
|---|---|---|---|---|
| what it is for | P, all rows with T | P, all rows with NIL | shared | |
| summoned here | P, :summon T | P, :summon NIL | table | 4, 3 |
| `send-to-pad` | P, :send T | P, :send NIL | table | 1, 1 |
| a jump to a window in it | P, :jump-hidden T | P, :jump-hidden NIL | table | 3, 2 |
| the same, the pad in sight elsewhere | P, :jump-shown T: stays there | P, :jump-shown NIL | table | |

## Section 6, rules beside the table

| rule | test | verdict | mutant |
|---|---|---|---|
| a pad with no definition does not travel | pads: a-pad-with-no-definition-does-not-travel | own | 3 |
| travels unless the definition says otherwise | pads: a-pad-defined-without-saying-whether-it-travels-does | own | |
| a toggle asks the focused display only | pads: a-toggle-of-the-pad-another-display-shows-shows-it-here | own | 1 |
| where a pad is, in order | pads: pad-monitor-answers-the-focused-display-… | own | 1 |
| second summon, travels: no other start | pads: a-second-summon-from-another-display-starts-no-other-instance-… | own | |
| second summon, does not: another start | pads: a-second-summon-of-a-pad-that-does-not-travel-starts-another-instance | own | 1 |
| pinned where the user is, and there only | tier-visibility: a-window-pinned-again-on-the-other-display-is-pinned-there-alone | own | 2 |
| pins of another display are not reached | tier-visibility: the-pins-of-another-display-are-not-reached-and-hide-with-these | own | |
| an overlay has a window in one cell | context: a-float-pinned-again-on-another-display-is-pinned-there-alone, and 3 more routes | own | 5 |
| `embed-context` with no output | embeds: embed-context-shows-the-cell-of-the-display-its-context-was-last-used-on | own | 4, 1 |
| an embed whose home is displaced | embeds: an-embed-whose-home-is-away-shows-the-whole-cell-of-the-monitor-that-has-its-windows | own | 7 |
| `toggle-floating`, pad elsewhere (ruling 1) | commands: toggle-floating-on-a-pin-also-in-a-pad-on-the-other-display-tiles-it, and …-on-the-same-display-is-refused | own | |
| `restore-last` stays here (ruling 2) | commands: restore-last-stays-on-the-focused-display | own | |

## REQ-008 and REQ-018

| criterion | test | verdict |
|---|---|---|
| REQ-008, 1: a change of layout on one output leaves the others | outputs: each-display-keeps-its-own-layout-and-has-it-again-with-its-context | own |
| REQ-008, 2: windows, order and grouping kept; changed back, as before | tree: a-rule-cycled-away-and-back-keeps-widths-weights-and-params, tree-set-rule-keeps-params-children-and-weights | own |
| REQ-008, 3: leaving a context and returning restores each output | the same test | own |
| REQ-018, 1: removing an output moves its windows, same context | displacement: every-context-moves-and-comes-back (every kind of context); the-worked-table | own |
| REQ-018, 2: a new output has an empty list in each context | displacement: a-display-the-wm-has-not-met-gets-cells-and-its-names : each context's cell there, and that it is empty | own |

## What the map found

Six rows, and both requirements, had no test that told the rule from its neighbours; the tests in 366b76e2 close them, each
shown to fail on a mutant of its own. Mutant counts of rows changed by that commit are the earlier count and the new test.

**EX-6 holds for the statement of each rule, not for its use.** Each rule has one test, or one row of a table, that states
it. A change of some rules also fails tests that use the rule as a step: `:release` and `:bring` 10 each, `:refuse` 6,
"All outputs held" 8, an embed whose home is away 7. Splitting those would repeat tests.

Left alone: `pad-monitor` among several displays that show the pad, or hold windows of it, takes the one used last, and no
test shows it. It is asked only of pads that travel, and `bring-pad` leaves those on one display.
