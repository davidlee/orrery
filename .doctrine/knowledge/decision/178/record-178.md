# DEC-178: Picker lines put the designator last; designator parsers read the last tab-separated field

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->


Amended 2026-12-25 (SL-052 reconcile, RV-301 F-2; DEC-456): a window designator may also be `KEY=VALUE`, the one window with that attribute; none or several is refused. It is read from the last tab-separated field, as `@ID` is. Picker lines still end with `@id`.
