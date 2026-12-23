# DEC-449: A new ADR, 'A command is a transaction over WM state', proposed in the design and accepted by the user by name; SPEC-001's contracts and the related records are revised at reconcile

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->



Amendment 2026-12-23 (SL-051 drafting; follows the proportionality cuts recorded on DEC-441, 443, 444, 446): Item 3's 'savepoints and commit timing' reads 'one scope per unit; code a unit runs joins it; commit timing'. Item 4's REQ-028 row: a same-thread call joins the caller's unit (no savepoint); the outcome comes after the commit actions; a failed commit action is logged once (kind :effect) and is not part of the outcome (no explicit effect disposition). ADR-006 and design sec-11 follow this.
