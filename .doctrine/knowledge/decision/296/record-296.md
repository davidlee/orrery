# DEC-296: After a restart the primary seat's keyboard follows the saved focus into a shown pad, else starts on the base

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->


Amended 2026-12-15 (user: "yes" to A1). First recorded as: the keyboard follows the newest restored history entry. That is wrong after an ordinary close. Focus A in the base, summon a pad, focus B in the base, close B: the keyboard is on A, but the newest entry is the pad's.


Clarified 2026-12-15 (RV-173 F-5): only the pointer is written. The outcome the user chose is unchanged; the saved history order survives, as REQ-054 requires.


## Amended 2027-01-02 (SL-058 reconcile, REV-074)

The pad meant is the one of the focused monitor (DEC-530).
