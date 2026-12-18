# Implementation Plan SL-042: Ship the noctalia picker with orrery: promote the config prototype

Prose companion to `plan.toml`. Narrative only — no queried data lives here
(the storage rule); the phase list, criteria, verification, and links are
authored in the TOML. Use this for the plan's rationale and sequencing.
<!-- Reference forms: `lib:reference/glossary.md` § reference forms. -->

## Overview

orrery first, plugin second, config last. Four phases change orrery and are
tested in Lisp. Four build the plugin under `contrib/noctalia`. The last edits
the user's config, and the user confirms the pickers live.

Phase ids are immutable; PHASE-08 and PHASE-09 were split out of PHASE-06 at
plan review (RV-261 F-6). The array order in `plan.toml` is the run order:
01 02 03 04 05 08 06 09 07.

```text
lane A (serial: shared files)        lane B          lane C
PHASE-01 encoding; windows,          PHASE-04        PHASE-05 Luau modules
         contexts; luau in tools     attach (held)   (literal fixtures; needs
        |                                 |           luau from PHASE-01/EX-8)
PHASE-02 tree fields                      |                |
        |                                 |                |
PHASE-03 plan query                       |                |
        |                                 |                |
PHASE-08 preview (needs 01, 03)           |                |
        |                                 |                |
        +--------------+------------------+----------------+
                       |
          PHASE-06 panel (manifest, pick.luau)   -- VA in a nested river session
                       |
          PHASE-09 flake package, READMEs        -- host: nix build
                       |
          PHASE-07 config retired; user promotes and restarts; VH; perturb
```

## Sequencing & Rationale

- **Tools before need.** PHASE-01 adds `luau` to the flake's tools, unused, so
  the dev-tools closure jails mount holds it long before PHASE-05 puts
  `luau-test` in the gate (CHR-021). Jails need one dev-envs rebuild, which is
  the user's.
- **Encoding before the fields that use it.** PHASE-01 adds `:number`,
  `:params` and null `:symbol`, then the `windows` and `contexts` fields.
  PHASE-02's tree fields need `:number` and `:params`.
- **Tree fields alone.** PHASE-02 changes `tree-items`' signature and must keep
  every tree line byte-identical. Its tests are unit tests in `t/control.lisp`
  (`control-headless` runs only in the integration suite, outside the gate);
  the exact-line tests in `t/commands.lisp` stand unedited.
- **The plan query carries the one arrange refactor.** Extracting `zoomed-plan`
  from `replan` touches the arrange path. Existing zoom and arrange tests,
  unedited, are the evidence, and `just perturb` at PHASE-07 runs the
  integration suite over it. PHASE-03 needs no PHASE-01/02 code; it follows them
  only because it edits the same files.
- **Parallel lanes.** PHASE-04 (attach) and PHASE-05 (Luau modules) need
  nothing from lane A's code and touch disjoint files, so each may run in a jj
  workspace of its own. PHASE-05 tests over literal replies in the design's
  shapes; PHASE-06's nested-session check catches drift.
- **Preview, then panel, then packaging.** PHASE-08 needs only the `windows`
  fields and `plan`. PHASE-06 wires `pick.luau` over the tested modules and
  `preview`; its live check runs a nested river session from the slice head,
  because the prototype in the config still holds the plugin id and source
  name, and nothing is promoted yet. PHASE-09 needs `nix build`, so it runs
  outside a jail, after `contrib/` is committed.
- **Config last, by agreement, then promotion.** PHASE-07 is the only phase
  that edits `~/.config/orrery` (inq-10). The agent lists the changes and waits
  for the user's assent, edits the config, and the user promotes and restarts;
  then the user confirms the pickers (VH-1). `just perturb` (POL-002) runs here.

## Risks and mitigations

- **`luau` in the jail.** The gate runs in jails with no nix daemon (CHR-021).
  PHASE-01 adds `luau` early; PHASE-05/EN-2 stops and asks if a jail still
  lacks it. Once `luau-test` is in the gate, a workspace on an older closure
  fails the gate.
- **No promotion mid-slice.** The config calls `orrery.commands::context-item`
  with two arguments; PHASE-01 makes the rank a third. Promoting any revision
  from PHASE-01 on before PHASE-07's config edit breaks the live context picker.
  Promotion is the user's (PHASE-07/EX-6).
- **Fixture drift between Lisp replies and Luau fixtures** (DEC-388's accepted
  consequence). PHASE-06/VA-2 reads nested-session replies against what the
  plugin reads; VH-1 catches the rest.
- **Hidden plan visibility cases.** PHASE-03/EX-5 and EX-6 name each visibility
  rule the design states (minimised, inactive tab, zoom cover, hidden floats,
  floating containers) so none is left to the implementer's reading.
- **Held-attach side effects.** PHASE-04/EX-3 and EX-4 test the keyboard and
  gesture effects RV-249 F-39 surfaced, not only the focus.

## Commitment ledger

`commitment-ledger.toml` quotes the design's commitments and maps each to the
exit criteria that satisfy it.
