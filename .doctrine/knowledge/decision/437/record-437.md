# DEC-437: Picker flag keys: a request maps captured chords to source arguments that toggle; the plugin captures ctrl+h and ctrl+o

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->


Amendment 2026-12-23 (SL-050 plan review, RV-291 F-7; user ruling): the second flag chord is ctrl+o, not ctrl+a. A captured chord is consumed before the focused input (noctalia panel_manager.cpp, plugin_panel.cpp), and noctalia's input binds Ctrl+A to select-all (line start in readline mode) and its default keybinds name it SelectAll, so capturing it took that from the query in every picker kind. Free in noctalia at 454e206eb: Ctrl+D, G, H, I, J, L, M, O, Q, T. Ctrl+O was chosen: "others / outside the project", tripping no expectation that applies in a picker; Ctrl+G (global) was rejected for the Emacs C-g quit reflex. Ctrl+H stays: noctalia's input does not treat it as backspace.

Amendment 2026-12-23 (RV-292 F-2): the consequence holds under noctalia's default keybinds. Capture yields to the configured Cancel binding, so a user who rebinds Cancel to ctrl+h or ctrl+o loses that flag to the host. A Validate rebound to a flag chord loses to the panel (RV-292 F-2 contest).
