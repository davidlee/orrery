# IMP-171: Enable float title bars by default and fix their missing initial display

## Closed (2026-12-23): obsolete

The user reports no current fault with title bars: the toggle now acts on the
focused layer (changed earlier on 2026-12-23) and does what they intend. Their
config already sets `:title-bars t`, so a default-on constructor would change
nothing for them.

Evidence at closure, from the saved session state: the pinned context holds a
saved `:title-bars nil`, and postal and emacs hold `:title-bars t`, all left by
toggles. No code defect was found or reproduced. The 2026-12-16 symptom most
likely came from a saved override or from a build older than IMP-158's
float titles; not confirmed.

## Where it stands (2026-12-23)

From the scope:v1 status sweep: read-only pi workers checked the item
against slices, commits and code. [read] marks a claim seen in the code;
[inferred] marks one deduced.

- **Out of date in the text below:** Stale: `config/commands.lisp` gone; `config/init.lisp` is not tracked; toggle no longer calls `SET-STYLE` on the global setting; two toggles now write a context override, not merely fresh style objects.

## User intent and report

During SL-036 inquiry (2026-12-16), the user asked for float title bars to be on by default: they were absent in the live session, leading the user to believe the feature was not implemented. Toggling bars with Super+Shift+b twice makes them appear. This is a user-observed symptom, not yet reproduced or diagnosed by the agent.

The request said "make show-floating true by default". SHOW-FLOATING is the plan function; the current shared setting is :title-bars. Do not interpret this as permission to change tiled-window preferences or introduce independent settings without discussing the distinction.

## Verified context

- IMP-158 is resolved: float titles and plain bar dragging are implemented. Its accepted setting choice was one title setting for tiles and floats until a need for two appears.
- src/model/plan.lisp SHOW-FLOATING publishes titles under the style :title-bars setting.
- src/model/style.lisp has a default-off constructor, but config/init.lisp explicitly sets :title-bars t and :bar-height 22.
- config/commands.lisp has per-context title overrides and cached derived styles. TOGGLE-TITLE-BARS calls SET-STYLE with the opposite global setting; two calls return the global flag to its original value while producing fresh style objects.
- The live user config and live effective style have not been inspected. The repository config is not proof of what the session loaded.

## Sketch — investigate before changing defaults

1. Read the live config and inspect the effective style for the affected float/context. Check global setting, context overrides, and bar height. Prefer a config correction for a config-only cause; change no unrelated user preferences.
2. Reproduce the two-toggle symptom. Compare the effective style, published float bars and rendered chrome before and after; distinguish a configuration problem from stale plan/chrome or reload invalidation. Two toggles do not by themselves establish which layer is wrong.
3. Keep float titles available on initial startup and after reload without requiring a toggle. If existing default-on shipped config is sufficient, repair the faulty propagation rather than adding another setting. If float-only defaults require separating the shared setting, present that design choice first.
4. For a repository fix, agree the bounded implementation sketch and use behaviour tests before implementation. Tests must use shipped fixtures, never the user config (STD-001).

## Acceptance

- In the supported default configuration, a newly shown float has its title without a manual toggle.
- Startup/reload does not leave the rendered title state behind the effective setting.
- Explicit title-off choices remain respected, including context overrides and fullscreen behaviour.
- Two toggles leave both the setting and displayed bars in the same state as before when that initial state was correct.

## Boundary

This is a separate follow-up discovered during SL-036. It does not change DEC-333 (click, double-click and shaded drag semantics), and is not yet added to SL-036 implementation scope.
