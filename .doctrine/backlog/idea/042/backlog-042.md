# IDE-042: Bring EWM-style desktop actions into Emacs

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## What prompted this

EWM makes native desktop apps available through familiar Emacs commands. Orrery
already lets Emacs share a project context with terminals and browsers. A thin
Emacs client could combine those strengths by giving buffers and desktop
windows a common place to switch, and by letting project commands run in the
frame the user actually meant to visit.

## What each approach buys

- **EWM makes apps into Emacs buffers.** The usual buffer commands can switch
  between a file and an app or put them side by side. `display-buffer-alist`
  can match a surface by title or app ID. Emacs describes its split geometry
  and EWM's compositor draws the surfaces into it.
- **EWM integrates desktop commands with the Emacs command loop.** Selected
  global keys can dispatch Elisp from an external app. Temporary keyboard
  capture lets Emacs read a prefix or minibuffer and release focus afterward.
  The app launcher uses `completing-read`. `ewm-edit` can round-trip a
  supported Wayland text field through a real Emacs buffer.
- **EWM uses Emacs persistence.** `desktop-save-mode` saves editor and app
  placement together. A saved app slot can relaunch its app and match a
  returning surface. Bookmarks reuse the launch record. App contents depend
  on the app's own restore. Restarting the Emacs process also restarts the
  compositor and closes its Wayland connections.
- **Orrery gives the same live Emacs frame multiple places in the desktop.**
  Attach it to two task contexts and give each occurrence its own placement.
  The control socket exposes context and window IDs, attributes, commands and
  subscriptions. River retains open surfaces during an Orrery restart, and
  Orrery restores their arrangement. SLY is available for live development.
  The current config already cycles Emacs frames in a context and launches
  project-root Dired, find-file and Consult ripgrep commands.

## Prototype candidates

1. **Start with the project frame and command lifetime in IMP-235.** Try a
   reusable frame keyed by project, then run find-file or ripgrep in that
   exact frame each time the key is pressed. The find-file binding can
   currently return to a tagged frame after its prompt ends. Ripgrep already
   starts a fresh search and closes its temporary frame on quit. Dired has a
   useful precedent for a role with a real lifetime. Its Emacs hook clears
   the role when the frame stops showing Dired under the project's root.
   Try the frame reuse in config and check both completion and cancellation,
   including with multiple Emacs frames open.
2. **Try an Emacs window picker, then a combined picker.** Start with
   `orrery-switch-window` using the socket's window query and
   `focus-window`. Show app, title and context and select by window ID.
   Then try a Consult command with buffers and Orrery windows as separate
   sources in one minibuffer. Commit desktop focus on selection so moving
   through candidates keeps the current context in place. Check duplicate
   titles and switching to a window held by another context. Treat reattaching
   an orphan as its own action.
3. **Try desktop destinations as Emacs bookmarks.** A bookmark such as
   “Orrery Dired” can use a project and role to find a live frame, or invoke
   its configured launcher. Resolve the destination afresh on each jump, so
   a bookmark works after a window is closed. The config's tagged-window
   helper already provides the focus-or-launch operation.
4. **Try context following once the client has a consumer.** Subscribe to
   the snapshot and `context_switched` events. Use a context's project
   attribute to select an Emacs tab or perspective in a mapped frame.
   Start with an opt-in, one-way mapping and check rename and reconnect.
   QUE-002 specifies the Emacs socket client, and RFC-001 proposes a
   coordinator for the cross-tool mapping.

The picker, frame commands and bookmarks can use today's socket and Elisp.
Drawing app surfaces inside Emacs splits or providing EWM's general text-field
round trip would cross into compositor integration. Revisit field editing if
a particular target app gives it a concrete use.

## Evidence and related work

Source comparison of the local EWM checkout at
`9c5325e0fa3977b9577bad2b51acacae59a6ddc7`. EWM was inspected in source.

- EWM surface policies and layout in
  `lisp/ewm-surface.el:121` and `lisp/ewm-layout.el:123`.
- EWM command capture, launcher and edit buffer in
  `lisp/ewm-input.el:335`, `lisp/ewm-commands.el:276` and
  `lisp/ewm-text-input.el:270`.
- EWM desktop and bookmark restore in `docs/session-restore-design.md`
  and `lisp/ewm-session.el:239`.
- Orrery [contexts](../../../../docs/contexts.md),
  [control socket](../../../../docs/control-socket.md) and
  [session management](../../../../docs/session.md).
- Local prototypes in `~/.config/orrery/projects.lisp` and
  `~/.config/orrery/bin/orrery-dired.el`.
- [IMP-235](../../improvement/235/backlog-235.md) tracks command and role
  lifetime after [SL-052](../../../slice/052/slice-052.md).
  [QUE-002](../../../knowledge/question/002/record-002.md) describes the
  Emacs client and [RFC-001](../../../rfc/001/rfc-001.md) describes the
  cross-tool mapping.

## Config trial · 2026-12-24

Super+e b opens Noctalia's rows picker from any application. Enter visits a
particular view, focuses an ordinary desktop window or displays an undisplayed
buffer here. Tab offers the other placements. Show uses a paired local frame;
Bring attaches the whole frame and keeps previous memberships. With no paired
frame here the default opens a tagged frame via the project's existing
emacsclient launcher. A missing or busy Emacs leaves a desktop-only list.

In Emacs, M-x orrery-switch-window offers focus on RET and Show alongside
through Embark (a). The latter attaches the target to the paired editor's
context, leaving its other memberships in place. Placement follows normal
insertion policy. A layout can hide a neighbour.

Sources: ~/.config/orrery/desktop.lisp, bin/desktop-picker, bindings.lisp,
and ~/dev/orrery.el/{orrery-switch.el,switch-test.el,switch.md}. All WM calls
use the public command table. The launch token follows the existing Dired
config precedent. The editor extension uses private helpers of its own
adapter for live IDs, snapshots and frame matching.

Headless River with a disposable Emacs daemon exercised two simultaneous
views of one buffer, remote visit, show here, bring, fresh paired frame,
ordinary window focus, editor-unavailable fallback and attachment preserving
memberships. Eleven ERT cases passed. The installed Noctalia panel and the
daily-use choice of defaults still need a human trial. Untagged frames need
manual pairing for precise visits. A shown pin can win the selected base
occurrence (ISS-078, IMP-237). The adapter reports the mismatch.
