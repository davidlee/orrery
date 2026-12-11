# The control socket and the `orrery` CLI

orrery listens on a Unix socket, so anything that can connect to it can drive
the window manager: a shell script, a launcher, a bar, another editor. It
offers orrery's commands, the same ones keys are bound to, along with queries
that list contexts and windows.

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

This works because each line a query prints ends in a tab and an `@id`, and a
context or window argument reads only what follows the last tab. You can pass
the whole chosen line back without cutting it up. The fields before the id are
there for people: `title`, `app-id` for a window, and `name`, `position` for a
context. noctalia shows the first as the title and the rest beneath it.

| exit status | when |
|---|---|
| 0 | it worked; any warnings are on stderr, one per line |
| 1 | orrery returned an error; its name and message are on stderr |
| 1 | `-` was given and stdin was empty, as when you cancel a picker. Nothing is sent |
| 2 | no socket, or no reply in time |

"In time" is `ORRERY_TIMEOUT` seconds: 10 by default, a decimal such as `2.5`
if you like, and at most 3600. A value it can't read is an exit 2 before
anything is sent.

### Installing it

In the repository the client is `bin/orrery`. For daily use install the flake
package `orrery-cli` (`nix build .#orrery-cli`, or add it to your profile). It's
the same script with `jq`, `socat` and `coreutils` wrapped in, which matters
because a picker started by the compositor doesn't have your dev shell's
`PATH`.

Pickers also need to find the socket. Export its path from
`~/.config/river/init`, before orrery starts:

```sh
export ORRERY_SOCKET="$XDG_RUNTIME_DIR/orrery-$WAYLAND_DISPLAY.sock"
systemctl --user import-environment ORRERY_SOCKET
```

## The protocol

If you'd rather speak to the socket yourself: connect, send one JSON object on
one line, read one JSON object on one line. The connection then closes. It's
one request per connection.

**Where.** `ORRERY_SOCKET` if set, otherwise
`$XDG_RUNTIME_DIR/orrery-$WAYLAND_DISPLAY.sock`. The socket is mode 0600 and
orrery insists its directory is yours and mode 0700. The path must be
absolute, at most 107 characters, and made of letters, digits and
`/ . _ - + @`. If orrery can't set the socket up, it says why in river's log
and runs without one.

**Request.**

| key | type | meaning |
|---|---|---|
| `cmd` | string | the command or query, e.g. `"switch-context"` |
| `args` | array of strings or integers | positional arguments; optional |
| `lines` | boolean | for a query: reply with picker lines instead of objects |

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
name (null when it has none), whether it is current, and the ids of the windows
in its cell."
  (:fields (id :id) (position :integer) (name :string) (current :boolean)
           (windows :ids))
  (:line name position id)              ; a picker line, designator last
  (loop for context in (context-sequence *wm*)
        for position from 1
        collect (context-item context position)))
```

Parameters are typed, because arguments arrive as text and something has to
turn `"@k3x9abc"` into a window. A required parameter is `(name type)` and an
optional one is `(name type default)`. `&optional` is the only lambda-list
keyword allowed. The built-in types are `context`, `window` and `string`, and
`define-parameter-type` adds more.

One rule for command authors: **check first, then change**. Do everything that
might make the command refuse before you touch any state, and call
`orrery:refuse` only before the first change. That way a refused request has
changed nothing, and whoever sent it can rely on that. If you need to report
something after changing state, use `warn`. It comes back as a warning on an
`ok` reply.
