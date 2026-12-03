Observed 2026-12-03 (SL-002 design run):
- In one `doctrine design apply` submission, a `parent`, `needs` or `traversal.cursor` that names an inquiry node created in the same submission is refused with `unknown node`. Create the node first, then reference it in a second submission at the next revision.
- `dispose` with `form: adopt` accepts only knowledge records (ASM/DEC/QUE/CON/EVD/HYP/CPT), not ADRs. To tie an inquiry to an ADR, create a DEC that cites it and link `governed_by`.
- `--input -` reads the payload from stdin; `doctrine design contract` prints the schema.
