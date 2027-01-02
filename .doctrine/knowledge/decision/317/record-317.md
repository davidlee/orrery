SL-035 inq-3. Hiding a context's own floats is a choice about that context's windows. The flag is kept per context and saved with it: switching to another context shows that context's floats by its own flag, and switching back finds the first context's floats as they were left.


## Amended 2027-01-02 (SL-058 reconcile, REV-074)

The question reopened here is answered by DEC-523: the flag stays on the context, and covers every output. The
decision stands. One of its reasons, that a context holds one cell until IMP-004 (DEC-093), no longer holds.
The first sentence of the rationale carries it.
