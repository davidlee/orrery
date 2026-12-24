# DEC-478: Forgetting the sent focus has its own value, and a clear is then sent only while orrery believes a window has the keyboard

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->


Amended 2026-12-24 (SL-054 design review, RV-305 F-1; user: "agree"): the clear is also sent
when river still holds a focus request for a window. Under a lock river keeps the request and
applies it at the unlock, so `keyboard-window` can be NIL while a window is about to get the
keyboard. `requested-focus` says so. The launcher case does not change: with no window request
held, nothing is sent.
