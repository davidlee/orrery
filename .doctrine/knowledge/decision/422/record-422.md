# DEC-422: A stop river withholds sequences from escalates: a stop flag, a sync wakeup, and the WM thread sends stop

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->


## Amended 2026-12-23 (DEC-424 (d), user agreed)

The trigger widens: the last resort fires whenever the ordinary two-phase stop has not ended the WM thread within the timeout, by `no-answer` or by a join that timed out (a stop stranded past DEC-424's one re-request), not on `no-answer` alone.
