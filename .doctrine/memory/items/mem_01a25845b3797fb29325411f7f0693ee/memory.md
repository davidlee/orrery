`doctrine show RFC-NNN` synthesises the toml plus the id-named prose file; it
ignores other `.md` files in the same directory, and `doctrine validate` does not
complain about them. So an RFC folder can carry supporting documents.

Precedent: RFC-003 holds `rfc-003-identity-audit.md` and `rfc-003-v1.md`.
RFC-004 (`learning-from-xmonad`) holds four research files, an adversarial
critique, a disposition and a tensions file.

Convention worth keeping (RFC-004's shape):

- prefix every extra file with the RFC id (`rfc-NNN-<kind>.md`) so a bare `ls`
  sorts them with their RFC;
- separate the tiers in the filenames and in a provenance comment at the top of
  each file: `research-*` is observation (every claim `file:line`, inferences
  marked, method and limits stated), `critique-*` is someone else's voice
  reproduced faithfully, `disposition` and `tensions` are **interpretation** —
  argument, labelled as such, with the evidence each verdict rests on;
- put a provenance comment first, since the file is invisible to the CLI and a
  later reader meets it cold;
- keep the RFC itself a map: the questions and what is settled, with each
  question's dossier in the folder rather than in the body.

An RFC whose purpose is interrogation — rather than a proposal to accept — reads
much better this way: the observations can be trusted or falsified on their own,
without the author's conclusion standing behind them.
