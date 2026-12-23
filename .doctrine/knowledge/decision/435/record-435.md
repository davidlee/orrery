# DEC-435: A picker rows-kind row is a JSON object: id (raw value), title, subtitle, mark, tag, match, inactive; other fields ignored

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->


## Amendment 2026-12-24 (SL-050 reconcile, RV-297 F-11; user agreed)

`mark` is a Tabler icon name (e.g. `circle-check`) or a `U+XXXX` codepoint, the
names noctalia's glyph lookup takes. Other text draws noctalia's missing-glyph
skull. The default is `note`. The hand check settled the alternative: the user
chose the lead glyph; mark as a badge was not adopted. A source maps its states
to Tabler names, as config `bin/zmx-rows` does for zmux's states.
