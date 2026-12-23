# ISS-074: The facade does not export the windows query, so config finds a window by shelling out to orrery --json windows

Found in IMP-211's config prototype (`go-to-zmx-session`,
`~/.config/orrery/projects.lisp`). The prototype finds a session's window by
title. `orrery-user` cannot call the `windows` query, so the command spawns
`orrery --json windows | jq …` over the socket. That is the same kind of gap as
ISS-070, where the parameter types are not exported.

Fix: export the `windows` query, or a lookup over it, from the facade. Then
document it (CHR-051).
