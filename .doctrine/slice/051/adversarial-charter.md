# SL-051 adversarial design charter

Read this first, then `doctrine show SL-051`. Agreed with the user on
2026-12-23. This charter is a working note (authority tier 5): it says how
the two seats work together. The skills, the slice and the user outrank it.

## The seats

| seat | model | does | never does |
|---|---|---|---|
| **designer** | Opus (Claude Code) | runs `/research` and `/design`; proposes; records every decision and the draft through the design verbs; disposes findings on the review ledger | records an act for the user; writes the design without the critic seeing it |
| **critic** | GPT (Codex) | reads code and governance to falsify the designer's proposals; raises findings on the review ledger; proposes alternatives | writes to the design run, `design.md`, or any `.doctrine/` file except through `doctrine review` verbs on this slice's ledger |
| **user** | the human | watches; steps in when asked or when they like; accepts the design | is not on the critical path |

The designer is the only writer of the design run. The critic is the only
raiser on the ledger. One writer per artefact keeps the run consistent.

## Stages

```
0 research    designer alone          → .doctrine/slice/051/research.md
1 inquiry     rally, no referee       → DEC-/design run decisions
2 draft       designer alone          → design.md (materialised)
3 review      rally, referee doctrine-rv on the design RV → dispositions
4 acceptance  user                    → design locked
```

### 0. Research

The designer runs `/research` for SL-051 and commits `research.md`. Then it
sends the critic one postal message: the research's path and the list of
questions it expects the inquiry to settle. The critic may answer with
questions the list misses before stage 1 starts.

### 1. Inquiry

The designer starts the run (`doctrine design start SL-051`) and opens a
rally with the critic (`postal_rally_open`, no referee, `limit` 20). The
rally passes the turn with each message.

- One question per turn. A designer turn: the question, the options, the
  evidence (file and line, or a probe), and its proposal. A critic turn:
  agree, or attack with evidence and an alternative.
- End every turn with a one-line position: `POSITION: <option> — <reason>`.
- Separate evidence (read in code, run in SBCL) from inference. Mark each.
- A question is settled when both positions match. The designer then records
  it through `doctrine design apply`, and starts the next question.
- **Deadlock:** after three round trips with no agreement on one question,
  the designer writes both positions, one paragraph each, to the user and
  stops the rally. The user rules; the designer records the ruling as theirs.
- When the rally reaches its limit with questions open, the designer opens a
  new one. Prefer a fresh critic session for it: a wake of a large idle
  session costs its whole context.

### 2. Draft

The designer writes the draft through `doctrine design apply` and
`doctrine design materialise`, then diffs the materialised `design.md`
against the intended text (see the memories below).

### 3. Review

The designer opens the ledger
(`doctrine review new --facet design --target SL-051 --raiser critic
--responder designer`) and opens a rally with the referee:
`referee: doctrine-rv`, `ref: RV-NNN`, `mine: designer`, `theirs: critic`.
The referee keeps the turn. The critic raises findings with
`doctrine review raise`. The designer disposes each one on evidence
(`/feedback`): it accepts and revises the design, or contests it with
evidence. A contested finding the two cannot settle goes to the user, as in
a deadlock.

### 4. Acceptance

The designer gives the user a short summary: the decisions, the findings and
how each was settled, and anything still contested. Then it asks for a plain
"accepted". Only after that reply does the designer record the acceptance,
citing the reply. The critic never records it.

## Stop and ask the user

- Scope: a change to the slice's objectives or non-goals, or a split.
- An ADR. Objective 5 expects one ("a command is a transaction over WM
  state"). Drafting it is in scope. Accepting it is the user's act.
- A deadlock, as above.
- Anything hard to reverse, or outside this slice's files.

## What both seats need

- Governing: ADR-002, ADR-003. Standards STD-002 to STD-005 for tests.
  Load them with `/canon`, or `doctrine show`.
- Memories, retrieved by the designer for both seats:
  - `mem.fact.sbcl.interrupt-is-serious-condition`: an interrupt and a
    timeout are serious conditions, not errors.
  - `mem.test.a-manage-sequence-swallows-what-escapes`: a test that only
    checks "nothing was sent" can pass while every press signals.
  - Design-run mechanics (user memories): strip each section body to one
    trailing newline; create one `sec-` per `design apply` submission, or
    the sections are sorted; a top-level `acceptance` field in `design apply`
    records the user's design acceptance, so put it on the `cp-` create
    only; print the `doctrine design tree` invocation for the user and
    record the graph review on their behalf.
- Codex can exit in the middle of a turn with only an interim note. The
  critic writes its findings to the ledger as it goes, not at the end.
- Ids collide across jj workspaces. Work in the default workspace, or check
  the highest id on every head before minting.
- Tests run in a fresh `nix develop -c just …`.

## Cost

The rally keeps both sessions warm. Keep turns short. Run long reads of code
through a pi worker (`quotient`) where the conclusion is all that is needed,
and keep the seat's own context for judgement.
