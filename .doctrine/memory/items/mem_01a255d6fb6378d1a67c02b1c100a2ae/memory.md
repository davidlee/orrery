Chrome in the plan is derived from two kinds of thing and nothing else:

- **Containers.** A bar exists only where a container's rule declares `:reserve`
  (`tab-reserve` today), which cuts **one** rect off the container's rect;
  `placed-bars` walks `plan-containers`, and `bar-box`/`bar-drop`/`bar-key` key,
  place and drop that one bar per container entry. `:bar-height` in the
  container's params, else `style-bar-height`.
- **Windows.** Rings (`window-ring-strips`) and the shadow
  (`window-shadow-strips`) are drawn round a window's placement, and
  `client-origin` reads the size the client reports.

A **leaf** therefore has rings and a shadow and no bar, and nothing asks a rule
for chrome. So a layout that gives one band per child (a concertina) cannot show
a titled strip for a folded child: the strip is either the child's clipped
content (today's prototype) or an empty band. IDE-021 records the correction and
the two shapes a fix could take — the reserve becoming a list of bands, or bars
being placed per child — and that is the design question its slice inherits.

Also worth knowing: no bar takes a press. Every `:screen` chrome gets an empty
input region (`mem.orrery.chrome.roles`), so a strip drawn as a bar is not
clickable, and a strip drawn as clipped content is clickable exactly as far as
river's hit test agrees (QUE-011).
