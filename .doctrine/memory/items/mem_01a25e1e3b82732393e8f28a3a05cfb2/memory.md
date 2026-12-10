`doctrine next` score = base(value, risk) x the product of `[priority.tag_coefficients]`
from `.doctrine/doctrine.toml`.

Measured in orrery on 2026-12-10:

- A fresh lone value anchor of 2.0 contributes 0.1 to base while the item is
  untagged; the same anchor contributes 0.5 once the item carries `next`. The
  tag does not merely multiply the total, it changes how the claim is read. An
  item cannot be made to lead on value magnitude alone.
- Coefficients there: `next` 5.0, `priority:high` 2.0, `priority:low` 0.2,
  `scope:infra` 0.8, `area:governance` 0.8.
- `[priority.coefficients] risk` scales the risk term (user set 0.001, which
  collapses severity out of the ranking). Lower a risk by lowering its value
  claim, never by restating likelihood or impact: that falsifies the register.
- `doctrine value pin` is the override that makes a claim determining, and it
  refuses without a TTY. Do not route around that gate.

Practical rule: `next`'s top is "current push + tag multipliers", not a
sequence. For a sequence read the RFC and the backlog `after`/`needs` edges.
