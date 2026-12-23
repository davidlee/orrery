`doctrine design apply` refused a submission that created `inq-7` and, in the
same `declare` list, added `inq-7` to another node's `needs`: `Error: unknown
node: inq-7`. The whole submission is refused (atomic). Create the node first,
then add the edge in a second submission. Also: re-wording a node invalidates
a recorded `graph-reviewed` act, so record that act after the last map change
(SL-052 design, 2026-12-24).
