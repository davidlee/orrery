# ISS-081: One repository has three project ids: the registry's, zmux's session label and Postal's base name

Raised 2026-12-25 from RFC-012's reading of Postal and zmux. The user: "I
certainly think I need to reconcile those 3 notions of project identity."

## The defect

Three programs each compute a project for the same repository, by different
rules:

| Program | Rule | Result for `~/dev/orrery.el` |
|---|---|---|
| orrery registry (SPEC-008) | declared in `~/.config/projects/projects.lisp`; an id, and a name of `[a-z0-9_-]` | whatever is declared |
| zmux (`zmx-new`) | derived from the repository; dots folded to `_`, sanitised | `orrery_el` (inferred from the rule, not run) |
| Postal (`postal-launch.ts`) | base name of the git repository, else of the main jj workspace, else of the working directory | `orrery.el` |

Consequences:

- "The agents of this project" and "the sessions of this project" can
  disagree with "the contexts of this project". The zmx picker's project
  filter compares orrery's id with zmux's label (IMP-211).
- Postal's project is an authority boundary (who may list whom, who may
  rally). It is a base name, so two repositories with one name share it
  (Postal RSK-002).
- A declared id that differs from the directory name matches neither of the
  other two.

## What already exists

- The registry exports every project to `~/.cache/orrery/projects.json` and
  `.toml` (version 1): `id`, `name`, `root`, `additional_roots`, `active`,
  `related`. No running orrery is needed to read them.
- The library resolves a path to a project by longest root
  (`project-for-path`). Only Lisp can call it.
- zmux IMP-020 (triaged): `zmx-new` should consult the registry first,
  optionally, falling back to its own derivation. Open there: id or name for
  grouping and for the session-name prefix.
- Postal RSK-002 (accepted): wants a stable project key, with the label for
  display only.

## Sketch

The registry is the authority. Each program asks one question, "which
project holds this directory", and gets one answer.

```
  projects.lisp ──reload──▶ projects.json (export, version 1)
                                 │
                 one resolver: path ──▶ {id, name, root} or nothing
                    ▲              ▲                ▲
                 orrery         zmx-new        postal-launch
              (project-of)   (label, prefix)   (project key)
                                 │                  │
                     none found: today's rule, as now
```

1. **One resolver, not three.** The rule (longest root, additional roots,
   a linked worktree or jj workspace resolved to its main repository first)
   must not be rewritten in shell and TypeScript. Either a small program that
   reads the export and prints the answer as JSON, shipped with
   `orrery/projects`, or a rule simple enough to state in the export's
   documentation as a contract. The program is preferred.
2. **Id for identity, name for display and prefixes.** The id is what is
   compared and stored (Postal's key, zmux's `project` label, orrery's
   attribute). The name is what a session name is built from, since an id
   may hold characters a session name cannot.
3. **Fallback is today's behaviour.** No export, or no project for the
   path: each program derives as it does now. Nothing depends on orrery
   running.
4. **Order of change:** the resolver here; then zmux (IMP-020, already
   asked for); then Postal (RSK-002), where the key is an authority boundary
   and a change of key needs care with mail already addressed.

## Ruling: where the resolver lives (user, 2026-12-25)

"There's already a notion of a 'sister' SBCL app that may be loaded into
orrery but as a separate ASDF package (People for ex and Projects etc sit
uneasily in a WM) - this is where it belongs."

- **Ideal.** The resolver, like the project model itself, belongs to the
  sister application (IDE-040, IDE-041): a Common Lisp program for projects,
  people, intents and planning, which orrery may load as a separate ASDF
  system. Orrery, zmux and Postal are its consumers.
- **Current.** The only part of that application that exists is
  `orrery/projects`, a separate ASDF system in this repository
  (`projects/`), with tests that run in an image without orrery.
- **Path (the author's reading, not the user's words).** The resolver is
  written in `orrery/projects` and moves with that system when the sister
  application gets a home of its own. It does not go into `src/` or beside
  the `orrery` CLI.

This replaces the two options the sketch first offered (beside the `orrery`
CLI, or a new small package).

## Open

- Settled below: how a shell script (zmux) and a TypeScript launcher
  (Postal) call a Lisp system.
- Worktrees and jj workspaces outside any declared root: resolve through the
  main repository, or require `additional_roots`?
- A session or launch that started before the project was declared: keep
  its old project until it ends?

## Ruling: how other programs call the resolver (user, 2026-12-25)

- **Ruling (user).** A command: path in, project out. It becomes a standalone
  binary only if start time is prohibitive.
