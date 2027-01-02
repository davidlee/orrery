# DEC-524: An output is recognised by its description and its connector, best match first

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->


Identities that arrive in different manage sequences are matched separately, and a match is not undone. So of two displays with one description, one that changed socket and is identified first can take the other's layout. Accepted as the same loss (RV-321 F-4). Of several monitors with the description, the one used last is taken.


## Amended 2027-01-02 (SL-058 reconcile, REV-074)

An output that matches none starts empty only while another is connected. With none connected it takes over
the monitor used last, with its layout, pads, hold and keyboard (the user's ruling of 2027-01-01). The
description is saved whole, as river gives it; its connector is left out only when two are compared. No
monitor is ever forgotten (RV-329 F-2; the user's ruling of 2027-01-02).
