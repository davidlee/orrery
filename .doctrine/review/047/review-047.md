# Review RV-047 — design of SL-011

Adversarial-review ledger. Structured findings live in the sister
ledger toml; this prose companion carries the reviewer's framing.

## Brief

<!-- Pre-reading + lines of attack: what this review is probing, the invariants
     it must hold the subject to, and where the bodies are likely buried. Seeded
     at `review new`; the reviewer fills it before raising findings. -->

Review revision 29 of the SL-011 design against its accepted decisions, the
current WM and session code, and the documented client entry points. Trace
listener ownership across start and stop, command outcomes across the mailbox,
and the table's view across init and redefinition. Check the CLI over a real
temporary Unix socket and check the proposed verification against failures
that can leave the WM or a shell caller apparently healthy.

The local probes used disposable sockets and the current `call-in-wm` and
`await` forms with a stub WM in SBCL. Pi cross-checked the command and picker
clauses in a read-only run. The window-only `attach-window` call is covered
by the existing optional context default and the draft's tab parsing rule.
The probe evidence concerns the draft and existing primitives.

## Synthesis

All eight findings are verified against the design through revision 43. Startup
leaves any existing path alone. Stop and failed-start rollback keep the bound
descriptor open through the ownership check and any unlink. Disposable Linux
socket probes preserved replacements while the original descriptor stayed open
and removed the unreplaced endpoint during ordinary cleanup.

DEC-121 records the operational tradeoff. A crash may leave a path that needs
manual cleanup. During stop, another program of the same user can still remove
and replace the endpoint between the ownership check and the unlink. The phase
tests specified in the design provide the future implementation evidence.
