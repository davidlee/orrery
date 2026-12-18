SL-036 inq-4. Minimise suspends zoom rather than erasing it. A minimised occurrence cannot be active content or a zoom subject. Choose the next eligible child by existing history/order; if none remains, show no active content. A minimised container suppresses every descendant client without changing their individual marks; restoring the container leaves individually minimised children minimised. Send no size proposals to clients suppressed by minimisation. Distinguish this suppression from ordinary hidden tabs, which retain full-size proposals under DEC-034. Preserve maximised/fullscreen marks and client requests; restoring and focusing the occurrence applies its then-current zoom state. Continue with inq-5 to settle focus eligibility and explicit restore semantics.



Amended 2026-12-16 (user, design review RV-214 F-25): one exception. River does not start a window until the WM proposes a size for it, so a client that asks to open minimised would get no configure event and could not be closed. A window that has never been proposed a size is therefore proposed 0 × 0 once, even when suppressed. In river's protocol that lets the client choose its own size. It stays hidden, and is proposed its slot's size when restored.
## Note, 2026-12-18 (SL-036 reconcile, RV-246 F-3)

As built, the 0 × 0 proposal reaches every adopted window that river has not closed and that was never proposed a size: one minimised, one in a hidden pad or layer, and one that no context holds. This resolves ISS-048.
