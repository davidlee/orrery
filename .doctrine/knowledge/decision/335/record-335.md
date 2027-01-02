SL-036 inq-7. The command targets the current context, not a pin or pad merely holding keyboard focus. Include tiled and floating occurrences, ignoring the current selection. Select occurrences suppressed by their own or an ancestor minimise mark; ordinary inactive tabs and rule-derived accordion folds do not count. A minimised container contributes every descendant window, so its grouping/layout is lost through normal detach semantics. Other contexts occurrences stay untouched; a window becomes an orphan only when no attachments remain, and no client is closed. Reuse the existing batch detach operation and its history cleanup. Focus falls back to an eligible remaining window without restoring anything automatically. The command is detach only, not a move elsewhere.


## Amended 2027-01-02 (SL-058 reconcile, REV-074)

With several outputs, `detach-minimised` removes what is minimised in the focused output's cell of the current
context, and not in the context's other cells (RV-329 F-18).
