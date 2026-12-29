# IMP-270: Super+Shift+slash without noctalia's keys plugin: say so, and don't take the next key

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Super+Shift+slash enters root-keys-mode, whose help only noctalia's orrery/keys plugin shows.
Without it nothing appears, and the mode takes the next key: in SL-057's clean guest a new user's
first typed letter was lost. The other keys whose program is missing say so on screen (DEC-514).
The command could check whether the plugin is there, or orrery could draw the help itself.
