Decided in SL-002 design (inq-stop-repeat, option A; user assent 2026-12-03).

- river does not repeat bindings; stop_repeat only matters to a WM that repeats an action itself while a key is held (river-xkb-bindings-v1.xml:187-200). orrery does not.
- released fires when the main key is released, not when only modifiers are released (xml:165-185). No SL-002 command acts on release.
- Both are followed by manage_start; reconcile is a no-op then.
- orrery defines no methods for either; the generated defaults are no-ops.

Revisit with IMP-006: auto-repeat (holding a key) needs a WM-side timer (thread posting work + manage_dirty, per ADR-002) and stop_repeat; release-triggered commands would need a per-binding trigger property.

Rejected: explicit no-op methods (B) - duplicate the defaults and add ISS-003 exposure; release-triggered commands (C) - not asked for by REQ-004.