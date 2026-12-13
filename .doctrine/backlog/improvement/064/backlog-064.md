# IMP-064: Mod+wheel switches context: blocked on river, whose WM protocol has no axis bindings

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Asked for by the user (2026-12-06) during SL-012 scoping, from umbriel's
`~/.config/umbriel/keybinds/mouse.toml`: `Mod+WheelDown/Up` steps workspace
(cooldown 150 ms); `Mod+WheelLeft/Right` (and Shift+vertical) steps focus;
`Mod+Ctrl+wheel` moves a window/column.

**Blocked on river (evidence).** umbriel is its own wlroots compositor, so it
sees axis events. orrery sees only what river's WM protocol forwards:

- river 0.5.2 and 0.6.0-dev `river/Cursor.zig:572` `processAxis` passes every
  axis event straight to the focused client (`pointerNotifyAxis`); there is no
  binding lookup.
- Pointer bindings match on `event.button` only (`Cursor.zig:478`,
  `matchPointerBinding`).
- `river-window-management-v1.xml` has no axis or wheel event or request.

The user chose to defer (2026-12-06), rather than patch river in orrery's
flake.

**"Can't you simply do a pointer_binding?" — closed, 2026-12-13.** No (raised
in river's IRC channel; checked against source at `dba7e0e`, 0.6.0-dev). The
protocol's binding argument is a Linux *button* code (`:1810`, "e.g.
`BTN_RIGHT`") matched against `event.button`; a wheel rotation is
`EV_REL`→`POINTER_AXIS`, a disjoint event class that `processAxis` never offers
to the binding table. Bindable today: the five `BTN_*` codes orrery already
models — wheel click and tilt — never rotation. The route to this item is a
protocol addition, now scoped in IDE-033.

**When unblocked:** SL-012's button syntax should leave room for wheel names
(e.g. `WheelUp`), and the target is the context-step commands. A wheel binding
needs rate limiting (umbriel's `cooldown_ms`), since a touchpad emits many axis
events per gesture.

Trigger: river gains axis bindings in the WM protocol (upstream proposal or a
river release). IDE-033 holds the proposal; RFC-005 decides whether orrery ever
carries such a patch itself.
