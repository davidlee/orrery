# IMP-008: State-change feed for external programs

Deliver REQ-026: external programs subscribe to WM state changes, so a bar
(noctalia, waybar) shows current state and a script collects usage metrics
and event histograms.

Wanted before orrery is the daily WM: the author collects these metrics
from umbriel's IPC today, and PRD-001 §5 lists it as an acceptance gate.

Blocked on the form of the external interface (QUE-002), which the feed
shares with queries and actions (REQ-020). PRD-001's OQ-8 holds the event
vocabulary; the umbriel metrics scripts are the reference consumer.
