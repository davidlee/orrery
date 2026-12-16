inq-9 for SL-037: when the strip is drawn at rest although its camera changed.

The strip eases only when both hold:

- the last render drew this cell's tiles as a run-h strip with no tile zoomed;
- the new target plan is a run-h strip with no tile zoomed.

Otherwise it is drawn at rest, and any motion in progress is dropped. The rule covers a context switch, the first display after a restart, tiles that were hidden, a root changed between run-h and another rule, and entering or leaving a maximised or fullscreen tile. A zoomed float leaves the tiles' motion alone, unless it hides them.
