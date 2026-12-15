<!-- doctrine:section sec-1 -->
## What changes, and where the boundary sits

A **pad** is a named context drawn above the workspace when the user summons
it. orrery saves its arrangement to a file so that a restart can put it back.
Today the file keeps every pad and its windows, but not which pad is *current*
or whether it is *shown*. After a restart no pad is drawn.

This slice saves those two facts, and whether the keyboard was in the pad, and
restores them.

| before the restart | after it, today | after it, with this slice |
|---|---|---|
| pad shown, keyboard in it | no pad drawn, keyboard on the workspace | pad shown, keyboard in it |
| pad shown, keyboard on the workspace | no pad drawn | pad shown, keyboard on the workspace |
| pad current but hidden | no pad is current | pad current and hidden |
| no pad current | no pad is current | the same |

The data follows the path the rest of the restart state already takes:

```mermaid
flowchart LR
  wm["WM fields<br/>wm-current-pad<br/>wm-pad-shown-p<br/>primary seat's layer"] -->|state-snapshot| snap["snapshot<br/>:pad"]
  snap -->|"snapshot-equal says changed"| file["file body<br/>:pad, format 4"]
  file -->|"decode: malformed refuses"| saved["saved-state<br/>:pad"]
  saved -->|"restored-pad: dangling repairs"| built["built-restore<br/>pad context, flags"]
  built -->|install-restore| wm2["WM fields, then<br/>the primary seat's keyboard"]
```

The pure steps (equality, encoding, decoding, repair) are in
`src/model/restart-state.lisp`. Reading and writing WM state is in
`src/wm/restore.lisp` (ADR-003). Nothing changes in how a pad is summoned,
hidden or drawn, or in how the saver writes.

Out of scope: keyboard focus on the pinned context after a restart (DEC-261
stands), visibility flags for other layers (IMP-127), several outputs
(IMP-004), and migration code. A format-3 file starts fresh once (DEC-194); the
user's live file is edited by hand first (CHR-041).

<!-- doctrine:section sec-2 -->
## The saved pad

### One value, the same in memory and in the file

The body gains one required key, `:pad` (DEC-290):

```lisp
(:orrery-restart-state :format 4 :session (...))
(:contexts (...) :windows (...) :focus (...)
 :pad (:id "k3m9q2x" :shown t :keyboard t))     ; or :pad nil
```

`:id` names the current pad's context and `:shown` says whether it is drawn.
`:keyboard` says whether the primary seat's keyboard was in it. `nil` means no
pad is current, so a shown flag without a pad cannot be written.

`snapshot` and `saved-state` each gain a `pad` slot that holds this same value.
It is plain data, so there is no struct for it and no conversion:
`encode-restart-state` writes the slot and `decode-body-form` stores what it
checked. `focus` already works this way in `saved-state`.

`+restart-state-format+` becomes 4. No migration code is written.

### Taking the snapshot

`state-snapshot` reads the two WM fields and the primary seat:

```lisp
:pad (let ((pad (wm-current-pad wm)))
       (and pad
            (list :id (context-id pad)
                  :shown (wm-pad-shown-p wm)
                  :keyboard (eq (context-cell pad)
                                (seat-stored-cell (primary-seat wm))))))
```

Each seat has a pointer to the cell it last took the focus in. `active-cell`
reads it, but answers the previewed window's cell while a window switch is
pending. A preview is not saved, so `seat.lisp` gains `seat-stored-cell`, which
reads the pointer alone and answers `nil` without a seat. It is the counterpart
of `seat-stored-history`, which supplies the saved focus. Hiding a pad already
clears a pointer to it (DEC-284).

The focus history cannot replace `:keyboard`. Focus window A in the workspace,
summon a pad, focus B in the workspace, then close B. The keyboard goes to A,
but the newest history entry left is the pad's.

`snapshot-equal` also compares the two `pad` values with `equal`. This matters:
`publish-state` hands a snapshot to the saver only when `snapshot-equal` finds a
difference (DEC-196), and hiding a pad can change nothing else in the snapshot.
Without the comparison the file would keep the old value until an unrelated
change.