- **Measured** (this machine, 2026-12-25, a throwaway probe that loads
  `orrery/projects`, parses the real `projects.json` and matches the longest
  root; not the resolver itself):

  | form | wall time | size |
  |---|---|---|
  | `sbcl` loading the system through ASDF, compiled files cached | 0.29 s, 0.38 s (two runs) | none |
  | saved executable (`save-lisp-and-die`, uncompressed) | 0.01 s (three runs) | 193 MB on disk, 69 MB resident |

- **Reading (agent).** 0.3 s once per session or harness start is not
  prohibitive, so by the ruling no binary is built. The first run after a
  source change also compiles; not measured.
- **Ruling: installation (user, 2026-12-25).** This repository's flake
  installs the resolver as a second wrapped command beside `orrery`. The
  loaded form needs `sbcl` and an ASDF source registry that finds
  `orrery/projects` and jzon, which only `nix develop` supplies today; the
  flake already wraps the `orrery` client with what it needs (`orreryRun`).
  **Path, not ideal:** the wrapper moves when the sister application gets
  its own home.

## Open (2026-12-25, after the three rulings)

- **Ruled (user, 2026-12-25): the command reads the declarations file**
  through the library's own loader (`load-declarations`,
  `project-for-path`), not the JSON export, which the library writes and
  cannot read. A declarations file that fails to load makes the command
  print nothing and exit non-zero; the caller then uses its present rule.
  Not yet measured: start time including that load.
- **Ruled (user, 2026-12-25): the resolver finds the main repository
  itself.** "If it's responsible it may as well do it right." A path in a
  linked git worktree or a secondary jj workspace resolves as the same path
  in the main repository.
- **Chosen (agent, open to correction): the resolver is stateless.** A
  caller resolves once when a session or launch starts and keeps that
  answer until it ends, as zmux labels and Postal launch ids do now. A
  project declared later applies to later sessions.

## Proposed sketch (2026-12-25; awaiting agreement)

```
  PATH ──▶ in a linked worktree or secondary workspace?
             │ yes: rewrite as MAIN-ROOT/relative-path
             ▼
           longest declared root (project-for-path)
             │ none, and the path was rewritten: try the path as given
             ▼
           {"id","name","root"} on stdout, exit 0   |   nothing, exit 1
```

- **Rewrite, then match.** Mapping to the same relative path in the main
  repository, not to its root, keeps a project declared on a subdirectory
  of a repository correct in a worktree. The path as given is the second
  try, so an explicit `additional_roots` entry still wins when the main
  repository is undeclared.
- **Finding the main repository reads files, runs nothing.** A linked git
  worktree has a `.git` file naming its directory under the main
  repository, which holds `commondir`. A secondary jj workspace has a
  `.jj/repo` file naming the main `.jj/repo`, relative to its own `.jj` (seen in `.worktrees/sl-054`). No `git` or `jj` on `PATH`,
  no subprocess. To verify against both tools before relying on it.
- **Layers.** The rewrite is a pure function over a file-reading step, in
  `orrery/projects` beside `paths.lisp`; `project-for-path` is unchanged.
  The command is a thin entry point: load declarations, resolve, print.
- **Output.** One JSON object, `id`, `name`, `root`, the export's field
  names. Exit 1 with no output for "no project" and for a declarations file
  that does not load (the reason on stderr).
