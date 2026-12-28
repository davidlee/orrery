# IMP-259: Expose Firefox private browsing status per Orrery window

Panopticon SL-011 needs to distinguish ordinary and private Firefox focus
before persisting desktop titles or attributing typing. Firefox extension
capture already skips incognito tabs, leaving no positive private signal.
Firefox tab.windowId and Orrery window ID have different namespaces.

Investigate a reliable association using IMP-238's Firefox integration.
Expose private, ordinary or unknown in snapshots and updates. Never infer
ordinary from a missing report. Document how a consumer can obtain status
before recording the first title. Avoid disclosing private titles or URLs
to establish the association.

Verify simultaneous ordinary and private windows with identical titles,
focus changes, close and ID reuse, extension outage, late classification
and subscriber reconnect. Coordinate downstream capture with Panopticon.
