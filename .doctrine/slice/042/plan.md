# Implementation Plan SL-042: Ship the noctalia picker with orrery: promote the config prototype

Prose companion to `plan.toml`. Narrative only — no queried data lives here
(the storage rule); the phase list, criteria, verification, and links are
authored in the TOML. Use this for the plan's rationale and sequencing.
<!-- Reference forms: `lib:reference/glossary.md` § reference forms. -->

## Overview

orrery first, plugin second, config last. Four phases change orrery and are
tested in Lisp. Two build the plugin under `contrib/noctalia`. The last edits
the user's config and is where the user confirms the pickers live.

```text
PHASE-01 encoding; windows + contexts fields      PHASE-04 attach focuses a held window
        |                                                  |   (independent; may run in parallel)
PHASE-02 tree fields                                       |
        |                                                  |
PHASE-03 plan query  (needs PHASE-01's null encoding)      |
        |                                                  |
PHASE-05 plugin pure modules  (fixtures in PHASE-01/02's shapes)
        |                                                  |
        +---------------------+----------------------------+
                              |
              PHASE-06 panel, preview, flake, docs
                              |
              PHASE-07 retire config copies; VH; perturb
```

## Sequencing & Rationale

- **Encoding before the fields that use it.** PHASE-01 adds `:number`,
  `:params` and null `:symbol`, then the two cheapest field sets (`windows`,
  `contexts`), whose readers already exist or are one line. PHASE-02's tree
  fields need `:number` and `:params`; PHASE-03's output item needs null `:id`
  and `:symbol`.
- **Tree fields alone.** PHASE-02 changes `tree-items`' signature and must keep
  every tree line byte-identical; it is the slice's main regression risk on the
  picker lines, so it gets a phase with exact-string tests and nothing else.
- **The plan query carries the one arrange refactor.** Extracting `zoomed-plan`
  from `replan` touches the arrange path. Existing zoom and arrange tests,
  unedited, are the evidence (PHASE-03/EX-2), and `just perturb` at PHASE-07
  runs the integration suite over it.
- **Attach is independent.** PHASE-04 touches only `attach-window` and its
  tests. It is ordered fourth for a single-lane run but needs nothing earlier;
  it can run in its own jj workspace beside PHASE-01–03. PHASE-07 needs it
  (`*attach-and-focus*` goes).
- **Pure Luau before the panel.** PHASE-05 lands the leaf modules and their
  tests in the gate before any panel code moves, so PHASE-06's rewrite of
  `pick.luau` is wiring over tested logic. Its fixtures copy the promoted
  shapes, so it follows PHASE-01 and PHASE-02 (PHASE-03's shape matters only to
  `preview`, in PHASE-06).
- **Panel, preview and packaging together.** PHASE-06 needs every query, so it
  follows PHASE-01–05. Its live checks are CLI-level (VA-2): the prototype in
  the config still holds the id `orrery/picker` and the source name `orrery`,
  so the shipped panel cannot be loaded beside it. The live panel check moves
  to PHASE-07.
- **Config last, by agreement.** PHASE-07 is the only phase that edits
  `~/.config/orrery` (inq-10). The agent lists the changes and waits for the
  user's assent (EN-2), swaps the source, and the user confirms the pickers
  (VH-1). `just perturb` (POL-002) runs here, once, at slice end.

## Risks and mitigations

- **`luau` in the jail.** The gate runs in jails with no nix daemon (CHR-021).
  Adding `luau` to the dev tools must make it resolvable there; PHASE-05/EN-2
  stops and asks if it does not.
- **Fixture drift between Lisp replies and Luau fixtures** (DEC-388's accepted
  consequence). PHASE-06/VA-2 reads the live replies against what the plugin
  reads; VH-1 catches the rest.
- **Hidden plan visibility cases.** PHASE-03/EX-5 and EX-6 name each visibility
  rule the design states (minimised, inactive tab, zoom cover, hidden floats,
  floating containers) so none is left to the implementer's reading.
- **Held-attach side effects.** PHASE-04/EX-3 and EX-4 test the keyboard and
  gesture effects RV-249 F-39 surfaced, not only the focus.

## Commitment ledger

`commitment-ledger.toml` quotes the design's commitments and maps each to the
exit criteria that satisfy it.
