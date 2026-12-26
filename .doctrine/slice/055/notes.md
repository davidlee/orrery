# Notes SL-055: Command-backed picker previews prototype

## Produced

The picker prototype was developed in `.worktrees/imp-226-preview` and
shipped to stable at `d23d34f2`. The user agreed to the prototype sketch on
2026-12-24. The rows preview request and JSON reply extend existing picker
machinery, including its capture script and 120 ms settle. Text is drawn with
Noctalia's monospace font in a bottom-following scroll. The preview source is
invoked also on rows refresh ticks, with the current preview retained until
the replacement arrives. Action rows retain the original session's preview.
Close invalidates outstanding captures and removes picker-owned images.

The regular zmx picker uses the wide panel from the home config. Its
source picks the most recently focused capturable window using a zmx
attribute or the recognised Ghostty title, with scrollback as a fallback.
A ▣ beside the project indicates an existing window. A single query on
each list refresh supplies the window associations. The three config files
are committed in the home dotfiles repository at `aaf5598c`.

Command previews use an 800 logical pixel viewport. Short and long lists,
images, and scrollback share its height. The tree and window picker keep
their existing sizing.

The trial's scripts, `zmx-preview` and `open-zmx-preview`, were removed from
this folder at reconcile (RV-312 F-6). The live one is
`~/.config/orrery/bin/zmx-preview`.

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
- The user confirmed the live zmx preview worked. The live query returned
  a capture target for the attached session and the helper captured it.
- In the taller 1920×1080 private trial, image, text, list refresh and actions
  all measured 945 px for the whole panel. Screenshots are under
  `.doctrine/state/slice/055/height/`.
- Promotion of `d23d34f2` passed the gate, 220 integration tests with
  1,637 passing checks, and the user's config compatibility check.
- The open-window mark was verified in a private Noctalia session with
  tagged, title-matched and detached rows. The staged config passed its
  compatibility check. The live query later returned nine associations.

## Deliberate rough edges

The attached terminal is scaled to fit 800 logical pixels like a tree
capture; the 1920 px wide test window's text was quite small. The plain
monospace preview was legible at 13 px. QUE-017 captures choosing between
these forms for attached terminals. ANSI colours in fallback text and file
picker migration remain follow-ups under IMP-226. The title fallback
recognises the exact session name in the zmux title. A window with neither
an identifying title nor a zmx attribute falls back to history.

## Reviewer's brief

Inspect correctness of the new request/reply contract, ownership of generated
versus source-owned image paths, async selection and close guards, action
list context, and whether the content is sufficiently readable for live use.
The private visual captures and live user confirmation support the
current config. The facade still lacks a window association and recency
query that could replace the config's lower-layer reads.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-26 · audited (RV-312) · 27e33d4a

### Produced

- SL-055 — shipped command-backed preview and stable viewport at `d23d34f2`
- IMP-211 — open-window marker and wider picker in dotfiles `aaf5598c`
- IMP-226 — live capture and release verification recorded
- RV-312 — audit; three fixes at `27e33d4a`

### Learned

- QUE-017 — answered: screenshot by default, Ctrl+T for text (IMP-249)

### Open

- IMP-253 — the preview's guards as a tested pure module
- IMP-226 — project-file preview migration
