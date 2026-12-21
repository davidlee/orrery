# DEC-403: SL-046 a window that joins a container across its axis lands at the end

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->

Amended 2026-12-21 (user: "for tabs entering from the top / bottom, most recent is probably better than at the end"): landing last is for a container with places across its axis, such as a column. A window joining `tabbed` from above or below lands after the most recently focused tab, whatever `*entry-policy*` says. Joining an `overlay` does the same: its order is not drawn either way, and this is the shipped behaviour (agent's extension, told to the user).