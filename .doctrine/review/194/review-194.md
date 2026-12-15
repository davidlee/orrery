# Review RV-194 — implementation of SL-034

Adversarial-review ledger. Structured findings live in the sister
ledger toml; this prose companion carries the reviewer's framing.

## Brief

Subject: commits `5e920619` and `3c3e8801`. Authority: the edit table in section 2 of
SL-034's design. A lost width looks like an implicit one, which is valid, so the review
asks for the mutation the tests would miss, for a path that gives a width the table does
not, and for a helper that hides one.
