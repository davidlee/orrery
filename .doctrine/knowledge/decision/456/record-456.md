# The attribute designator

Settled in SL-052's design inquiry inq-4, user 2026-12-24 ('yes'). The user's advisor agent argued for refusing ambiguity over cycling: move-window, detach-window and set-window-attributes also take designators, and cycling over a domain that includes orphans and hidden-pad windows can stick on an unfocusable match. The operator table leaves room for prefix, suffix, substring and regex operators (CSS-selector style ^= $= *= ~=); a regex operator is a dependency decision (cl-ppcre) for later, and broader matches would pair with a filter on the windows query.
