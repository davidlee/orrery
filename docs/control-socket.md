# The control socket and the `orrery` CLI

orrery listens on a Unix socket, so anything that can connect to it can drive
the window manager: a shell script, a launcher, a bar, another editor. It
offers orrery's commands, the same ones keys are bound to, along with queries
that list contexts, windows, displays and key bindings, and say which tiers are shown.

Most of the time you'll use the `orrery` command-line client and never touch
the socket directly.

## The CLI

```sh
orrery NAME [ARG…]         run a command, or print a query's items one per line
orrery --json NAME [ARG…]  print the reply's value as JSON
orrery NAME [ARG…] -       replace the final "-" with one line read from stdin
```

`orrery commands` lists everything the socket offers. The client itself knows
none of it. It's a small `sh` script over `jq` and `socat` that sends what you
type, so a command you define a minute ago works straight away.

The `-` form exists for pickers:

```sh
orrery contexts | noctalia dmenu | orrery switch-context -
orrery windows  | noctalia dmenu | orrery focus-window -
orrery windows  | noctalia dmenu | orrery attach-window -
orrery orphans  | noctalia dmenu | orrery attach-window -
```

This works because each line these queries print ends in a tab and an `@id`, and a
context or window argument reads only what follows the last tab. You can pass
the whole chosen line back without cutting it up. The fields before the id are
there for people: `title`, `app-id` for a window, and `name`, `position` for a
context. noctalia shows the first as the title and the rest beneath it.

A window can be in several contexts. A picker that lists it once for each can say which
one was chosen, by passing the context after the window:

```sh
orrery focus-window @k3x9f2 @sprry58
```

`orrery tiers` tells you which tiers of the display are shown, bottom to top:
the current context's floating windows, the pinned windows, and the focused display's current
pad.
Here the pinned windows are hidden, and there is no current pad:

```
$ orrery --json tiers
[{"tier":"floats","shown":true},{"tier":"pinned","shown":false},{"tier":"pad","shown":false}]
$ orrery tiers
floats	true
pinned	false
pad	false
```

`orrery outputs` lists the connected displays, left to right and then top to bottom,
the order `focus-output next` follows:

| field | value |
|---|---|
| `name` | its connector, such as `DP-1`, which names it to a command; last on the line |
| `description` | as the compositor gives it, null when it gives none |
| `x`, `y`, `width`, `height` | its place and size, in River's coordinates |
| `context` | the id of the context it shows |
| `held` | true when it is held on that context |
| `focused` | true for the focused display |
| `pad` | the id of the pad it shows, null when it shows none |

`show-tier`, `hide-tier` and `toggle-show-tier` take one of those three names, as
in `orrery toggle-show-tier pinned`. They take the name alone, not a whole line of
the query.

`orrery pads` lists the pads: first each one your config defines, in the order
defined, then each one made without a definition (by `send-to-pad`, say). Each
has its `name`, its `id` (null until the pad is made), whether it is `defined`,
whether the focused display shows it (`shown`), and the ids of its `windows`, on
every display. The pad commands
take the name, as in `orrery show-pad term`.

### Listing keys

`orrery keymap` lists what the root keymap binds now, your init file's keys
included. `orrery keymap resize-mode` does the same for a mode. Each line is a
heading, the keys, the command, its arguments and the first line of its
documentation, with a tab between them:

```
$ orrery keymap | grep 'Super+F[12]'
Layer	Super+F1	toggle-show-tier	floats	Hide TIER, as SHOW-TIER takes it, when it is shown, otherwise show it. Answers
Layer	Super+F2	toggle-show-tier	pinned	Hide TIER, as SHOW-TIER takes it, when it is shown, otherwise show it. Answers
```

With `--json`, each item has these fields:

| field | value |
|---|---|
| `heading` | the heading the keys are under, null when they have none; those come last |
| `keys` | an array of the keys bound to the command under that heading |
| `command` | the command's or mode's name, null for a key bound to a function |
| `arguments` | an array of the call's arguments, each as a string |
| `doc`, `summary` | the command's documentation and its first line, null when it has none |

