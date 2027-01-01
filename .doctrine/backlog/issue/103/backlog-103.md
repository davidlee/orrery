# ISS-103: A second restart can forget that the keyboard was in a pad

Found by the second read of SL-058's audit repairs (RV-329, reader R2): one of 24,000 random runs, and none of 48,000 on the
build before the repairs (8907e169). After a second restart, the keyboard is no longer in the pad it was in. No window is concerned.

The cause is not known. The run was made on 455d0b62, before the last repairs of the audit (the one in `resume-pad-focus` among
them), so first see whether it still happens. Script: `.doctrine/state/slice/058/audit/R2/one2.lisp`, seed 11036, in the workspace
`sl-058` (gitignored).
