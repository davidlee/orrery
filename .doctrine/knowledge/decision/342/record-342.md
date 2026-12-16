inq-11 for SL-037: what the run-h root's :duration and :easing accept. Amends DEC-330; its defaults stand.

- :easing is :cubic-out (the default) or :linear.
- :duration is a real number of milliseconds, 0 or more (default 180). 0 turns animation off.
- With any other value of either, the strip moves at once and one warning is logged for that scroll.
- Render reads both when a motion starts, so a change or a bad value takes effect at the next scroll, never per frame.

Evidence: restart state saves keywords and not other symbols (RESTART-DATUM-P answers NIL for CUBIC-OUT and T for :CUBIC-OUT), and leaves an unsaveable param out with a note.
