# IMP-232: Activations sent before a window's first manage sequence reach the WM

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## Problem

foot sends `xdg_activation_v1.activate` right after its initial,
bufferless commit, before its first configure (EVD-004). River has no
`river_window_v1` for the window then, so `river_activation_v1` drops the
activation and the token is used up (DEC-452: "not sent if the window
manager has no river_window_v1 object for WINDOW"). A spawn whose window
does not descend from the spawned process (e.g. `footclient` against a foot
server) and activates this early is never recognised by token: it waits out
`*activation-wait*` and is placed untagged. SL-052's own cases are not
affected: foot is pid-matched, ghostty runs as a fresh process, Emacs pgtk
raises only a visible frame. ASM-007 (activation only after map) is false as
a general claim.

## Two halves

1. **Fork.** Keep an activation for a window with no WM object, and send it
   once the window's first manage sequence has created the object, i.e. in
   that sequence. This touches `Window.zig`, which DEC-452 avoided to keep the
   rebase small, and amends the protocol text. It depends on the user's
   posture for the fork (how much to leave out to ease merging upstream).
2. **orrery.** SL-052's bind pass (design sec-04, "Recording an activation")
   runs before the adoption loop and drops an activation whose window is not
   already held. A deferred early activation arrives in the sequence that
   announces the window, so it would be dropped. It needs a rule: an
   activation for a window that is new in this sequence binds the claim with
   its token at adoption, before any hold. Cheap once SL-052's PHASE-05
   exists; dead code until the fork sends such events.

Related: SL-052, DEC-452, DEC-453, ASM-007, EVD-004.

## At the next re-pin, whichever change causes it

The comment in `activationRequested` (`river/ActivationManager.zig`) says the WM
must accept the event "between manage sequences". It may also arrive during one,
as the protocol text says and `test/activation.py` shows. Use the wording in
SL-052's design, sec-02, "Why the event is sent at once" (RV-301 F-8).
