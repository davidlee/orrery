The behaviour table the user accepted, 2026-12-21. W is the window being moved.

| W is next to, or in | Move | Join |
|---|---|---|
| next to a window | swaps | stacks with it, W second (DEC-406) |
| next to an open container | swaps with all of it (DEC-400) | goes in |
| next to a minimised item or an embed | swaps past | swaps past (DEC-402, DEC-409) |
| at the end of its row or column, or across it | leaves | leaves |
| in tabs, left or right | steps along the bar, leaves at the ends | the same, but goes into a tab holding a container (DEC-407) |
| in tabs, up or down | leaves | leaves |
| in an overlay | leaves on every side (DEC-401) | leaves on every side |
| in a master-stack | as shipped, but swaps past containers | stacks with a window or goes in; a pair with the master takes its place (DEC-407) |

A new stack takes the column rule in a strip (DEC-410, DEC-411), else runs
across the direction of travel. A stack that would nest in a container of its
own rule is merged into it (IMP-162 D4).

Six details:

1. Two windows stacked by join start at half each, whatever weights they had.
   This keeps join clear of ISS-063.
2. In a master-stack with two side columns, a join up or down past a column's
   end hops to the other column, as a move does.
3. A column rule that is root-only (a strip) falls back to `share-v`.
4. When the master joins an existing container, that container takes the
   master's place, as a pair does.
5. In a master-stack, windows not involved in an edit keep their columns, so
   the edit adjusts `:left-max` to the new left count, `:all` when that is the
   whole stack. This holds when a window joins, and when one leaves a
   container of a side column up or down, by join or by plain move: it stays in
   that column. Joining then leaving puts it back where it was. Accepted cost:
   once `:left-max` has become `:all`, new windows go left until the count
   changes.
6. A window that leaves an embed up or down in a strip makes a column by the
   column rule too.

Amended 2026-12-21 (user: "Yep lock it", to both recommendations on RV-275 F-1
and F-2): detail 5 also holds when a window leaves the *master's* container, left
or right. It tops the column on that side and the other windows stay where they
were shown: `c | [a b] | d`, a leaving left, gives `a c | b | d`. It does not
hold when a window, or a selection of several, leaves the master-stack
altogether: `:left-max` stays as it was, as when a window closes, and the windows
that remain are dealt again.
