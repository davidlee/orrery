`t/fixtures/requests.lisp` `requests-sent` wraps the thunk in `handler-case`, so a serious condition that escapes a manage sequence is recorded as a `(:warning "... failed: ...")` or `(:error ...)` entry in the returned list and the sequence is considered done. `eval-when`-free: the suite stays green.

Consequence: a test that asserts only "nothing was sent" (`(null (calls-named :op-start-pointer sent))`) passes while every press signs a type error. Two of the IMP-109 drag tests were in exactly that state (RV-094 F-3): `Super+MouseRight` over a gap called `resize-edges` with a NIL plan, and `call-guarded` reported "The value NIL is not of type ORRERY.MODEL:PLAN" on every such press, invisible to the suite.

Rule: when a test asserts that an input is ignored, also assert the sequence was quiet — `quiet-p` (no `:warning`, no `:error`) in t/fixtures/requests.lisp. "Nothing happened" and "nothing went wrong" are two different claims.

Measured: `(jj file show -r ytvuusq src/wm/drag.lisp)` + the extended test = 2 failing checks; with the fix, green.