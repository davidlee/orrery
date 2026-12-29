# IMP-273: scripts/arch-guest: make and start the Arch test guest from the host

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

A login to an installed orrery is tried in an Arch virtual machine. Its inside is scripted
(`scripts/setup-arch-guest`, SL-057); its making is not. The host's side was done by hand for
SL-057 PHASE-12, and what is left of it exists only in the author's
`~/.local/share/orrery-sl057-guest`, which is to be deleted.

Wanted: one host-side script, `scripts/arch-guest`, that

- downloads the Arch image that `setup-arch-guest` names, and checks its checksum;
- makes the disk and an SSH key, copies a package and `setup-arch-guest` in, and runs it;
- keeps a clean copy of the disk, and starts from it: a fresh guest, or the last one again.

To take from that directory: `start` (fresh, `again`), `guest.conf` (quickemu; user network,
SSH on 127.0.0.1 only, no 3D, a QMP socket) and `on` (SSH with a key and known_hosts of its
own). `start` shares no directory of the host, which should stay so. `qmp`, `login` and `in`
drive the guest without a person. Whether they are worth keeping is open.

`scripts/` is in the release archive (`CONTENTS`, `packaging/archive.py`), so this changes its
digest. Best done with RSK-016's repair, which changes it anyway and needs a login test.

## Done (2026-12-30)

`scripts/arch-guest make PACKAGE | start [again] | ssh [COMMAND...]`, as sketched and agreed.

- Plain QEMU, not quickemu. The last guest is an overlay on the clean disk, not a copy.
- `qmp`, `login` and `in` are not kept: QEMU's own monitor, on a socket, sends keys and takes
  pictures (the script's header says how). Take pictures as PNG: QEMU's PPM slants when the
  width is not a multiple of 4, and the guest takes its width from the window.
- One guest at a time, by a lock that QEMU inherits. Without it, `make` would have reached a
  running guest on the shared port and set that one up.

Tried with SL-057's package: `make` (84 s with the image's download), `start`, a login with two
terminals, `start again` (a file made before is there), `start` (it is not), `ssh`; a second
`start` and a `make` while one ran, refused; a `make` with a package that is none, status 1 and
the clean disk as it was. Gate green. No unit test: with QEMU and ssh stubbed it would repeat
the script.

Found in RSK-016's use, and repaired there: a `make` that failed left its QEMU running, since
the shell around it was killed and not QEMU. `boot` now becomes QEMU.
