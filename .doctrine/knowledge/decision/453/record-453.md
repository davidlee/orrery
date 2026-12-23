# The claim, with optional placement and held windows

Settled in SL-052's design inquiry inq-2, user 2026-12-24.

The hold timer is a second self-wake mechanism beside the animation ticker (`src/session/ticker.lisp`). The user chose not to generalise the ticker now, on the condition that both sites carry a comment naming the other and saying to unify them into one wake service when a third similar case appears.


## Amendment 2026-12-24 (SL-052 inq-8, user 'agree')

Claim settlement and hold release/retry key on the claim's placement having happened, not on `window-new-p`. A held window is adopted, so its `new-p` is already clear. The current `settle-adopted-claims` (`src/wm/claims.lisp:132-144`) would settle a bound claim before late placement, and a failed late placement could then not be retried. A token hold ends at the earlier of the claim's deadline and the token TTL (DEC-458).
