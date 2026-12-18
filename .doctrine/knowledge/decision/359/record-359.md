The pool of Super+Alt+arrow directional focus (and the candidates DEC-358 adds to the switcher) is:

- every item default directional focus offers (DEC-027, DEC-250);
- each inactive tab, as its own rect, standing for the window a press on that tab focuses. One pure function derives a placed :tab bar's per-tab screen rects; bar-press-regions uses the same function, so a press and a key cannot disagree about a tab's box;
- each minimised window's bar;
- a minimised container as one candidate, its strip, standing for the window a press on that strip focuses. Pending, the container previews restored; commit restores the container and leaves the marks of windows minimised inside it (DEC-331), as a press on its bar does;
- a minimised window inside an inactive tab is one stop: landing on the tab previews the tab active and the window restored; commit does both.