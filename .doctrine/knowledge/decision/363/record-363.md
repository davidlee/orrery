- The candidate closes, or no shown cell holds it: the switch drops it and goes on (REQ-067, unchanged); a pending step ends uncommitted, the focus as before the gesture.
- The candidate moves to another cell, or the display changes: both gestures end uncommitted (DEC-284, unchanged).
- The candidate is minimised mid-gesture (control socket, client request): it stays a candidate in both gestures, previewed restored (DEC-357, DEC-358). `minimise-item` no longer drops minimised windows from a pending switch.
- Other windows open or close: the candidate stays. A pending step holds only its subject and cell (DEC-364); each step reads the candidate's rect from the current pool, so a reflow never leaves a stale origin. This amends DEC-361, whose `pending-step` held the pool rect too; DEC-360's origin rule is unchanged.


Amended 2026-12-19 (SL-041 reconcile, user agreed; DEC-364; user ruling RV-262 F-1): a step whose subject no longer resolves is not ended. It stays pending and unresolved, previews nothing and commits nothing, until it resolves again or the mode ends; a closed window or dissolved container never resolves again. A container stop re-derives its window on every read: when its current window closes or is minimised mid-gesture, the container's next open window becomes the candidate. A window stop that is minimised stays the candidate, previewed restored.
