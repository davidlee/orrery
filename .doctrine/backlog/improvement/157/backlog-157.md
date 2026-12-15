# IMP-157: Click a window's title bar to focus its window

Follows CHR-036 and IMP-067 (user, 2026-12-15): tabs and folded strips took a
press and a title did not.

A title gets one press region over its whole box, as a folded strip has
(`bar-press-spans`, `src/model/chrome.lisp`). A container's title focuses the
window it captions. A float has no title yet, which is a
missing feature: IMP-158.
