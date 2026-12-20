`nix develop` sets `SOURCE_DATE_EPOCH` to 1980. Fontconfig stamps the caches it writes with
that, so the cache of a directory with a real date (`~/.local/share/fonts`) never matches and
each process scans all the fonts. The rewrites queue on a lock: twelve processes started at
once ended at 0.8, 1.5, ... 8.9 s (measured 2026-12-20).

The integration suite failed in `spawn-windows` from this (SL-043 `notes.md`, "Why
integration failed"). `suite-env` in the `justfile` now sets `XDG_DATA_HOME=/var/empty`, which
hides those fonts. A client started by hand from the dev shell still meets it.
Check: `FC_DEBUG=16 fc-match monospace`, and compare "cache checksum" with "dir checksum".
