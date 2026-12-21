# DEC-394: A floating entry, window or container, moves to another context whole, by one primitive the one-float move also uses

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->



Clarified 2026-12-21 (SL-045, RV-270 F-8; user ruling): the refusal of a run of some of a floating container's windows is about moving them. A send to an overlay that already holds them all only detaches them, and is allowed (DEC-397).



Extended 2026-12-21 (SL-045 section 5, RV-270 F-13; user: "yes, let it drop"): the same holds for a move to a sequence context, a carry and unpin. When the destination already holds every selected window of a floating container, they only leave the source. Moving part of a floating container is refused when some window must arrive.