Decided in SL-014 design (inq-4; user assent 2026-12-06). Correction to the SL-014 scope: mirror is not a route to a master on the right. In master-stack the master is the first child, so mirroring makes the last stack window master; master position stays with IMP-080. Mirror does flip the visual order of share-h and share-v.



Amended by DEC-166 (2026-12-06): the rotations are rotate-next ([a b c] -> [c a b]) and rotate-previous ([a b c] -> [b c a]); the rotate-forward / rotate-backward names above are replaced.
## Note (2026-12-08, SL-019 reconcile, REV-024; user reply "approved")

Amended by DEC-209: `mirror` applies `rule-mirrored`. master-stack's mirror swaps its columns and keeps the master, so mirror is now a route to master-right; every other rule still reverses its children.