### Malformed: the file is refused

`pad-problem`, beside `focus-problem`, answers a problem string or `nil`. A
problem refuses the whole file, as every other decoding problem does (DEC-291).

```lisp
(defun pad-problem (pad)
  (cond ((null pad) nil)
        ((fields-problem pad '(:id :shown :keyboard) "current pad"))
        ((not (valid-id-p (getf pad :id)))
         (format nil "the current pad id ~S is not a minted id" (getf pad :id)))
        ((not (boolean-p (getf pad :shown)))
         "the current pad's shown flag is not a boolean")
        ((not (boolean-p (getf pad :keyboard)))
         "the current pad's keyboard flag is not a boolean")))
```

`fields-problem` already refuses a value that is not a list, and a missing,
repeated or unknown key. The id is a reference to a context, so it is not
registered among the file's unique ids.

A hidden pad with the keyboard is never written, but the reader accepts it: the
pad comes back hidden, and only a shown pad can take the keyboard.

### Dangling: the pad is dropped, with a note

A well-formed id may still name no pad that came back: no context has it, it is
a workspace or the pinned context, or it is a nameless pad that
`partitioned-contexts` turned into a workspace. `restored-pad`, beside
`partitioned-contexts`, decides this from the saved value and the pads that
function returned:

```lisp
(defun restored-pad (pad pads)
  "PAD, a saved state's, honoured against PADS, the saved-contexts restored as
pads: (values pad note). PAD itself when one of PADS has its id; else NIL, with a
note unless PAD is NIL."
  (let ((id (getf pad :id)))
    (cond ((null pad) (values nil nil))
          ((find id pads :key #'saved-context-id :test #'equal)
           (values pad nil))
          (t (values nil
                     (format nil "the current pad ~A is not a restored pad; ~
                                  no pad is current" id))))))
```

So its answer always satisfies the rule the WM fields document: shown only with
a current pad.

<!-- doctrine:section sec-3 -->
## Restoring the pad

### Build

`build-restore` calls `restored-pad` after `partitioned-contexts` and reports
its note with the others, as `restart state: NOTE`. It then finds the built pad
context by id. `built-restore` gains three slots: `pad`, a built context or
`nil`, `pad-shown-p` and `pad-keyboard-p`. Its constructor takes its arguments by
position. With seven that is easy to get wrong, so it becomes a keyword
constructor. The build still writes nothing but the minter.

### Install

`install-restore` already replaces the contexts and overlays in step 6, and sets
the three pad fields to `nil`. It now writes the built values to two of them:

```lisp
(setf (wm-contexts wm) (built-restore-contexts built)
      (wm-overlays wm) (built-restore-overlays built)
      (wm-current-pad wm) (built-restore-pad built)
      (wm-pad-shown-p wm) (built-restore-pad-shown-p built)
      (wm-pad-summoner wm) nil)
```

It does not go through `summon-pad` or `(setf pad-shown-p)` (DEC-295). Those
settle seats whose focused or previewed window the operation moved or hid
(DEC-284). No window is adopted before the install, so there is nothing to
settle. The summoner stays `nil` because only a window claim reads it, and the
next line drops every claim.

A pad summoned while orrery was still starting is replaced by the saved value,
including by `nil`, as today.

### The keyboard

Only the primary seat's focus history is restored. Its pointer is empty after a
restart, so the keyboard starts on the workspace. When the saved pad had the
keyboard, step 7 now ends by giving it back (DEC-296). With `primary` the
primary seat, after `replace-stored-history`:

```lisp
(when (built-restore-pad-keyboard-p built)
  (resume-pad-focus wm primary))
```

```lisp
(defun resume-pad-focus (wm seat)
  "Return SEAT's keyboard to WM's shown pad, leaving its history as restored;
change nothing when no pad is shown or SEAT has no focus there (DEC-296)."
  (let* ((pad (shown-pad wm))
         (cell (and pad (context-cell pad))))
    (when (and cell (seat-focus seat cell wm))
      (setf (seat-stored-cell seat) cell))))
```

