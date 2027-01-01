# ISS-103: The display property test can rarely fail on a restart made while a display is not identified

Found by the second read of SL-058's audit repairs (RV-329, reader R2): one random run in 24,000 at 20 steps; still there at 6dbffa55.

The display used last is back while another output is not identified yet, so `settle-primary-seat` waits and the seat keeps the
other display's pad. A restart at that moment drops the pad, and the check says that the restart lost the keyboard. By reading, not
run: the WM drops the pad too once the output is identified, so the check is too strict, not the WM wrong. First confirm that.
Then exempt the case in `text-restarted` (`t/fixtures/displays.lisp`).

Script: `.doctrine/state/slice/058/audit/R2/one2.lisp`, seed 11036, in the workspace `sl-058` (gitignored).
