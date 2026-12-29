# DEC-001: Vendor and patch cl-wayland-client rather than depend on upstream

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->

## Amendment 2026-12-30 (SL-057, RV-320 F-7)

The generator reads the protocol XML from copies in `protocols/`, not from the flake's river, so that a build needs no development shell. `just protocol-drift`, part of the gate, compares the copies with the development shell's files. The fork supplies five of the River protocols; that XML being present says nothing of what the running river offers.
