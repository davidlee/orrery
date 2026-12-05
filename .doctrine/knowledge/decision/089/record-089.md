# DEC-089: SL-009 tests: tree-form never shows ids; id tests read an id skeleton (id-form) from trees stamped by a counting minter

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->


## Amendment (2026-12-05, adversarial review before drafting)

Two corrections from a reviewer (Codex), accepted by the user. (1) 'A grouping mints exactly one id' is wrong: a no-op tree-group returns its input. The property is: the ids minted by an edit equal the id-less containers that survive normalise (zero for a no-op, one for a grouping that stays). (2) A counting minter cannot catch a regression in collision handling or id reuse: the real minter takes its id generator as an argument, and one test forces a collision with an id issued to a window and since retired, and checks the minter retries. (3) Plan and chrome fixtures build stamped containers (DEC-088).