A mode's cancel keys, space, Escape and Ctrl+g by default, aren't listed; the [`keymap` event](#the-events) has them. Nor are the
root keys that work in a mode defined with `:through t`. A keymap goes by
the name of its variable, asterisks included, as in
`orrery keymap '*switcher-keymap*'`.

| exit status | when |
|---|---|
| 0 | it worked; any warnings are on stderr, one per line |
| 1 | orrery returned an error; its name and message are on stderr |
| 1 | `-` was given and stdin was empty, as when you cancel a picker. Nothing is sent |
| 2 | no socket, or no reply in time |

A known fault: the client fails on an argument that starts with a hyphen, because `jq`
reads it as an option of its own. Send such a request over
[the socket](#the-protocol).

"In time" is `ORRERY_TIMEOUT` seconds: 10 by default, a decimal such as `2.5`
if you like, and at most 3600. A value it can't read is an exit 2 before
anything is sent.

The client also says who is asking, which [the event stream](#who-did-it) passes
on. It sends `ORRERY_ACTOR` as the request's `actor` if that is set. If it isn't,
and one of `CLAUDECODE`, `PI_CODING_AGENT` or `CODEX_VERSION` is, it sends
`agent`. Otherwise it sends nothing, and orrery takes the request for yours. Set
`ORRERY_ACTOR=agent` in the environment of any other program that acts on its own.

### Installing it

The Arch and Nix [packages](../README.md#install) install it as `orrery`, with the `jq` and
`socat` it needs.

In a checkout the client is `bin/orrery`. For daily use install the flake
package `orrery-cli` (`nix build .#orrery-cli`, or add it to your profile). It's
the same script with `jq`, `socat` and `coreutils` wrapped in, which matters
because a picker started by the compositor doesn't have your dev shell's
`PATH`.

### Finding the socket

A client finds the socket by `ORRERY_SOCKET`, or else by `WAYLAND_DISPLAY`. A program that
orrery starts inherits what it needs. One that D-Bus or systemd starts doesn't descend from
the session: an installed session [gives them both variables](session.md#what-the-session-publishes).
With your own river init command, do the same there, before orrery starts:

```sh
export ORRERY_SOCKET="$XDG_RUNTIME_DIR/orrery-$WAYLAND_DISPLAY.sock"
systemctl --user import-environment ORRERY_SOCKET
```

**Emacs** has `ORRERY_SOCKET` if you start it from orrery, or as a systemd user service once
the session has begun. A daemon that was already running, such as one that systemd started
as you logged in, does not. Restart it, or set the variable in it, with the path that
`echo $ORRERY_SOCKET` prints in a terminal of the session:

```elisp
(setenv "ORRERY_SOCKET" "/run/user/1000/orrery-wayland-1.sock")    ; your path here
```

[orrery.el](https://github.com/davidlee/orrery.el) reads that variable each time it
connects, and doesn't look at `WAYLAND_DISPLAY`.

### Window fields

Each item of `orrery windows` and `orrery orphans` has these fields:

| field | value |
|---|---|
| `id` | the window's id |
| `app_id` | the program's app id, null when it gave none |
| `title` | the window's title, null when it gave none |
| `identifier` | its foreign-toplevel identifier, null when river gave none; provisional, may change without notice |
| `pid` | the process id of its client, null when river gave none. River calls it unreliable: a process id can be reused, and several windows can share one |
| `width`, `height` | the size the client last reported, 0 until it reports one; provisional, may change without notice |
| `focused` | true when the current seat focuses it |
| `contexts` | the ids of the contexts holding it: the sequence in order, then the pinned context and the pads |
| `minimised` | the ids of the contexts where it is minimised |
| `fullscreen`, `maximised` | the ids of the contexts where it shows fullscreen, or maximised: orrery's toggle there, else what the program asked for. Fullscreen wins over maximised |
| `output` | the connector of the display that shows it, the one on top when several do; null for an orphan and for a window no display shows. With no display connected, windows of the one used last still name it |
| `attributes` | an object of the window's attributes, each a string or an array of strings; `{}` when it has none |
| `classifications` | an object of the window's [classifications](#classifications), classifier name to string; `{}` when it has none |
| `classification_sources` | an object of classifier name to source, what decided the classification; one with no source has no key here; `{}` when there is none |

Each item of `orrery contexts` has `recency`, its 1-based rank by recent use, 1
for the current context, and `embeds`, the ids of the contexts embedded in it;
both provisional, may change without notice. It also has `attributes`, an object
of the context's attributes, each a string or an array of strings; `{}` when it
has none. The keys are as written, not renamed. The picker line stays `name
position id`.

A context's `windows` and `embeds` join what it holds on every display, each id once.

`orrery contexts` lists the sequence. Given a context, it lists that one alone,
whichever its role: a name, a 1-based position, or `@id`. An `@id` reaches any
context, the pinned context and the pads included, and a pad also answers to its
name. A number names only a place in the sequence. An overlay has a null `position` and `recency`, and
`current` is false. A designator that names no context is `refused`.

```
$ orrery --json contexts work
[{"id":"sprry58","position":2,"recency":1,"name":"work","current":true,"windows":["c","d"],"embeds":[],"attributes":{"org.acme/Project":["acme","orrery"],"role":"editor"}}]
```

### Attributes

A window or a context can carry attributes: keys with a string, or an array of
strings, as the value. orrery keeps them and tells you; it gives them no meaning,
except for a context's `project`, the ID of its [project](#projects).
`set-window-attributes WINDOW JSON` and `set-context-attributes CONTEXT JSON`
merge a JSON object into the record:

```sh
orrery set-context-attributes work '{"role":"editor","tags":["a","b"]}'
orrery set-context-attributes @sprry58 '{"role":null}'
```

A key in the object sets that key and leaves the others. A `null` value deletes
its key. There is no call that replaces or clears the whole record. A write that
changes nothing succeeds and sends no event. The reply to a write is `{"ok":null}`.

A window argument can name its window by an attribute, as `KEY=VALUE`:

```sh
orrery focus-window 'project=acme'
```

`=` is the only operator. The value must match exactly, or match one string of
an array. If no window matches, or several do, the request is `refused`: it never
falls back to the focused window.
In Lisp, `(orrery:windows-with-attribute "project" "acme")` gives every match.

A window argument can also name the window that a process is in, as
`process=PID`:

```sh
orrery set-window-attributes "process=$PPID" '{"role":"editor"}'
```

It names the window whose client is that process or its nearest ancestor with a
window, so a program in a terminal can name the terminal it runs in. If the
process is in no window, or its client has several, the request is `refused`.
A process that isn't a child of the terminal, such as one inside a detached
session's server, is in no window. `process` is therefore not usable as an
attribute key in a designator when its value is a number.
To give a window attributes as you start it, see
[windows you spawn](layout.md#windows-you-spawn).

| limit | value |
|---|---|
| key | 1 to 64 characters from `A-Za-z0-9._-/` |
| string value | 1 to 256 characters |
| array value | 1 to 16 strings |
| payload, and the record after the merge | at most 32 keys and 8192 bytes of compact UTF-8 JSON |

Text that isn't an object of such keys and values, or a payload over a limit,
is `bad-arguments`, and nothing changes. A merge that would take the record over
a limit is `refused`, as is a context that names nothing, and nothing changes.
`set-context-attributes` takes the designators that `contexts` does.

A context with attributes is never blank, so a trailing one that gets some stays
and a new blank follows it. See [Contexts](contexts.md#attributes-and-the-blank-context).

### Classifications

[Classifiers](configuration.md#classifying-windows), defined in your config, say
what state each window is in. To list the windows whose `state` is `blocked`:

```sh
orrery --json windows | jq 'map(select(.classifications.state == "blocked"))'
```

With two keys:

```sh
orrery --json windows \
  | jq 'map(select(.classifications.project == "orrery"
                   and .classifications.state == "blocked"))'
```

Read a name that holds `/`, `.` or `-` as `.classifications["a/b"]`.

orrery derives classifications once in each manage sequence (one pass of the
window manager over its state), after the commands and queries waiting for it
have run. So:

- A query sent after the reply to an attribute write sees the write, unless that
  manage sequence ended early because a step failed.
- A query queued behind the write before its reply, from a second client or one
  that doesn't wait, may be one sequence behind. Its `attributes` show the
  write; its `classifications` do not.

### Classifiers

`orrery classifiers` lists the classifiers, in the order first defined:

| field | value |
|---|---|
| `name` | the classifier's name |
| `summary`, `doc` | the first line of its documentation, and all of it |
| `enabled` | false once a failure has disabled it |
| `failure` | what disabled it, null while enabled |
| `worst_ms` | its longest pass over all windows, in milliseconds |
| `overruns` | how many passes ran over the [budget](configuration.md#defining-a-classifier) |

A line is the name, `true` or `false` for `enabled`, and the summary, with a tab
between them:

```
$ orrery classifiers
state	true	The state a program reports in WINDOW's attribute agent/state.
broken	false	A number, which is refused.
```

### Projects

[Projects](projects.md#projects-and-contexts) explains the commands
`setup-project-context`, `visit-project`, `create-project-context`, `associate-project`,
`associate-project-to`, `clear-project`, `inspect-project` and `find-project-file`. A
project is always named by its ID:

```sh
orrery setup-project-context orrery
orrery associate-project-to web postal
```

`reload-project-registry` replies as soon as the load is scheduled, so its success
doesn't mean the declarations are good. Ask `project-registry-status`:

```
$ orrery --json project-registry-status
[{"state":"ready","path":"/home/me/.config/projects/projects.lisp","generation":1,"active":3,"message":"3 active projects, generation 1"}]
```

| query | gives |
|---|---|
| `available-projects` | the active projects, in the order declared |
| `project-association [CONTEXT]` | the project of the current context, or of the one you name; no item when it has none |
| `project-contexts ID` | the project's contexts in the sequence, with the fields of `contexts`. One without a name has the `name` "Unnamed context" |
| `project-registry-status` | one item: how the last load went, and what is published |
| `file-actions FILE` | the [actions](projects.md#file-actions) on a file, the default first |

Their fields, in JSON:

| query | field | value |
|---|---|---|
| `available-projects` | `id`, `name` | the project's ID and name |
| | `root` | its main directory, null when it has none |
| | `title`, `subtitle` | for a picker's row: the name; and the description, else the root, else null |
| `project-association` | `id` | the ID the context holds |
| | `name`, `root` | the project's; both null when no project has that ID |
| | `active` | true for an active project; false for an inactive or unknown one |
| `project-registry-status` | `state` | `idle`, `loading`, `ready`, `no-file` or `failed`: see [reloading](projects.md#loading-and-reloading) |
| | `path` | the declaration file |
| | `generation`, `active` | the number of the published load, 0 before the first, and how many of its projects are active |
| | `message` | what the last load said, null before the first |
| `file-actions` | `id`, `title` | the action's ID and its label |

Without `--json` a line has these fields, with a tab between them: `name root id`,
`id name root`, `name id` for `project-contexts`, `state path generation active message`
and `id title`.

### Tree fields

`orrery tree [CONTEXT [OUTPUT]]` serves one context on one display: the current context
and the focused display unless you name others. `OUTPUT` is what `focus-output` takes
(`next`, `right`, a connector such as `DP-2`), reckoned from the focused display, and one
that is not connected is `refused`. When several displays are connected, the context's
line names the one it answers for, as `context @sprry58 · DP-2  camera 0  floats 0`,
and an embed's line names the one it shows, as `embed "web · DP-2"`.

Each item of `orrery --json tree` has `depth`, `kind`, `id`, `text`, and these
provisional fields, which may change without notice:

| field | container | window | context line |
|---|---|---|---|
| `name` | null | null | the context's name, null if it has none |
| `rule` | the rule's name | null | null |
| `params` | the params the container stores for its rule, without the rule's defaults, as an object, keys snake_case, a nil param as `[]`; null when it stores none | null | null |
| `app_id`, `title` | null | the window's | null |
| `weight` | a number; null for the root | a number | null |
| `width` | its own width as a number, null if it has none | same | null |
| `focused` | false | true for the focused window | false |
| `minimised` | true when the item itself is minimised | same | false |

`minimised` is the item's own state: a window in a minimised container is not
itself minimised.

An item of kind `embed` is a context shown here as one tile. Its `id` and `name` are that
context's (`name` is null when the context is gone), `weight`, `width` and `minimised` are
its own here, and the other fields are null or false. The items it shows follow it, one level
deeper: a window this context also holds is listed only as its own, one that two embeds show
only under the first, and an embed inside an embed not at all.

### Plan

The `plan` query is provisional: the kinds, items and fields may change without
notice. It takes an optional context designator, a context, its name, its
1-based position, or `@id`; with none it serves the current context. A pad or
the pinned context is refused. After the context it takes an optional output, as
`tree` does; with none it serves the focused display, and a preview of a whole
context asks once for each. It serves one item per rect, by kind, in this
order: the whole rect of that output, the context's plan area, its visible
containers, then its visibly placed windows.

| kind | `id` | rect | other keys |
|---|---|---|---|
| `output` | null | the output's whole rect | — |
| `area` | the context's id | the plan's area | — |
| `container` | the container's id | its rect in the plan | `windows`: ids of the visible windows inside it, in plan order |
| `window` | the window's id | its rect in the plan | `tier`: `tile` or `float` |

The fields are `kind`, `id`, `x`, `y`, `width`, `height`, `tier` and `windows`.
Rects are rounded to integers. A key that does not apply to a kind is null
(`tier`) or `[]` (`windows`). A window's tier is `float` when it is in the
floating layer, including inside a floating container, else `tile`.

A window that is minimised, in an inactive tab, or covered by a zoomed window is
left out, as is a container in an inactive tab; no container's `windows` lists
such a window. A zoomed window is served as it is drawn, so a fullscreen window
is served at the output's whole rect and what it covers is left out. Floats are
served whatever the floats tier shows, a floating container after the tiled
containers. With no output laid out there are no items. A failed plan
evaluation serves no items and carries its warning on the reply.

Each line is `kind x y width height tier id`, with the designator last; the
output item has no id, so its line ends in a bare `@`. No command takes a `plan`
line.

### Minimised windows

`orrery minimise`, `orrery minimise-tier others` (or `all`), `orrery restore-last` and
`orrery detach-minimised` do what the commands of those names do. Each window of the `windows` and `orphans` queries has
`minimised`, the ids of the contexts where it is minimised, so a picker can list them
and hand one to `focus-window`, which opens it. In `orrery tree` the line of a
minimised window or container ends with `minimised`:

```
$ orrery tree
context @sprry58  camera 0  floats 0
master-stack
   foot  "notes.txt"  @zeq54ms
  *emacs  "orrery"  @am4tz2z
   mpv  "film"  @gndzbmu  minimised
```

A window inside a minimised container has no mark of its own there.

## The protocol

If you'd rather speak to the socket yourself: connect, send one JSON object on
one line, read one JSON object on one line. The connection then closes. It's
one request per connection, except for `subscribe`, which keeps the connection
open and streams events: see [the event stream](#the-event-stream).

**Where.** `ORRERY_SOCKET` if set, otherwise
`$XDG_RUNTIME_DIR/orrery-$WAYLAND_DISPLAY.sock`. The socket is mode 0600 and
orrery insists its directory is yours and mode 0700. The path must be
absolute, at most 107 characters, and made of letters, digits and
`/ . _ - + @`. If orrery can't set the socket up, it says why in [the log](session.md#the-log)
and runs without one.

A crash can leave the socket file behind. Orrery as the session's window manager,
installed or run by `scripts/session`, removes it before it starts, and only when the
file is a socket of yours that refuses a connection, so nothing listens on it. Anything
else is left where it is: a live socket, a file that isn't a socket, a file
another user owns. `(orrery:start)` at a REPL never removes a file; it reports that
the path exists and runs without a socket.

**Request.**

| key | type | meaning |
|---|---|---|
| `cmd` | string | the command or query, e.g. `"switch-context"` |
| `args` | array of strings or integers | positional arguments; optional |
| `lines` | boolean | for a query: reply with picker lines instead of objects |
| `actor` | string | who is asking: `user`, `agent`, `application` or `system`; optional, and `user` if absent. See [Who did it](#who-did-it) |

**Reply.** Either `ok`, or `err` with a `message`. For a query, `ok` holds an
array of items. A command that did its work but has something to tell you adds
`warnings`.

```
{"cmd":"switch-context","args":["@k3x9abc"]}      a request
{"ok":null}                                       a command that ran
{"ok":null,"warnings":["the window is now in no context."]}
{"ok":["web\t1\t@k3x9abc"]}                       a query, with "lines":true
{"err":"refused","message":"\"zz\" names no context of this WM."}
```

Branch on the `err` name. The message is for people and may be reworded.

| `err` | meaning |
|---|---|
| `too-long` | the request line is over the limit |
| `malformed` | not JSON, or not a request |
| `unknown-command` | nothing has that name |
| `bad-arguments` | wrong number of arguments, or one that doesn't parse |
| `refused` | an argument named nothing, or the command declined |
| `failed` | the command signalled an error |
| `no-answer` | the WM thread didn't start the call within 5 s |
| `not-running` | no WM is running |
| `internal` | a bug in the server itself |

## The event stream

A program that wants to follow orrery subscribes, and then reads one line for
each thing that happens. The first line, `snapshot`, has the present state.
[Contexts](contexts.md) explains contexts and their sequence, and
[Layout rules](layout.md) the containers windows are arranged in.

```sh
printf '{"cmd":"subscribe"}\n' | socat -t 999999 - UNIX-CONNECT:"$ORRERY_SOCKET"
```

(Without `-t`, `socat` quits half a second after its own input ends.) Each line
is one JSON object. The snapshot is broken up here to fit the page:

```
{"event":"snapshot","ts":"2026-12-17T16:30:25.583+11:00",
 "started":"2026-12-17T16:30:25.366+11:00","restored":false,
 "river_session":"45-1187-1797485420-311906224",
 "config_loaded":"2026-12-17T16:30:25.369+11:00",
 "contexts":[{"id":"sprry58","name":"web","position":1,"role":"sequence","attributes":{}},
             {"id":"ds9gf9e","name":null,"position":2,"role":"sequence","attributes":{}},
             {"id":"5rk7b3c","name":null,"position":null,"role":"pinned","attributes":{}}],
 "windows":[{"id":"zeq54ms","app_id":"foot","title":"~","contexts":["sprry58"],"minimised":[],"attributes":{}}],
 "current":{"id":"sprry58","name":"web","position":1,"role":"sequence","attributes":{}},
 "current_since":"2026-12-17T16:12:03.118+11:00",
 "keymap":{"name":"*root-keymap*","exit":null,"cancel":[],"passthrough":false,"doc":"The keymap a seat uses at root (DEC-005). defkeymap fills it."},
 "focused_container":{"container":{"id":"wrd7ck3","rule":"master-stack"}},
 "focus":{"window":{"id":"zeq54ms","app_id":"foot","title":"~","contexts":["sprry58"],"minimised":[],"attributes":{}},
          "context":{"id":"sprry58","name":"web","position":1,"role":"sequence","attributes":{}},
          "layer":false,"locked":false,"since":"2026-12-17T16:28:41.250+11:00"}}
{"event":"context_changed","ts":"2026-12-17T16:30:27.912+11:00","context":{"id":"sprry58","name":"web","position":1,"role":"sequence","attributes":{"role":"notes","tags":["a","b"]}}}
{"event":"window_title","ts":"2026-12-17T16:30:29.484+11:00","window":{"id":"zeq54ms","app_id":"foot","title":"notes.txt","contexts":["sprry58"],"minimised":[],"attributes":{}}}
{"event":"window_minimised","ts":"2026-12-17T16:30:29.525+11:00","window":{"id":"zeq54ms","app_id":"foot","title":"notes.txt","contexts":["sprry58"],"minimised":["sprry58"],"attributes":{}},"context":{"id":"sprry58","name":"web","position":1,"role":"sequence","attributes":{}}}
{"event":"focus","ts":"2026-12-17T16:30:29.525+11:00","window":null,"context":{"id":"sprry58","name":"web","position":1,"role":"sequence","attributes":{}},"layer":false,"locked":false,"since":"2026-12-17T16:30:29.525+11:00","lasted":108275}
```

To print the name of the context you are in, each time you switch:

```sh
printf '{"cmd":"subscribe","events":["context_switched"]}\n' |
  socat -t 999999 - UNIX-CONNECT:"$ORRERY_SOCKET" |
  jq --unbuffered -r 'select(.event != "stopping") | (.current // .context).name // "unnamed"'
```

A bar would also follow `context_renamed`, and compare its context's `id`.
`context_changed` is the same for a context's attributes. A context that opens
or closes gets no `context_changed`: its `context_opened` or `context_closed`
item already carries them.

The vocabulary is provisional. Events and fields may be added at any time, so
ignore any you don't know.

### Subscribing

`cmd` is `subscribe`. `events` is optional: a non-empty array of the names of the
events you want. `snapshot` and `stopping` are sent whether you name them or not.
No other key is allowed. There's no `ok` reply: the first line you get is the
snapshot. During startup it comes once the init file has loaded and the saved state
is restored.

A subscription that fails gets an error reply, as any request does, and the
connection closes. The errors are those in the table above, and these:

| `err` | meaning |
|---|---|
| `unknown-event` | a name in `events` is no event's |
| `too-many-subscribers` | there are 16 subscribers already |
| `malformed` | a key other than `cmd` and `events`; `events` isn't a non-empty array of strings; or `events` was sent with a command that isn't `subscribe` |
| `not-running` | no WM is running, or orrery is stopping |

If orrery stops while it is dealing with the request, the connection can also
close without a line. If it stops before there is any state to send, the only line
is `stopping`.

### The events

Every line has `event`, its name, and `ts`, the local time with its offset, to the
millisecond. The events of one change share one `ts`. A snapshot's is the time you
subscribed or, if you subscribed before there was any state to send, the time of
the first one. `stopping` has the time it was written. Two subscribers can get
slightly different times for the same change.

Every line also has `actor`: who made the change, or null on `snapshot` and
`stopping`. See [Who did it](#who-did-it).

| event | sent when | fields |
|---|---|---|
| `snapshot` | you subscribe | `started`, `restored`, `river_session`, `config_loaded`, `contexts`, `windows`, `outputs`, `current`, `current_since`, `keymap`, `focused_container`, `focus`, `tiers`, `idle` |
| `config_loaded` | the init file has loaded again, completely | `config_loaded` |
| `context_opened` | a context appears | `context` |
| `context_closed` | a context goes | `context` |
| `context_renamed` | a context's name changes | `context` |
| `context_changed` | the attributes of a context that stays open change | `context` |
| `contexts_reordered` | the contexts of the sequence change places | `contexts`: the ids of every context of the sequence, in order |
| `outputs` | a display comes, goes, moves or changes size, is held or released, shows another context or pad, or gets the focus | `outputs`: every connected display, as the `outputs` query serves them |
| `window_opened` | a window appears | `window` |
| `window_closed` | a window goes | `window` |
| `window_title` | a window's title changes | `window` |
| `window_changed` | a window's app id, attributes, classifications or their sources change, it goes from one display to another, or its `minimised`, `fullscreen` or `maximised` changes and none of the five events below says so | `window` |
| `window_attached` | a window that was already open enters a context | `window`, `context` |
| `window_detached` | a window that stays open leaves a context | `window`, `context` |
| `window_minimised` | a window becomes minimised in a context, itself or with a container it is in | `window`, `context`, `output` |
| `window_restored` | it is no longer minimised there | `window`, `context`, `output` |
| `window_zoomed` | a window goes fullscreen, is maximised, or leaves either, in a context | `window`, `context`, `output`, `zoom`: `fullscreen`, `maximised` or `none` |
| `layout_changed` | containers of a context are new, or changed in their rule, its parameters, their children, or the children's weights or column widths | `context`, `output`, `containers`: the new and changed ones |
| `context_switched` | another context becomes current | `context`, `since`, `lasted` |
| `tier_changed` | the current context's floats, the pinned windows or the pad are shown or hidden, as the `tiers` query reports them | `tier`: `floats`, `pinned` or `pad`; `shown` |
| `idle` | there has been no input for a while, or it comes back | `idle`, `since`, `lasted`; see [Idle](#idle) |
| `keymap` | a mode is entered or left, or any of these fields changes | `name`, `exit`, `cancel`, `passthrough`, `doc` |
| `focused_container` | the focus goes to a window in another container, or that container's rule changes | `container` |
| `focus` | the keyboard goes to another window, or `context`, `layer` or `locked` changes | `window`, `context`, `layer`, `locked`, `since`, `lasted` |
| `stopping` | orrery, or its control socket, stops | none |

A context has a layout of its own on each display. `output` in `layout_changed`,
`window_minimised`, `window_restored` and `window_zoomed` is the connector of the display
whose layout changed, connected or not, and a change on two displays sends two events. A
window that only comes into sight, or goes out of it, as at each context switch, has no
`window_changed`.

A window that opens has no `window_attached`: its `contexts` say where it is, and its
`minimised` where it is minimised. One that closes has no `window_detached`. A
minimised container sends an event for each window in it. A window that enters a
context minimised has no `window_minimised`, and one that leaves a context where it was
minimised has no `window_restored`. Likewise, a window that enters or leaves a
context zoomed has no `window_zoomed` there. The same holds for a window that
enters or leaves a display's layout while another display has it in the same
context. If that changes its `minimised`, `fullscreen` or `maximised`, one
`window_changed` says so, unless the window has one of those five events in the same
change, which gives them too.

A context that opens has no `layout_changed`. A context switch sends `tier_changed` for
`floats` when one of the two contexts shows its floats and the other hides them. Use
the `tree` query for the containers of a new context, or of those in the snapshot.

In the snapshot:

| field | value |
|---|---|
| `started` | when orrery started, in the form of `ts` |
| `restored` | true if orrery took up the state saved by an earlier run |
| `river_session` | a string that names the River session, or null if orrery can't tell; see [The River session](#the-river-session) |
| `config_loaded` | when the init file last loaded completely; null if it never has |
| `contexts` | every context: the sequence in order, then the pinned context and the pads |
| `windows` | every window |
| `outputs` | every connected display, as the `outputs` query serves them |
| `current` | the current context |
| `current_since` | since when it has been current, in the form of `ts`; see [How long](#how-long) |
| `keymap` | an object with the five fields of a `keymap` event |
| `focused_container` | an object with the field of a `focused_container` event |
| `focus` | an object with the fields of a `focus` event, less `lasted` |
| `tiers` | each tier with whether it is shown, as the `tiers` query serves them |
| `idle` | an object with `idle` and `since`, as in an `idle` event; null when the compositor does not say. See [Idle](#idle) |

A **context**. The pinned context's windows stay in view whichever context is
current, and a pad is shown over it when you ask:

| field | value |
|---|---|
| `id` | a string; kept when orrery restarts and restores its state |
| `name` | null if it has none |
| `position` | its place in the sequence, from 1; null for the pinned context and the pads, which are outside it |
| `role` | `sequence`, `pinned` or `pad` |
| `attributes` | an object with the context's attributes, each a string or an array of strings; `{}` when it has none |

A **window**:

| field | value |
|---|---|
| `id` | a string; kept in the same way |
| `app_id`, `title` | null if the program gave none |
| `identifier` | its foreign-toplevel identifier; provisional, may change without notice |
| `pid` | the process id of its client, null when river gave none. River calls it unreliable: a process id can be reused, and several windows can share one. A change alone sends no event |
| `width`, `height` | the size the client last reported, 0 until it reports one; provisional, may change without notice. A resize alone sends no event |
| `contexts` | the ids of the contexts that hold it, in the order of the snapshot's `contexts`; an empty array if none does |
| `minimised` | the ids of those of them where it is minimised, itself or with a container it is in; an empty array if there is none |
| `output` | as in the [window fields](#window-fields). A window that comes into sight or goes out of it sends no event of its own, so what you last read can be out of date |
| `attributes` | an object with the window's attributes, each a string or an array of strings |
| `classifications`, `classification_sources` | as in the [window fields](#window-fields) |

A **container**, in `layout_changed` and `focused_container`, has its `id` and its `rule`, the name of its
layout rule, such as `tabbed`.

In **`keymap`**, which describes the keymap your keys go to:

| field | value |
|---|---|
| `name` | the keymap's name, as [the `keymap` query](#listing-keys) takes it: `*root-keymap*` outside any mode; null if river has announced no seat yet |
| `exit` | how the mode ends: `one-shot`, after one key; `sticky`, only when it is left; `release`, when the keys held for it are let go; null for the root keymap |
| `cancel` | the keys that leave the mode, beside those it binds itself; an empty array if there are none, as for the root keymap |
| `passthrough` | true in a passthrough mode, in which every key it doesn't bind goes to the window; false in any other, and for the root keymap |
| `doc` | the keymap's documentation; null if it has none |

In **`focused_container`**, `container` is the one that directly holds the window orrery has in
focus: for a window of an embedded context, the one it has there. It is null without a
window in focus, or for a float in no container. Unlike the `window` of `focus`, it stays as it
is while a launcher or the lock has the keyboard.

In **`focus`**:

| field | value |
|---|---|
| `window` | the window that has the keyboard; null if none does, so null whenever `layer` or `locked` is true |
| `context` | the context orrery's focus is in, also while `layer` or `locked` is true; null if no context holds the window, or river has announced no seat yet |
| `layer` | true while a layer surface, such as a launcher, has the keyboard |
| `locked` | true while the session is locked; `layer` is then false |
| `since` | since when these four have held, in the form of `ts` |
| `lasted` | how long the four before them held, in milliseconds; null if orrery has published none before |

#### How long

`since` and `lasted` say how long the keyboard stayed where it was. `context_switched`
has the same two fields for the current context, and the snapshot has
`current_since`.

A focus here is all four fields together. A lock or a launcher therefore ends one
and begins its own, and the `focus` event at the unlock says in `lasted` how long
the session was locked.

A short absence doesn't count. If the keyboard comes back within
`orrery:*linger-margin*` milliseconds, 15000 unless your init file sets it, to
where it was just before, `since` is the earlier time, as if it had never left.
That is how you tell: `since` is otherwise the event's own time. `lasted` of a
focus that was continued this way includes the absence. Only one step back is
remembered: by way of two other windows, the return begins again.

The times are the system clock's, as `ts` is, so setting the clock shows in
`lasted`. When orrery restarts, every `since` is the time it started publishing
again; `restored` in the snapshot tells you so.

The ids are the ones the queries give. To pass one to a command, put `@` before it.
A context or window that has closed is described as it last was.

#### Idle

`idle` is true once there has been no input for `orrery:*idle-timeout*`
milliseconds, 120000 unless your init file sets it, and false again at the next
input. A key, pointer motion, a button, scrolling, touch and a tablet all count. So
does a program that keeps the session awake, as a player does while a video plays.

| field | value |
|---|---|
| `idle` | true or false |
| `since` | since when. For true it is the time of the last input, not the time the timeout ran out |
| `lasted` | milliseconds the spell before lasted: when `idle` turns false, how long there was no input; null when not known |

It says that nobody touched the machine, not that nobody was there: two minutes spent
on one page look the same as two minutes away.

Going idle doesn't end a focus or the time in a context: `lasted` of either includes
the idle time in it. Take the `idle` events off it if you want the time in use.

#### Who did it

`actor` says whose act a change was:

| `actor` | the change came from |
|---|---|
| `user` | input after an idle spell; a bound key, button or wheel; a press on a bar or a title; a drag; a workspace chosen in a bar; a request on the socket that declares nothing, or `user`; a call from the REPL |
| `agent` | a request on the socket that declares `agent` |
| `application` | a window that opened, closed or changed its title or app id, or asked to be activated, fullscreen, maximised or minimised |
| `system` | anything else: a restore, a config load, a rule, a timer, an output that came or went, the session's lock |

A program that acts on orrery and also watches it should declare `agent`, and
skip the events that say so: otherwise it sees its own acts as yours.

What to know before relying on it:

- **It is declared, not checked.** Any program that can open the socket can say
  it is the user. This tells honest callers apart, and is no protection.
- **One actor for one change.** The events that share a `ts` share an actor. If
  several acted before orrery published, the first of `user`, `agent`,
  `application`, `system` among them is named. A window that opens in the moment
  you press a key is reported as yours.
- A request can declare `application` or `system` too. An actor outside the four
  is `malformed`.

### The order

The events of one change come in this order: `config_loaded`, `context_opened`,
`outputs`, `window_opened`, `context_renamed`, `context_changed`, `contexts_reordered`,
`window_title`, `window_changed`, `window_attached`, `window_detached`, `window_minimised`,
`window_restored`, `window_zoomed`, `layout_changed`, `window_closed`, `context_closed`,
`context_switched`, `tier_changed`, `idle`, `keymap`, `focused_container`, `focus`. So whatever `focus` names has been described by the
time it arrives.

orrery keeps one blank context at the end of the sequence. Using it opens the next
one, and leaving a context blank closes it. These contexts are reported like any
other, so expect more `context_opened` and `context_closed` than you have names.

### What isn't reported

No event is sent for:

- a hidden pad exchanged for another;
- a context's policy for new windows, and whether you have visited it;
- a floating window moved, resized or restacked;
- a key bound or unbound;
- the order in which windows and contexts were last used, unless the focus or the
  current context changes.

Two changes are told only in part. A container that goes isn't named, but the one it
was in is, as its children changed. When a context opens or closes, the new
positions of the others aren't sent: if you show positions, count again.

### The River session

`river_session` tells you whether a new snapshot is from the same River session as
the last one. Windows outlive a restart of orrery, but not one of River. The string
has no other meaning: compare it, and don't take it apart.

| the two values | what you know |
|---|---|
| equal strings | the same River session. orrery may have restarted in between |
| different strings | don't assume that anything carried over |
| null in either, or in both | nothing |

Every login gives a new string, the first after a boot too. orrery reads it once,
when it starts, from River's Wayland socket. It is null when orrery can't save its
state either: `WAYLAND_SOCKET` is set, `XDG_RUNTIME_DIR` or `WAYLAND_DISPLAY` is not,
the runtime directory isn't yours alone, or the display names no socket.

To follow a window over a reconnect, match `river_session` and the window's `id`
together. An id you don't know is a window new to you: when orrery can't restore its
state, windows get new ids in the same River session. Equal strings say nothing of
what happened while you were away, the focus included.

### How a stream ends

Whatever ended the stream, connect again and start from the new snapshot. A client
that keeps up misses nothing between the lines it reads. When a stream ends, the
last line can be cut short.

| what happened | the last line |
|---|---|
| orrery is stopping | `stopping`, if you read everything before it within about 2 s; else none. A SIGTERM, a second one too, does not cut it short; it can be missing when river itself ends |
| you took more than 1 s to accept a line | none |
| you fell 1024 changes behind | none |
| orrery failed to work out an event or its line; [the log](session.md#the-log) says so | none |

Changes made while orrery is stopping may not be sent. If you stop reading, you are
dropped. If you read slowly but steadily, you can still fall behind, or miss
`stopping`.

Three streams have no snapshot. If orrery stops before it has any state to send,
`stopping` is the only line. If restoring the saved state was interrupted, orrery
sends nothing until `stopping`. And if 1024 changes are waiting before the first line
is written, the connection closes without one.

You may close your sending side after the request, as `socat` does in the examples.
Anything you send after the request is ignored, but the connection then ends in a
reset, not in an end of file.

### Known limits

About the keyboard, `focus` can be late or wrong in these cases. The first two pass by
themselves. The others last, unless it says otherwise, until orrery next gives a window
the keyboard, as when you focus another one.

- **At a lock it is late.** river takes the keyboard from the window at once, and
  tells orrery only when the lock screen, or a blank, is on every output. Until then
  `focus` can name a window, with `locked` false.
- **After a launcher or other layer surface,** `layer` can stay true until the next
  update when orrery gives the keyboard back to a window. That update follows at once.
- **After an unlock** `focus` names orrery's focused window. river gives it the
  keyboard only if orrery asked for that during the lock.
- **A layer surface that was open before orrery started** isn't reported. `focus`
  names a window, though the surface can have the keyboard. If the surface takes the
  keyboard exclusively, this lasts until it closes.
- **When a second layer surface opens and closes at once while a first has the
  keyboard,** river reports that no surface has it. `focus` then names no window, with
  `layer` false, though the first still has the keyboard. This needs surfaces that
  don't take the keyboard exclusively.
- **In an empty context** `focus` can still name a window of another context. This is
  rare: it needs a switch there just after a layer surface closed, for one. The
  window does still have the keyboard. `context` is then another context that holds
  the window, or null if none does.

And about subscribers:

- orrery notices that a client has gone only when it next writes to it. Until then the
  client keeps its place among the 16. One that asked only for rare events can keep it
  for long.
- If you stop the WM from the REPL and start another under the same socket, a
  subscriber stays with the old one. It gets no more than `stopping`, when the socket
  stops. Connect again.

## Adding your own commands

Define commands with `orrery:defcommand` and queries with `orrery:defquery`,
in your init file or at the REPL. Either one is on the socket, and in
`orrery commands`, as soon as it's evaluated. A plain `defun` isn't: redefining
a command's function that way changes what key bindings call, but not what the
socket calls.

Two of orrery's own, from `src/commands/`, show the shape:

```lisp
(defcommand move-window (&optional (window window (focused-window))
                                   (destination context (current-context))
                                   (source context (current-context)))
  "Move WINDOW from the context SOURCE to the context DESTINATION: by default
the focused window, moved within the current context."
  …)

(defquery contexts ()
  "Every context of the WM, in sequence order, with its 1-based position, its
recency rank by recent use (1 for the current context), its name (null when it
has none), whether it is current, the ids of the windows in its cell, the
tree's, then the floats, the ids of the contexts it embeds, and its attributes."
  (:fields (id :id) (position :integer) (recency :integer) (name :string)
           (current :boolean) (windows :ids) (embeds :ids)
           (attributes :attributes))
  (:line name position id)              ; a picker line, designator last
  (let ((recent (recent-contexts *wm*)))
    (loop for context in (context-sequence *wm*)
          for position from 1
          collect (context-item context position
                                (1+ (position context recent))))))
```

(The shipped `contexts` also takes an optional `context` and can return an
overlay; this is the shape without that.)

Parameters are typed, because arguments arrive as text and something has to
turn `"@k3x9abc"` into a window. A required parameter is `(name type)` and an
optional one is `(name type default)`. `&optional` is the only lambda-list
keyword allowed. The built-in types include `context`, `window`, `string` and
`output` (a display: `next`, `previous`, a side or a connector name), and
`define-parameter-type` adds more.

One rule for command authors: **check first, then change**. Do everything that
might make the command refuse before you touch any state, and call
`orrery:refuse` only before the first change. That way a refused request has
changed nothing, and whoever sent it can rely on that. If you need to report
something after changing state, use `warn`. It comes back as a warning on an
`ok` reply.
