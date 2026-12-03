# IMP-018: tree-cycle-weight: step a child's weight through a preset list

Raised by the user during the SL-003 design (2026-12-04).

A pure edit `tree-cycle-weight` that sets a child's weight to the value
after its current one in a list of presets, wrapping at the end, and
taking the first preset when the current weight is not in the list.

Open before this can be built:

- There is no way yet to define the set of presets (a documented variable,
  a rule trait or a container param are the candidates).
- Whether a preset is a raw weight or a share of the container. Weights are
  relative to siblings, so "half the container" is not a fixed weight;
  umbriel's `setHeightFraction` (`src/layout/master.cpp:1001-1021`) rescales
  a row's weight against the others to reach a target share.

Builds on SL-003's `tree-set-weight`.