It writes the pointer alone. `(setf seat-focus)` would also raise the pad's
window to the head of the history, and the saved order must survive a restart
(REQ-054). The two can differ: after a close, the keyboard can be in the pad
while the newest entry is a workspace window. `seat.lisp` therefore gains the
writer `(setf seat-stored-cell)` beside the reader. Restore is its one caller.

With the pointer on the pad, `keyboard-focus` answers the seat's most recent
window there. The restored history holds only windows that came back, and
`seat-focus` leaves out those the cell does not own, so a tile saved in a pad,
which is never drawn (DEC-257), does not take the keyboard. It reads ownership,
not the stored plan, so it works before the first arrange. Step 7 already makes
`send-focus` state the focus to river again, and no later step of the sequence
moves the pointer: windows that opened while no orrery ran are adopted without
taking the focus.

| saved state | keyboard after the restart |
|---|---|
| pad shown, keyboard in it | the pad, on its most recent window that came back |
| the same, but none of its windows came back | workspace; the pad is shown, empty |
| the same, but the only window that came back is a tile, which a pad does not draw | workspace |
| pad shown, keyboard on the workspace | workspace |
| pad current but hidden | workspace |
| no primary seat when the restore is applied | no focus is restored, as today |

On the workspace, focus already skips a window the shown pad also holds
(`owned-windows`), so no rule is added there.

This is not a summon. DEC-283 gives a summoned pad the keyboard because a seat
asked for it. A restart has no such request. It puts the keyboard back where it
was.

<!-- doctrine:section sec-4 -->
## Verification

Each rule is tested at the lowest level that can show it. No shipped default is
added or read, so the default-perturbation run gains no row (STD-001, POL-002).

### File format (`t/restart-state.lisp`)

- A shown pad, a hidden current pad and no pad each survive encoding and
  decoding.
- A body without `:pad` is refused.
- Each malformed value is refused: not a list; a missing, repeated or unknown
  key; an id that is not a minted id; a shown or keyboard flag that is neither
  `t` nor `nil`.
- A `:pad` id equal to a context's id is not reported as a repeated id.
- `restored-pad` answers the saved value for a restored pad. It answers no pad,
  with a note naming the id, for an unknown id, a workspace, the pinned
  context and a nameless pad.
- Snapshots that differ only in the current pad, or only in one of its flags, are
  not equal.
- The format number test expects 4, and its name says so.

### Restore (`t/restore.lisp`)

- A saved shown pad comes back current and shown, and a hidden one current and
  hidden. Neither has a summoner.
- A dangling id comes back as no pad, hidden, with one report line naming it.
- The snapshot says the pad had the keyboard when it did. It says it did not
  after B is closed in the sequence in § Taking the snapshot, and while a switch
  only previews a pad window.
- The keyboard goes where the table in § The keyboard says, one test per row. The
  closed-window sequence is saved and restored too: the keyboard is on A. So is
  its mirror: the pad's focused window closes, and the keyboard stays in the pad.
  Both assert that the restored history has the saved order.
  One more covers a window that both the workspace and the shown pad hold: the
  workspace skips it when choosing its focus.
- Hiding the pad after the restore returns the keyboard to the workspace.
- A hide with no other change publishes a new snapshot.
- The two existing tests that expect no pad after a restore keep that
  expectation, since their files have `:pad nil`.

### Real restart (`t/restart-headless.lisp`)

`the-arrangement-survives-a-restart` gains a shown pad holding a floating window
with the keyboard. `recorded-arrangement` records the window and the context id
`keyboard-focus` answers, in place of the workspace's own focus.

That shows only where orrery believes the keyboard is. The test also types a key
after the restart and finds it in the pad's window. river keeps its keyboard
focus while no orrery runs, so the pad's window must lose the focus before the
stop. Otherwise the key would arrive there even if orrery never asked for it:

