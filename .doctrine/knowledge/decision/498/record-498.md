# DEC-498: The WM keeps the latest derivation of classifications; the plan is handed values only, and the query reads the WM's copy

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->

## How the values sit on the plan (2026-12-26)

- `plan-inputs` and `plan` each gain a slot `classifications`, an alist
  `((window . record) ...)` beside `zooms`, named in `plan-inputs-with` and
  `plan-with`. A record is the attribute record of DEC-495: classifier name
  to value. Only a window with at least one classification appears.
- Every cell's plan is handed the same alist, shared and not filtered to the
  cell's windows: classify per window, carry per plan (ADR-005).
- The slot is not compared by `plan-current-p`, and its docstring says why:
  classifications change colours only (DEC-037), so they are no geometry
  input (DEC-133), and the guard's one caller, the drag guard, asks about
  geometry.
- Frame plans keep the slot, being made through `plan-with` (DEC-329); a
  test fixes it.
- A classifier's name is a string on the plan, the lowercased name, so no
  symbol of a config package crosses into the model.

Set aside: a hash table keyed by window (mutable, not comparable in tests;
a local change behind one reader if a profile ever asks), and a record on
each window's placement (colour data inside the geometry structure).

Decided by the user, SL-056 design (inq-5), 2026-12-26: "yes".

## Where a subject's colours are resolved (2026-12-26)

Once, when the plan is made, not where chrome reads a colour. Plan
evaluation resolves a style for each subject (a window, or a container with
risen classifications, DEC-492) that has matching `:classified` entries, and
stores them on the plan beside `classifications`, with the merged changes
that produced each. Chrome's readers are unchanged: a caller passes the
subject's style where it passes `plan-style` today. A subject with no
matching entry gets `plan-style` itself.

- `plan-style` stays the plan's one style and is what `plan-current-p` and
  the drag code compare with EQ. The per-subject styles are derived data
  that nothing compares.
- A border entry's width is inherited here, against the context's own width.
- A container's union is resolved here, so chrome never walks a container's
  windows.
- The merged changes are kept because the embed rule of DEC-492 (classified
  pair, else frame, else style) must tell a pair an entry set from one the
  style already had.

This departs from SL-056 research finding 4 (resolve in one model function
at draw time). The readers each take a whole style and read many settings,
and `render` also runs between manage sequences, so a lookup per colour
would change every reader and run per frame.

Set aside: a lookup per colour at each read; a whole style at each read
behind a cache.

Decided by the user, SL-056 design (inq-11), 2026-12-26: "yes".
