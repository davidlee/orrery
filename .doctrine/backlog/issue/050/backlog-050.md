# ISS-050: A press in the sequence where a maximised float closes does nothing, though a live tile is beneath it

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

When a maximised float closes and a swap or a resize press arrives in the same manage sequence, the press does nothing: it neither focuses the
live tile beneath the pointer nor starts a drag. Over an ordinary float that closed, the press does focus the tile (SL-037 PHASE-02).

`drag-start-site` reads the tiers without their closed windows (`pointer-tiers`), but asks `plan-zooms` of the stored plan, which keeps the zoom
of a closed window until the reap. `open-plan` keeps it too: `plan-without` leaves the zooms alone. SL-037's design keeps the rule against drags
under a zoom (QUE-009) on the stored plan and does not say what a closed zoomed window does to it, so nothing was changed there.

It has nothing to do with slides, and was so before SL-037. The close and the press must arrive in one manage sequence. Found twice: RV-226 F-4, and RV-230 F-3
by a probe through MANAGE.
