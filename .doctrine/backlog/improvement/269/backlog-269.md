# IMP-269: Bound the size of the session supervisor's log

`$XDG_STATE_HOME/orrery/session.log`, written by packaging/orrery_session.py (SL-057),
is only ever appended to. It has River's, orrery's and the ready hook's output, so a
bar that logs a lot fills it over months.

Simplest sufficient fix: when the outer mode starts and the file is over a few MiB,
rename it to `session.log.old` before opening it. Nothing holds it open then, since one
graphical session per account is assumed.
