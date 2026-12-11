# IDE-009: Structure observability: ambient chrome that shows the tree, and tools to interrogate it on demand

## Problem

The layout tree carries state the user cannot see. i3 has the same fault: a
split or a nested container exists but nothing on screen shows it, so the next
command surprises. Orrery is probably worse today, because it draws less
chrome. (Author, 2026-12-05, SL-009 design.)

## Idea

Two kinds of visibility. The forms are not decided; the aim is to do better
than i3.

- **Ambient.** Subtle chrome that shows structure all the time, for example
  marks for container bounds or nesting depth.
- **On demand.** Tools to interrogate the structure: a tree display, a mode
  with hover states, others to be found.

## Drawn names must be typeable

Added from `docs/GLIVER-VS-ARGEN.md` §3, re-read 2026-12-05.

Any identifier this draws — a container's position, a window's stack number, a
container id — should be one a command accepts, so what the user sees and what
the user can type are the same vocabulary. gliver does this once, well: the
numbers in its tab indicator are the numbers `window-pull-by-number` takes.

After DEC-090 an id is an opaque object (a 7-character nanoid) and the minter
owns the format. A tree display therefore has to decide what it shows: the id
itself, a short display form, or a positional path — and if the display form is
meant to be typed (into a command, a REPL form or the control surface,
IMP-056), then the reader that accepts it must exist too. Decide the display
form here; do not invent a second naming scheme beside the ids.

## Relations

- IDE-001 lists WM-drawn overlays; this item adds "show the structure" as
  their purpose.
- IMP-056 (control surface) is the other consumer of a typeable name.
- SL-008 (container selection) draws one container's outline; SL-009 gives
  containers ids that a tree display can name.
- RFC-004 T9/T6 and ISS-029: a display cannot disambiguate what the values do
  not. `edited-tree` returns a tree and nothing else (`cell.lisp:115-123`), so a
  tree display can show structure but cannot say why an operation did nothing —
  the same principle as typeable names, at the producer end.
- IDE-010 depends on this: once structure is visible, auto-collapse may not
  be needed.

## Prototype in config: `show-tree` (2026-12-08)

