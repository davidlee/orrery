# Projects

A *project* is something you work on that has a name and, usually, a directory.
Declare your projects once, in one file, and:

- a [context](contexts.md) can belong to a project, and terminals, editors and file
  managers opened there start in its directory;
- a picker finds a file of the project, and offers what to do with it;
- other programs can read the same list, as JSON, TOML or a Lisp library.

You need none of this to run orrery. With no declarations, everything works as it
would without projects.

```
 ~/.config/projects/projects.lisp          what you write
        │  loaded at startup, and on reload
        ▼
 the registry                              the projects orrery knows
        ├──► contexts                      each holds at most one project's ID
        └──► ~/.cache/orrery/projects.json, projects.toml
                                           for other programs to read
```

## Quick start

1. Write `~/.config/projects/projects.lisp`. Super+a Shift+p opens it in your
   [editor](#applications), and makes its directory first.

   ```lisp
   (define-project :root "~/dev/orrery"
     :description "River window manager"
     :related '("postal"))
   (define-project "postal" :root "~/dev/postal")
   (define-project :root "~/clients/acme/site" :name "acme-site")
   ```

2. Load it with Super+a r, or `orrery reload-project-registry`. A message on screen says
   how many projects are active, or what is wrong: a notification from
   [noctalia](../contrib/noctalia/README.md), the desktop shell orrery's pickers use, or
   orrery's own line when noctalia does not show one.
3. Press Super+a s and choose a project. orrery switches to a context named after it,
   made if there is none. Super+Return now opens a terminal in the project's
   directory, and Super+a f finds a file in it.

The choice in step 3 needs [noctalia, with orrery's picker](#what-each-part-needs).
Without them, name the project: `orrery setup-project-context orrery`. The other keys
are listed under [project-mode](keys.md#project-mode).

## Declaring projects

The declaration file is ordinary Lisp, run inside orrery with your permissions: orrery
survives an error or an endless loop in it, but not a call that exits. Each `define-project`
declares one project: an optional ID, then options. A string that comes first is the ID,
not the name: `(define-project "multi" :root "~/m")` is named `m`.

| option | value |
|---|---|
| `:root` | the project's main directory: where programs start and files are listed |
| `:name` | what you see and what its context is called. Unique, in lower case: `a-z`, `0-9`, `_` and `-`, with at least one letter or digit. Capitals are lowered |
| `:id` | the [ID](#names-and-ids), if you don't give it first |
| `:description` | a line of text, shown in the picker |
| `:additional-roots` | a list of further directories that belong to the project. They count when a path is [looked up](#paths), but nothing starts in them |
| `:active` | `nil` keeps the project out of the pickers and refuses it to new contexts; `t` by default |
| `:colour` | `"#rrggbb"`. orrery exports it and doesn't use it |
| `:related` | a list of the IDs of [related projects](#related-projects) |

All are optional, but a project needs a root, a name or an ID. One with no directory
on this machine can leave out `:root`. An option orrery doesn't know, or one given
twice, is an error.

### Names and IDs

The **name** is for you. Left out, it is the last part of the root, in lower case, with
`.` turned into `_` and any other character a name can't have into `-`: `~/dev/My.Site v2`
gives `my_site-v2`. With no root, or the root `/`, it comes from the ID.

The **ID** is for programs. Contexts, relations and exports refer to a project by its ID,
so it should never change. It is 1 to 256 characters, with no control characters, and
case matters. Left out, it is the name.

So before you change a name, or the last part of a root, that the ID comes from, write
the old ID down:

```lisp
(define-project :root "~/dev/orrery")                   ; ID orrery, name orrery
(define-project "orrery" :root "~/dev/planetarium")     ; ID orrery, name planetarium
```

Without the ID, the second line would be a different project, `planetarium`, and the
contexts of `orrery` would belong to a project nobody declares.

### Paths

`~` is your home directory, and a relative path is taken from there too, not from the
current directory. Extra slashes and `.` are removed from the text, and so is `..`, with
the part before it. Nothing
follows symbolic links or checks that a directory exists, and wildcard characters have
no meaning.

A path belongs to a project when it is one of the project's roots or lies below one.
Roots may be nested: if `~/dev` and `~/dev/orrery` are two projects, a file in the
second belongs to both, and the longer root, the most specific match, comes first.
`~/dev/orrery-old` isn't below `~/dev/orrery`.

### Related projects

A relation declared on either side holds for both. It isn't passed on: if `a` is related
to `b` and `b` to `c`, `a` and `c` are not related. The order of declarations doesn't
matter, but every ID must be declared, and an inactive project will do.

A relation, like a root that contains another, says only that. It is not a permission: a
program that decides what may be read or written must have its own rules.

## Loading and reloading

orrery loads the declarations in the background once your [init file](session.md#the-init-file)
has finished, and again when you ask. Only `reload-project-registry` (Super+a r) reloads
the registry of a running orrery; saving the file doesn't. The reply means that the load
was scheduled. What came of it is a line in [the log](session.md#the-log), a message on
screen (noctalia's notification, or orrery's own), and the answer of `orrery project-registry-status`.
The load at startup puts a message on screen only if it fails.

| state | means |
|---|---|
| `idle` | no load has been asked for yet |
| `loading` | a load is under way |
| `ready` | the declarations are published |
| `no-file` | orrery started and there is no declaration file. This isn't an error |
| `failed` | the load failed; the message says why |

A load is all or nothing. If any declaration is wrong, the projects loaded before stay,
and so do the exports. Two cases to know:

- **A missing file is a failure when you reload**, and changes nothing. To have no
  projects, leave the file there and empty it.
- **Exports are part of the load.** TOML is replaced first, then JSON, each file whole,
  so a reader never sees half of one. If one can't be written, the load fails and the
  registry stays as it was. If that was the JSON, the new TOML may already be in place;
  it is ahead until a reload succeeds.

A new reload takes over from one that is still loading. At most two can be unfinished, so
if your file never returns (an endless loop, say), correct it and reload once. The stuck
load keeps its place until orrery restarts. A reload that arrives while another is being
published is refused; try again.

Set these in your init file. A change at the REPL counts from the next load:

| setting | default |
|---|---|
| `orrery:*project-registry-file*` | `~/.config/projects/projects.lisp` |
| `orrery:*project-json-export-file*` | `~/.cache/orrery/projects.json`; `nil` for none |
| `orrery:*project-toml-export-file*` | `~/.cache/orrery/projects.toml`; `nil` for none |

The defaults follow `XDG_CONFIG_HOME` and `XDG_CACHE_HOME`. The three must be different
files.

## The exports

Both files hold every project, inactive ones too, in the order declared. At the top are
`version`, which is 1, and `projects`. Each project has:

| field | type | when there is none |
|---|---|---|
| `id`, `name` | string | always there |
| `root` | string, an absolute path | null |
| `active` | boolean | always there |
| `description` | string | null |
| `colour` | string, `#rrggbb` in lower case | null |
| `additional_roots` | array of absolute paths | empty array |
| `related` | array of IDs, given on both sides of each relation | empty array |

TOML has no null, so there the field is left out. The [example below](#a-first-run) shows
both.

## Projects and contexts

A context's project is the ID in its `project` [attribute](configuration.md#attributes-of-a-context).
Many contexts can have the same project. The attribute is saved with the context, so it
survives a restart, a reload and a new name for the context. These commands change it:

| command | does |
|---|---|
| `setup-project-context [ID]` | switch to the context that has the project's name, as described below |
| `visit-project [ID]` | choose among the project's contexts, or type a name for a new one |
| `create-project-context ID NAME` | make a context with that name for the project, and switch to it |
| `associate-project [ID]` | give the current context this project, in place of any other |
| `associate-project-to CONTEXT ID` | the same, for the context you name |
| `clear-project` | take the project from the current context |
| `inspect-project` | say, on screen, which project the current context has |

Without the ID, a command opens the picker on the active projects. An inactive or unknown
ID is refused. The [queries](control-socket.md#projects) behind the pickers are on the
control socket.

`setup-project-context` goes by the project's **name**:

| a context with that name | what happens |
|---|---|
| doesn't exist | orrery makes one and gives it the project |
| has this project | orrery switches to it |
| has no project | orrery gives it the project and switches to it |
| has another project, or is a [pad](contexts.md#hiding-and-showing-tiers) | refused, and nothing changes |

- Case counts: a context you called "Orrery" isn't the one for `orrery`.
- A project's new name renames no context. Its old contexts keep the project, and
  `visit-project` lists them.
- In the picker of `visit-project`, a typed name that starts with `@` is read as the ID
  of a context. To use such a name, call `create-project-context`.
- The [pads and the pinned windows](contexts.md#hiding-and-showing-tiers) can't have a
  project through these commands.

A context keeps its project when the project becomes inactive or is no longer declared.
With an inactive one, programs still start in its directory and files are found there.
With an undeclared one, programs start as if there were no project, and `inspect-project`
calls it unknown.

In your own commands, ask for the current context's project with these. Each answers `nil`
when there is none:

| function | answers |
|---|---|
| `(orrery:current-project-id)` | the ID, declared or not |
| `(orrery:current-project)` | the project, for the [readers](#the-library) of the library |
| `(orrery:current-project-root)` | its root as declared, whether or not it exists |
| `(orrery:current-working-directory)` | its root if a program can start there, as the `:directory` of [`spawn`](layout.md#windows-you-spawn) |

## Applications

Three settings say which programs orrery's commands open. They apply with or without a
project:

| setting | default | value |
|---|---|---|
| `orrery:*file-manager*` | `"xdg-open"` | a program, or a list of a program and its arguments; the directory is added at the end. Or a function |
| `orrery:*editor*` | `$EDITOR` in the terminal, or `vi` if it is unset | the same; the file, if there is one, is added at the end |
| `orrery:*terminal*` | `'orrery:foot-terminal` | a *terminal adapter*: also `'orrery:ghostty-terminal`, `'orrery:kitty-terminal`, or your own |

```lisp
(setf orrery:*file-manager* "dolphin"
      orrery:*editor* '("emacsclient" "-nc")
      orrery:*terminal* 'orrery:ghostty-terminal)
```

| command | opens |
|---|---|
| `spawn-terminal` | the terminal in the project's directory, else in orrery's own |
| `open-project-editor` | the editor, in the same way |
| `open-project-files` | the file manager on the project's directory, else on your home directory |
| `edit-projects` | the declaration file in the editor |

`EDITOR` is the one in orrery's environment. It may hold arguments and quotes, as in
`emacs -nw`, but no shell reads it: `$HOME` and `~` stay as they are, and an unquoted
`|`, `&`, `;`, `<`, `>`, `(` or `)` is an error. If you need a shell, name a script.

A function for the file manager takes `:directory`, and one for the editor `:directory`
and `:file`, either of which may be `nil`. It returns the program and its arguments as a
list of strings, and starts nothing.

A terminal adapter takes `:directory` and `:command`, a list or `nil`, and returns two
values, the list and the app ID its window will have:

```lisp
(defun footclient-terminal (&key directory command)
  (values (append '("footclient" "--app-id=foot")
                  (and directory
                       (list (concatenate 'string "--working-directory=" directory)))
                  command)
          "foot"))
(setf orrery:*terminal* 'footclient-terminal)
```

To open that terminal from your own commands, call
`(orrery:open-terminal :directory directory :command '("htop"))`. Both are optional. It
also takes [`spawn`'s](layout.md#windows-you-spawn) `:attributes`, `:match`, `:app-id`
and `:lifetime`.

## Finding a file

`find-project-file` (Super+a f) lists the files below the project's root in the picker. It
is refused when the context has no project, or the root isn't there.
Enter runs the first action for the file, and Tab shows them all. Hidden files, and those
your `.gitignore` names, are left out. Ctrl+H adds the hidden ones, except `.git`, until
you press it again; the choice is kept in `~/.local/state/orrery/project-files-hidden`
(or under `XDG_STATE_HOME`).

The root is fixed when the picker opens. If you change context or reload meanwhile, the
action still gets the file you saw. A file that isn't below that root is refused. That is
judged from the path alone, so a symbolic link inside the root may lead out of it.

### File actions

| ID | does |
|---|---|
| `edit` | opens the file in the editor, started in the root |
| `open` | opens it with `xdg-open`; comes first for common image, audio, video and PDF files |
| `browse-parent` | opens the file manager on its directory |
| `terminal-parent` | opens a terminal in its directory |
| `copy-absolute`, `copy-relative` | copies its path, whole or from the root, with `wl-copy` |

`orrery:*file-actions*` is the list. Each entry is `(ID TITLE FUNCTION [EXTENSIONS])`. The
function is called with the file and the root, both absolute, and does the work itself.
Add your own to `(orrery:default-file-actions)`:

```lisp
(defun open-in-browser (file root)
  (orrery:spawn (list "firefox" file) :directory root))
(setf orrery:*file-actions*
      (append (orrery:default-file-actions)
              '(("browser" "Open in Firefox" open-in-browser ("html" "htm")))))
```

For a file with one of its extensions, written in lower case without the dot, an action
moves to the front. Otherwise the order is that of the list, and the first is what Enter
does. So append yours: put first, it would be Enter's action for every file that has no
preferred one.

### The program that lists the files

Listing files takes time, so orrery never does it itself: the picker runs a program,
`orrery-project-files`. This is an exception. By decision DEC-439, a picker's sources live
in your config and not in orrery; DEC-468 authorises shipping this one.

`orrery:*project-file-source*` is the program and any arguments, by default
`'("orrery-project-files")`. A name is looked up on orrery's PATH; one with a slash must
be an absolute path. orrery adds the root, and the picker adds `hidden` when that is on,
then a directory: `PROGRAM ROOT [hidden] DIRECTORY`. A replacement must take these
arguments and write its rows, one for each file with the absolute path as `id`, to that
directory as a [paged source](../contrib/noctalia/README.md#paged-sources).

## Asking from another program

`orrery-project-for [--field NAME] [PATH]` answers "which project holds this directory?" for a program
that is not Lisp, such as a shell script that names a terminal session. It prints the
project as one line of JSON, with the fields of a record in the [exports](#the-exports), and
exits 0. PATH defaults to the working directory.

```
$ orrery-project-for ~/dev/orrery/src
{"id":"orrery","name":"orrery","root":"/home/you/dev/orrery","active":true,…}
```

- `--field name` prints that field alone, as plain text, for a caller with no JSON
  parser. It serves the fields whose value is text: `id`, `name`, `root`.
- The most specific project wins, as for `project-for-path`.
- A path in a linked git worktree or a secondary jj workspace is taken as the same path
  in the main checkout, wherever the worktree is. If that finds no project, the path as
  given is tried.
- With no project for the path it prints nothing and exits 1. It does the same when the
  declaration file is missing or does not load, with the reason on standard error. A
  caller can then fall back to a rule of its own.

It reads the declaration file itself each time, so orrery need not be running and the
exports need not exist. It takes about 0.3 s, which suits a session's start and not a
prompt. Compare by `id`; `name` is for display.

It isn't in the Arch or Nix package of orrery. **With Nix**, install the flake's package
`orrery-project-for`, which carries SBCL and the library. **Without Nix**, run
`bin/orrery-project-for` from a checkout with `sbcl` on PATH and the checkout in `CL_SOURCE_REGISTRY`, the libraries as [below](#getting-the-libraries).

## What each part needs

Everything here is optional. A missing program is reported on screen when you use the
feature, and affects nothing else. The programs run in two places, which may have different
environments:

| found on | program | for |
|---|---|---|
| orrery's PATH | `noctalia`, `orrery` | the pickers; `noctalia` for notifications too, and without it orrery shows its own messages |
| | `orrery-project-files` | finding a file, unless the setting has an absolute path |
| | `foot`, which the packages install, `xdg-open` and `$EDITOR` or `vi`, or what you chose instead | the [applications](#applications) |
| | `wl-copy` | copying a path |
| noctalia's PATH | `fd` or `fdfind`, `jq`, `mktemp` | `orrery-project-files`, except in a Nix package |
| | what [the picker](../contrib/noctalia/README.md#dependencies) needs | the previews and renaming in the picker of `visit-project` |

orrery's PATH is the one the session starts with; your shell's may differ. `orrery`
and `orrery-project-files` are passed to the project pickers by absolute path, so for those
noctalia's PATH needn't have them. Unless `orrery` comes from a Nix package, it still needs `jq` and
`socat` there. `ORRERY_FD`, which names another `fd`, is read from noctalia's environment. If you set `XDG_STATE_HOME`, set it for both.

**Installed**, `orrery` and `orrery-project-files` come with orrery. Install `fd` and
`wl-clipboard`, and [the picker](../contrib/noctalia/README.md#install-from-a-package).

**From a checkout, with Nix**, install the flake's packages `orrery-cli`, `orrery-project-files` and
[`noctalia-plugins`](../contrib/noctalia/README.md#install-from-the-flake). The first two
carry the tools they need.

**From a checkout, without Nix**:

1. Give SBCL the Lisp libraries, as [below](#getting-the-libraries). orrery itself
   won't start without `bordeaux-threads`, even if you declare no projects.
2. Link `bin/orrery` and `bin/orrery-project-files` from the checkout into a directory on
   orrery's PATH. For the second you can set `orrery:*project-file-source*` to its
   absolute path instead.
3. Install fd (some distributions call the program `fdfind`), jq and socat where noctalia
   finds them.
4. [Install the picker](../contrib/noctalia/README.md#install-from-a-checkout).

## Using the library without orrery

The registry is a library of its own: the ASDF system `orrery/projects`, whose package is
`orrery.projects`. It needs neither orrery nor river. Each program that loads it has its
own registry. To see the projects of a running orrery, read an export, or load the same
declaration file yourself.

### Getting the libraries

You need SBCL, a checkout of orrery, and the libraries `com.inuoe.jzon` and
`bordeaux-threads`, with what they depend on.

- **With Nix**, `nix develop /path/to/orrery` starts a shell whose `sbcl` has them. It
  leaves you in the directory you were in.
- **Without Nix**, put them where ASDF looks, for example each in a directory under
  `~/common-lisp/`, or use a library manager such as Quicklisp. `bordeaux-threads` must be
  recent enough to have its second API, the package `bt2`; 0.9.4 is.

### A first run

In an empty directory, write `projects.lisp`:

```lisp
(define-project :root "~/dev/orrery"
  :description "River window manager"
  :related '("postal"))
(define-project "postal" :root "~/dev/postal")
```

and `load.lisp`, with the path of your checkout in the second line. The slash at its end
matters:

```lisp
(require :asdf)
(push #p"/path/to/orrery/" asdf:*central-registry*)
(asdf:load-system "orrery/projects")

(defparameter *here* (uiop:getcwd))
(defparameter *snapshot*
  (orrery.projects:reload-projects
   :file (merge-pathnames "projects.lisp" *here*)
   :json-path (merge-pathnames "projects.json" *here*)
   :toml-path (merge-pathnames "projects.toml" *here*)))
```

`merge-pathnames` is there because the library takes a relative path from your home
directory. The roots needn't exist. Start `sbcl --load load.lisp`, which compiles the
library the first time, and ask:

```lisp
(mapcar #'orrery.projects:project-id (orrery.projects:list-projects))
;; => ("orrery" "postal")
(orrery.projects:project-root (orrery.projects:find-project "orrery"))
;; => "/home/me/dev/orrery"
(orrery.projects:project-id
 (orrery.projects:project-for-path "~/dev/postal/src/main.lisp"))
;; => "postal"
(orrery.projects:related-project-ids "postal")
;; => ("orrery")
```

The directory now has `projects.json`, on one line (broken up here), and
`projects.toml`:

```
{"version":1,"projects":[
 {"id":"orrery","name":"orrery","root":"/home/me/dev/orrery","active":true,
  "description":"River window manager","colour":null,"additional_roots":[],"related":["postal"]},
 {"id":"postal","name":"postal","root":"/home/me/dev/postal","active":true,
  "description":null,"colour":null,"additional_roots":[],"related":["orrery"]}]}
```

```toml
version = 1

[[projects]]
id = "orrery"
name = "orrery"
root = "/home/me/dev/orrery"
active = true
description = "River window manager"
additional_roots = []
related = ["postal"]
```

and a second table like it for `postal`, without a `description`.

### The library

A load *publishes* the projects it read: from then on the queries see them. A *snapshot*
is one published set of projects, and never changes.

| function | does |
|---|---|
| `(reload-projects &key registry file json-path toml-path)` | load the declarations, write each export given a path, publish, and return the new snapshot. `file` defaults to `~/.config/projects/projects.lisp`; an export without a path is not written |
| `(export-projects &key registry json-path toml-path)` | write exports of what is published now |
| `(prepare-project-reload …)`, then `(commit-project-reload candidate)` or `(discard-project-reload candidate)` | the two halves of `reload-projects`, with the same keywords: the first does the slow work, publishes nothing and returns a candidate, which you must give to one of the others |
| `(list-projects)`, `(active-projects)` | all projects, or the active ones, in the order declared |
| `(find-project id)` | the project with that ID, or `nil` |
| `(projects-for-path path)`, `(project-for-path path)` | the projects a [path](#paths) belongs to, inactive ones too, the most specific first; or only that one |
| `(related-projects id)`, `(related-project-ids id)` | its related projects, or their IDs, in the order declared; `nil` for an ID no project has |
| `(project-id project)`, and `-name`, `-description`, `-root`, `-additional-roots`, `-active`, `-colour` | one field of a project |
| `(make-registry)` | a new, empty registry; `*registry*` is the default one |
| `(registry-snapshot &optional registry)`, `(registry-generation snapshot)` | what is published now, and its number, which grows with each reload |
| `(usable-path path)`, `(path-below root path)`, `(native-pathname text)` | a path made absolute as declarations are; the part of a path after a root, or `nil` when it isn't below it; a pathname in which wildcard characters are literal |

The queries, from `list-projects` to `related-project-ids`, take a snapshot as a last,
optional argument. Pass the same one to several queries when
their answers must agree. To query a registry other than the default, pass
`(registry-snapshot registry)`.

Inside a running orrery, `*registry*` is orrery's. Query it freely, but reload it with
`reload-project-registry` alone, and give `reload-projects` a registry of your own.

### When it fails

An error leaves the registry as it was, though an export may already have been replaced:
see `Could not replace` below. At the REPL it opens SBCL's debugger; type the
number of the `ABORT` restart to leave it.

| message | cause |
|---|---|
| `Component "orrery/projects" not found` | ASDF doesn't know the checkout: check the path you pushed |
| `… which is not an absolute directory` | that path lacks its final slash |
| `Component "com.inuoe.jzon" not found, required by …` | the [libraries](#getting-the-libraries) are missing; so for any other name there |
| `There is no declaration file at …` | `missing-declarations-error`. Is the path relative, and so taken from your home directory? |
| `Project ~/dev/x, color: is not an option` | `declaration-error`: the project, by ID, name or root, then the option and what is wrong with it |
| `Project b, name: "a" is also that of project ~/dev/a` | two projects have one name: give one of them a `:name` |
| `Project ~/dev/a, related: "x" is no declared project` | `:related` takes IDs, and each must be declared |
| `… is named twice: …` | two of the declaration file and the exports are one path |
| `Could not replace …` | `replacement-error`: an export couldn't be put in place. The message lists those already replaced |
| `Generation … was published since …` | `superseded-error`: another thread reloaded meanwhile. Run it again |

Any other error in the declaration file, such as a missing parenthesis, comes through as
Lisp reports it.
