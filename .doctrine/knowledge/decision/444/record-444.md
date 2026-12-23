# DEC-444: One containment primitive in two layers; a failure is reported once after the restore, from safe data only; callers settle with the outermost scope; poison is permanent

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->



Amendment 2026-12-23 (SL-051 proportionality review; user ruling, critic orrery.81 agreed, rally 67919c5c round 5): Cuts S1, S3, S4. Item 4: reports are rendered by bounded printing (*PRINT-LENGTH*, *PRINT-LEVEL*, *PRINT-CIRCLE* bound, *PRINT-READABLY* nil) inside its own handler, falling back to the condition's type with the step label; a STORAGE-CONDITION is reported by type only. Custom :REPORT and PRINT-OBJECT code is trusted extension code, documented as such; no safe-data renderer or format-directive allow-list. Item 5 (frame-name backtrace) stands. Item 7: commit actions are one flat list per unit; the inner/outer merge and discard rules are withdrawn with nesting. Item 8 is replaced by DEC-443's amendment (no permanent poison).
