Settled in SL-052's design inquiry inq-8, user 2026-12-24 ('agree').

wlroots 0.20.2's `wlr_xdg_activation_v1_add_token` (`types/wlr_xdg_activation_v1.c:422-435`) arms no expiry timer; only tokens wlroots mints itself get the 30 s timeout (`:74-85`). A registered token is destroyed only when an activation uses it (`:321`) or at display teardown (`:353`). A spawn matched by pid, a failed launch, a rollback or a client that never activates would leave its token in river for the session, on a list searched linearly.

The fork bounds it where the token lives. orrery and the protocol are unchanged. The advisor agent preferred the same option and contributed the failure-path, teardown and test points.

Because a spawn's `:lifetime` may exceed the token TTL, a claim's token hold ends at the earlier of its deadline and the TTL: once river can no longer accept the token, holding unrelated new windows buys nothing. Pid descent and `:match` still recognise the window until the claim's own deadline. At the default 10 s wait this changes no behaviour.


## Amendment 2026-12-24 (SL-052 reviewing, RV-296 F-10; user 'agree')

The pinned wlroots is 0.20.3, not 0.20.2; its token code is as described above.