- **Tests** (pure, in `orrery/projects-tests`, with fixture directories and
  fixture declarations; none reads the user's files, STD-001): plain path;
  path in a linked git worktree outside the root; path in a secondary jj
  workspace outside the root; subdirectory project through a worktree;
  undeclared; broken declarations.
- **Out of scope here:** zmux (its IMP-020) and Postal (its RSK-002) change
  in their own repositories, afterwards.

## Done here (2026-12-25): the resolver and its command

The user agreed the sketch and the name. Built in `orrery/projects`:

- `projects/checkouts.lisp`: `resolve-project` (exported). It rewrites a path
  in a linked git worktree or secondary jj workspace to the same path in the
  main checkout, then calls `project-for-path`, then tries the path as given.
- `projects/command.lisp`: `print-project-for` and `main`.
- `bin/orrery-project-for [PATH]`, the flake package `orrery-project-for`, a
  section in `docs/projects.md`.

Evidence:

- `just gate` green: 474 checks in the library's suite (13 new tests), 33319
  in orrery's, lint 0 warnings.
- With the rewrite disabled the new tests fail (12 failure lines), so they
  test it.
- Real layouts, by hand: a `git worktree add` beside its repository and a
  `jj workspace add` beside its repository both resolve to the main
  checkout's project. Both tools write relative pointers in some cases; both
  forms are handled. A jj workspace also carries a `.git` file.
- The built flake package, run with an empty environment from `/`, answers
  in 0.29 s once compiled. Its first run compiles the library into
  `~/.cache/common-lisp` and prints the compiler's notes on standard error.

Not done, and why the issue stays open:

- **zmux** (its IMP-020) and **Postal** (its RSK-002) still derive their own
  project. The defect ends when they call the command. Each is a change in
  its own repository.
- **The command is not installed.** The package exists in this flake; adding
  it to the system configuration is the user's.
- **Orrery has no lookups to move** (checked 2026-12-25, correcting an
  earlier entry here that said it had). Nothing in `src/` or the user's
  config calls `project-for-path` or `projects-for-path`: orrery gets a
  project from the current context (`find-project` by id), never from a
  path. So orrery and the command cannot disagree today. The first orrery
  feature that maps a path to a project (a window's working directory, say)
  should call `resolve-project`.
- A cold-cache lint shows 2 style warnings in `src/wm/context.lisp`
  (`context-cell` called before its `defstruct`). They are not from this
  work and the warm gate does not see them: the class ISS-040 describes.

## zmux moved (2026-12-25)

- **Ruling (user): zmux uses the registry's `name`, not its `id`,** for both
  the `project` label and the session-name prefix. A zmux label holds only
  `[a-zA-Z0-9_-]`; a name always fits and is unique, an id need not fit.
  This replaces "id for identity" in the sketch above, for zmux. Consequence
  for IMP-211: the zmx picker's project filter must compare the project's
  name with the label. Postal's choice is still open.
- `orrery-project-for --field NAME` prints one text field alone, for callers
  with no JSON parser.
- zmux IMP-020 is resolved in `~/dev/zmux` (two commits, not pushed):
  `zmx-new` asks the command when it is on PATH, and falls back silently.
  Tried against the built command in real directories with `--identity`.
- Still to do: install the flake package (user); Postal (its RSK-002).

## Postal: survey and sketch (2026-12-25; no code changed, awaiting a ruling)

Survey by a delegate, read-only. Spot-checked by the author: the launcher's
derivation (`launcher/postal-launch.ts`, `projectAndWorktree`), the rally
refusal (`broker/core/rally.lisp`, `string/=` on project) and the listing
query (`broker/store.lisp`, `l.project = …`). The rest is the delegate's
report, not verified.

What the project is in Postal:

- One string, computed in one place (the launcher), compared exactly.
- It gates two things: which agents an agent may **list**, and whether two
  agents may **open a rally**. Send and reply are addressed by launch id and
  work across projects.
- Stored in `launches.project` and `rallies.project`. Mail, deliveries and
  claims reference launch ids, so a changed string orphans no mail.
- A running agent keeps its string until its harness is started again. The
  hazard of any change is a mixed period: agents of one repository under two
  strings cannot list each other or rally until the old ones restart.

What the registry name does and does not fix:

- It gives Postal the same project as orrery and zmux (this issue).
- It does **not** close Postal RSK-002 (same-named repositories share an
  authority scope). An undeclared directory still falls back to its base
  name, which can equal a declared project's name.

Options:

- **A. Launcher only.** `projectAndWorktree` asks `orrery-project-for
  --field name` first and falls back to today's derivation. No broker
  change, no migration. Uses `name`, as zmux does, so a session's label and
  its agents' project agree.
- **B. A, plus a separate authority key.** A new registration field (the
  declared project's root, else the real path of the git common directory)
  that the broker compares for listing and rallies; `project` becomes the
  display label. Broker, both validators, a migration. This is the fix
  RSK-002 itself names.

Postal's own process (its boot file) requires a slice with a design and an
approved plan before code changes, so either option is opened there, not
done from here as zmux's was.

## Postal moved (2026-12-25)

The user ruled that this needed a backlog item and a sketch, not a slice.
Option A was built as Postal IMP-012 (resolved; two commits in
`~/dev/postal`, not pushed): the launcher asks `orrery-project-for --field
name` and falls back to its own derivation. Postal's gate passed. Postal
RSK-002 stays open, with a note there.

All three programs now ask one resolver. What remains is outside the code:

- Install the flake package `orrery-project-for` so the command is on PATH
  (user's system configuration). Until then zmux and Postal behave as before.
- Ship zmux (`just ship` there) and Postal (push; rebuild the homes).
- Declare the repositories that should agree (`~/dev/orrery.el` is not
  declared, so it keeps `orrery_el` in zmux and `orrery.el` in Postal).
- IMP-211: the zmx picker filter should compare the project's name.
