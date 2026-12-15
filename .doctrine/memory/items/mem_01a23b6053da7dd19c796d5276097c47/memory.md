- ASDF compares source and fasl file-write-date (one-second resolution). A source edited in the same second as the last compile is not recompiled.
- Seen in SL-002 PHASE-02: a mutation looked green, and the restored source looked red, because the fasls were stale.
- How to apply: when you mutate a source for a negative control and then restore it, sleep 1.1 s before each edit (or touch the file after the sleep), then run just test.

- Restoring with `cp -p` or Python's `shutil.copy2` brings back the OLD modification time, so the mutated fasl stays newer than the good source and every later run loads it. Restore with plain `cp` or `shutil.copyfile`, then `touch` the file. Seen in SL-034 PHASE-03: after a control in one file, two controls in another also showed the first one's failure; `cmp` passed throughout.
