# Notes SL-055: Command-backed picker previews prototype

## Produced

Code change `oxvyyqvu` (`9d627cf6`) in the isolated jj workspace
`.worktrees/imp-226-preview`. The user agreed to the prototype sketch on
2026-12-24. The rows preview request and JSON reply extend existing picker
machinery, including its capture script and 120 ms settle. Text is drawn with
Noctalia's monospace font in a bottom-following scroll. The preview source is
invoked also on rows refresh ticks, with the current preview retained until
the replacement arrives. Action rows retain the original session's preview.
Close invalidates outstanding captures and removes picker-owned images.

The trial opener and config-side adapter live beside this note. The opener
must target a Noctalia instance loaded from the prototype plugin source.
The deployed plugin source and user's actual config are untouched; a live
trial and the promotion decision remain.

## Evidence

- Real installed zmx 1.0.2, isolated ZMX_DIR: created a scratch session, ran
  `echo preview-real-zmx`, and observed that the adapter's history text
  contained the marker. Session retired. The installed command supports
  bounded `--scrollback`.
- Private headless River/Noctalia 5.8.0 at 1920x1080, separate runtime,
  config and state. A real foot window tagged `zmx=attached.1`, synthetic
  detached-history source, and actual plugin from the prototype workspace.
- Evidence screenshots in `.doctrine/state/slice/055/`:
  - `selected.png`: keyboard selection moved from detached session row to
    attached row; the real terminal was captured in the right pane.
  - `detached-final.png`: plain text after correcting initial centered and
    narrow label rendering by giving the label explicit width and alignment.
  - `refreshed.png`: changed the fixture's history while the detached row
    remained selected; the new text appeared on a refresh tick.
  - `stale.png`: selected a new row while the old preview command slept;
    after the old command finished, the selected row's text remained visible.
  - `actions-final.png`: Tab opened actions, preserving the session's preview.
  - `fallback.png`: actual capture of an invalid identifier failed, and
    fallback text appeared.
  - `tree.png`: the original tree picker captured the same real terminal.
- Closing the preview panel removed its owned JPEG files after callbacks ran.
  The private compositor and scratch terminal have been terminated.
- Final `just gate` passed (31,150 unit checks, every Luau test including the
  five new preview checks, and zero lint warnings). Unit time 10.5 s, over
  its 5 s reporting budget. Shellcheck passed for both prototype scripts.
- Full `just perturb` succeeded with a private writable XDG_RUNTIME_DIR.
  Units 31,150 checks passed, integration 220 tests and 1,637 checks passed.
  Unit time 10.6 s (over the 5 s reporting budget), integration 16.2 s
  (within 25 s). Initial attempts used the host read-only runtime directory
  and were interrupted after River AddSocketFailed; a private runtime
  resolved that environmental dependency. Full final log in the state directory.

## Deliberate rough edges

The attached terminal is scaled to fit 800 logical pixels like a tree
capture; the 1920 px wide test window's text was quite small. The plain
monospace preview was legible at 13 px. QUE-017 captures choosing between
these forms for attached terminals. ANSI colours in fallback text, file
picker migration, and a live trial with the user's usual terminals remain
outside this prototype. Current zmx attachment mapping uses the `zmx`
window attribute; sessions without a tagged window get history.

## Reviewer's brief

Inspect correctness of the new request/reply contract, ownership of generated
versus source-owned image paths, async selection and close guards, action
list context, and whether the content is sufficiently readable for live use.
The pure contract checks and private visual captures are evidence of the
prototype; a live user trial will settle its design.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-24 · started · 9d627cf6

### Produced

- SL-055 — picker prototype, adapter and trial opener; code `9d627cf6`
- IMP-226 — prototype evidence and remaining work captured

### Learned

- QUE-017 — real capture exposes the attached-terminal readability tradeoff

### Open

- DEC-473 — scope and shape of the experiment
- QUE-017 — live readability and source preference
