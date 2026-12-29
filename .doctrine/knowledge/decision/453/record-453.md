# The claim, with optional placement and held windows

Settled in SL-052's design inquiry inq-2, user 2026-12-24.

The hold timer is a second self-wake mechanism beside the animation ticker (`src/session/ticker.lisp`). The user chose not to generalise the ticker now, on the condition that both sites carry a comment naming the other and saying to unify them into one wake service when a third similar case appears.


## Amendment 2026-12-24 (SL-052 inq-8, user 'agree')

Claim settlement and hold release/retry key on the claim's placement having happened, not on `window-new-p`. A held window is adopted, so its `new-p` is already clear. The current `settle-adopted-claims` (`src/wm/claims.lisp:132-144`) would settle a bound claim before late placement, and a failed late placement could then not be retried. A token hold ends at the earlier of the claim's deadline and the token TTL (DEC-458).


## Amendment 2026-12-24 (SL-052 drafting, RV-295 F-1; user 'yes')

A held window is an orphan, so `@ID` can edit its attributes before release. If writing the claim's attributes at release is refused under DEC-172's bounds, release reports a warning, places the window untagged and settles the claim. ADR-006's rollback already accepts this degradation, and release always finishes. DEC-172's merge contract is unchanged.

The hold timer calls `send-manage-request`, which moves with its helper `send` from `orrery.session` down to `orrery.wm`. The WM layer already owns the gate, the display and `send-manage-dirty`. No wake slot is added. The stranded-stop fixture's `encapsulate` follows the function.


## Amendment 2026-12-24 (SL-052 reviewing, RV-296 F-7; user 'yes')

`add-window-claim` keeps `context` as a required positional argument; `box` and the new slots (`attributes`, `token`, `token-expiry`, `hold-app-ids`) are keywords. This replaces "takes context, box and the new slots by keyword" in the consequences above.



## Amendment 2026-12-29 (SL-057 PHASE-06, the third case)

Orrery's own on-screen message, and next the lock's two deadlines, are the third case at which this decision says to unify the self-wakes. One wake service (`src/session/wake-service.lisp`, `src/model/wakes.lisp`) now replaces both the animation ticker and the per-hold SBCL timers. `wake-at` sets a deadline from any thread; one thread asks for a manage sequence at each deadline, and at each tick while a strip slides or a fold moves. The behaviour of held windows and slides is unchanged.

Two consequences replace the text above. There is no timer per hold. When the service has ended, `wake-at` answers NIL and a window that would wait is placed at once; one already waiting is placed at the service's last request.
