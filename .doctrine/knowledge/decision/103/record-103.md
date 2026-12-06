# DEC-103: Context commands: functions take a position, name, window or context; no-argument commands step the sequence; Page keys are the default context keys

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->

Note 2026-12-06 (SL-011 reconcile, REV-012; user reply "Approve as drafted"): the pull form of attach now exists. A picker over `orrery windows` names a window by id to `attach-window` on the control socket. Context commands that refuse now signal typed refusals through `refuse`; the socket returns them as `refused`, and a REPL caller sees the `refusal` warning.
