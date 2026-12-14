# ASM-006: The launchers a pad spawns set their app-id before first commit, so a claim can match at adoption

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->



Evidence 2026-12-14 (river source, relayed by the user): the river half holds and is not timing-dependent. A window reaches the WM only after its initial commit (river/XdgToplevel.zig:322); its first manage sequence always sends app_id before manage_start (Window.zig:435, :540-543; WindowManager.zig:337,346); wlroots applies set_app_id at once, not at commit (wlr_xdg_toplevel.c:245-259). Xwayland's app_id is its class, and may be cleared later. A later set_app_id reaches the WM in a later manage sequence (Window.zig:1261), so a late setter costs a late match, not a lost one, if the claim re-matches. Remaining unverified: the client half (phase-1 spawn-and-log). A null app_id is 'no app-id', distinct from the empty string.



Evidence 2026-12-14 (SL-030 PHASE-01 EX-9, client half, foot only per user ruling): headless river (WLR_BACKENDS=headless, the integration harness `with-headless-river` + `with-orrery`), a temporary `sb-int:encapsulate` trace on `orrery.wm::adopt-new-windows` printing each new, unclosed window's `window-app-id` before adoption (not committed). `foot --app-id pad-term sh -c "sleep 30"` was adopted with `app-id="pad-term" title="foot"` on its first adoption pass: foot sets its app-id before its first commit. Other launchers stay the user's to check (VH-1) when they define those pads.
Evidence 2026-12-15 (user, live session, SL-030 PHASE-01 VH-1): with pads
defined in the user's config for Spotify (`spotify`), 1Password (`1password`),
Signal (`signal-desktop`), Fastmail (`fastmail`) and Discord (`discord`), each
app landed in its pad on the first toggle. The user confirmed the list (RV-172
F-7). The client half holds for the user's launchers.