```mermaid
sequenceDiagram
  participant T as test
  participant O as orrery
  participant R as river
  participant F as state file
  T->>O: arrange; send-to-pad, show-pad
  O->>F: pad shown, keyboard in it
  T->>F: copy the file
  T->>O: focus a workspace window
  O->>R: focus that window
  T->>R: type "a"
  Note over T,R: "a" reaches the workspace window
  T->>O: stop (the saver writes a last file)
  T->>F: put the copy back
  T->>O: start
  O->>R: focus the pad's window
  T->>R: type "b"
  Note over T,R: "b" reaches the pad's window
```

`a-restart-into-an-empty-context-takes-the-keyboard-from-the-hidden-window`
already works this way for the opposite case. Both windows that receive keys come
from `spawn-recording-window`, inside `with-session-directory`, which keeps their
files across the restart. Each arrives as a tile in the workspace; `send-to-pad`
floats the pad's one and moves it. No second headless run is added.

### Fixtures

In `t/fixtures/restart-state.lisp`, `body-literal`, `saved-state-of`,
`saved-state-form` and `snapshot-of` carry `:pad`, defaulting to `nil`.
`snapshot-with` keeps the pad of the snapshot it copies; the equality tests build
on it, and it would otherwise drop the pad without a sign. In
`t/fixtures/restore.lisp`, `saved-state-named` takes it, and a docstring that says "format 3" is
corrected.

Three tests write a body by hand: for contexts and for windows that are not a list
(`each-context-check-is-made`, `each-window-check-is-made`), and for a missing focus
(`the-body-must-hold-each-key-once`). They gain `:pad nil`, or they would be refused
for the missing key instead.

### Gates

The unit and integration suites, lint with no warnings (POL-001), and
`just perturb` (POL-002).

<!-- doctrine:section sec-5 -->
## Code impact and governance

### Code impact

| path | change |
|---|---|
| `src/model/restart-state.lisp` | format 4; a `pad` slot in `snapshot` and `saved-state`; `pad-problem`; `restored-pad`; encode, decode and `snapshot-equal` |
| `src/wm/restore.lisp` | `state-snapshot`, `built-restore`, `build-restore`, `install-restore` and their docstrings; `resume-pad-focus` |
| `src/wm/seat.lisp` | `seat-stored-cell` and its `setf` |
| `src/wm/context.lisp` | the comment that says restore clears the pad fields |
| `src/packages.lisp` | the new names, for `orrery.wm` and the tests |
| `t/restart-state.lisp`, `t/restore.lisp`, `t/restart-headless.lisp` | the tests above |
| `t/fixtures/restart-state.lisp`, `t/fixtures/restore.lisp` | `:pad` in the literals |
| `t/pads.lisp`, `t/fixtures/wm.lisp` | `seat-stored-cell` in place of the test helper `stored-active-cell` |

### Governance this design relies on

- DEC-290, DEC-291, DEC-295 and DEC-296, made for this slice.
- ADR-002 (the WM thread owns the state) and ADR-003 (pure decisions below,
  appliers above).
- DEC-194 (a shape change bumps the format), DEC-196 (publish only on a change)
  and DEC-262 (repair what is sound but cannot be honoured).

### Governance owed at reconcile

- SPEC-004: what is saved, the file grammar, format 4 and its history, the
  malformed and repaired lists, install steps 2 and 3, the concern about direct
  writes, the open question on the shown pad, and its interaction note with
  SPEC-003.
- REQ-054: the keyboard starts in the shown pad when it was there and a window
  that pad owns came back with a saved focus entry, on the most recent such
  window. In every other case it starts in the current context's cell, as now.
  The promise that the saved history survives is unchanged.
- REQ-055: an id in `:pad` that names no restored pad comes back as no pad,
  hidden, with a note.
- SPEC-003: restore writes the pad fields rather than clearing them; the open
  question on which pad is shown after a restart.
- SPEC-006: `seat-stored-cell` among the readers, and its `setf` among the
  writers, which restore uses.
- DEC-285 and DEC-261: a note each. The shown pad is now saved, and a restore
  can land in a shown pad.

### Before the user reloads

CHR-041 rewrites the live session's file to format 4. Skipping it costs one
fresh start.