The "on demand" form exists as a config prototype in the user's
`~/.config/orrery/init.lisp` (PRD-003, "Prototype in config, promote what
works"). `(show-tree)` prints the current context's tree from the REPL, and
`(show-tree 5)` prints the fifth context's. Each container shows its rule,
params and weight. Each window shows its app id, title and id, and `*` marks
the focused one. It is read-only and runs on the WM thread through
`call-in-wm`.

It reaches into `orrery.model` with `::` four times. Three of those names
(`container-rule`, `rule-params`, `container-children`) are already exported
by the facade, so those qualifications are unnecessary. One is a real gap
(DEC-223): `container-p`, which the facade does not export. With a public way
to walk a context's tree, it is an input to CHR-030 and CHR-029.

It shows ids in full. The display-form decision above (what is drawn and
typed) is still open.

## Promoted: the `tree` query (2026-12-11)

The "on demand" form became a shipped query rather than a config prototype.
`defquery tree` (`src/commands/queries.lisp`) serves SPEC-001's `tree` entry:
`$ orrery tree`, `$ orrery tree web`, `$ orrery tree 3`, `$ orrery tree @c4`,
and `$ orrery --json tree` for objects. Each item carries `depth`, `kind`
(`context`, `container` or `window`) and `text`, its own line, since the line
renderer carries only a text field and `bin/orrery` stays dumb (DEC-119). The
config's `tree-lines` is retired; `show-tree` is now a three-line printer over
the query, so the REPL and the CLI cannot disagree.

Marked gaps:

- The config still reaches `orrery.commands::tree`, because the facade does not
  export the queries. Exposing a query name publicly is the outstanding
  extension point (DEC-223); `contexts`, `windows` and `commands` have the same
  gap today.
- The display-form decision below is untouched: `text` shows ids in full.
- `text` is a rendering, so `--json` carries no structured rule, params or
  weight. A structured field set would be a second projection of the same
  numbers, and the line renderer could not carry it; leaving it out keeps one
  shape for both surfaces.

## A key that toggles a tree view (2026-12-11)

The "on demand" form now has a concrete shape to decide: a key that shows the
current context's tree on screen, toggled, rather than a form typed at the
REPL. Two surfaces, and they are not the same feature:

- **Orrery draws it.** A `chrome-item` placed at `:screen x y`
  (`src/model/chrome.lisp` already admits a screen origin) and a toggle command
  holding it in the desired set. One item a tree line, `(:text …)` per line.
  Cost: a surface whose content is not derived from the plan, a refresh policy
  when the tree is edited, and the focus/seat question. Pays: no dependency,
  always available, styled with the rest of the chrome.
- **The shell shows it.** Noctalia is the user's shell and already hosts
  orrery's pickers (`orrery windows | noctalia dmenu`). A popup over
  `orrery tree` is a config prototype and, if the lines are pickable, a
  navigator: select a window line and `orrery focus-window @id`. Cost: whatever
  a non-picker popup surface can do in noctalia, which is the open question
  (IDE-026 is the plugin path; `noctalia dmenu` wants a selection).

The picker form marks one gap. A tree line is **not** a picker line: `tree`'s
`text` field carries `@id` mid-line, and the final field is the weight mark, so
nothing conforms to DEC-178 ("the designator is the last tab-separated field").
Prototype by extracting the id from the selection; to promote, the `tree` query
would gain a designator column for window items — cheap, but it makes `text`
and the picker line two renderings of one item, which the query deliberately
avoided.

## Prototype in config: `pick-tree`, a noctalia popup (2026-12-11)

The shell surface, tried first (§ above). `Super+Shift+t` runs

    orrery --json tree | jq -r '.[] | .text + "\t@" + .id' | noctalia dmenu |
    orrery focus-window -

so the popup shows the shipped lines and a picked window line focuses that
window. Landing it needed one source change: **every `tree` item carries `id`**
— the context's, a container's or a window's — so a caller acts on an item
without parsing `text`. The line is unchanged (SPEC-001 now says so, and a
socket test pins it: no designator column in the lines mode).

Gaps it marks:

- **No command takes a container id.** The popup lists containers and the
  context, and picking one refuses: selection naming a container by id is
  IMP-058, and the command that would consume it is IMP-076/DEC-248's. So the
  tree is only half pickable, and the half that is not is the interesting one
  for navigation.
- **It is not a toggle.** Nothing holds it open across tree edits, and there is
  no state to turn off; each keypress is a fresh snapshot. The orrery-drawn
  surface above is what would make it live.
- **The display form is still open.** `text` still shows ids in full, and the
  popup inherits that. What is drawn and what is typed stays undecided.
- No extension-point gap: the pipeline goes through `orrery --json`, so the
  config reaches nothing internal.

### Rows read as text only, without compact mode (2026-12-12)

The popup read badly: every row showed the tree line *and* a second, small line
with the same `@id`, because a line's subtitle is what follows its first tab.
The display form resolves further than § above allowed. noctalia 5.2.1
(`/workspace/noctalia`):

- The dmenu interface is `--prompt` and nothing else
  (`src/cli/schema_dmenu.h`), and the daemon takes the prompt as a header line
  and then candidate bytes (`src/launcher/dmenu_cli.cpp`), so no option can be
  given per call.
- Compact is global config — `shell.launcher.compact`, read in
  `LauncherPanel::syncLauncherListStyle` (`launcher_panel.cpp:2096`) — so
  turning it on for the tree turns it on for the attach pickers, which want
  their `app-id · title` subtitle.
- A row shows a subtitle only when not compact and the field after the tab is
  non-empty (`launcher_panel.cpp:380`). A tab-free line is therefore a
  one-line row by construction.

So the tab was never needed for display, and it duplicated the id: a window's
`text` already ends in `@id` (`src/commands/queries.lisp`), and the context's
text carries it mid-line. The prototype now pipes `.text` alone and recovers
the designator from the picked line:

    orrery --json tree | jq -r '.[].text' | noctalia dmenu |
      grep -o '@[^ ]*' | tail -1 | xargs -r orrery focus-window

Recovering the id by pattern has one trap, and it cost a round: **a window id
is a nanoid, not a number.** `+id-alphabet+` is `23456789abcdefghijkmnpqrstuvwxyz`
and ids are seven of them (`src/model/ids.lisp`), so a picker line reads
`@d7r6x55`. Contexts are the numbered ones (`@3`), which is what makes a
numeric pattern look right and silently match nothing; `xargs -r` then runs no
command at all, so a pick does nothing and says nothing. The pattern is `@` and
what follows up to the next space, taken **last** in the line: the id comes
after the quoted title, which may itself hold an `@`.

Confirmed working 2026-12-12: a picked window line focuses that window.

Gap it marks, beyond the container half: **no per-picker display control in
noctalia.** Every dmenu row also carries a `terminal` glyph
(`dmenu_stdin_provider.cpp`), so rows are never purely text; and the id is
recovered by pattern, which is the fragility a `--compact` flag on `noctalia
dmenu` (carried over the socket, applied while the scoped provider shows) or a
launcher plugin (IDE-026, IMP-139) would remove — and the id column a
promoted `tree` picker line would make unnecessary (§ above).
