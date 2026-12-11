The user chose option A on 2026-12-12 ("A"), over refusing with a message until the window is unpinned. With a pinned window focused:

| command | effect |
|---|---|
| `move-to-next-context` | unpins it into the next context, still floating; the user stays |
| `carry-to-next-context` | the same, and the user follows it |
| `attach-to-next-context` | adds it to the next context too; it stays pinned |
| `move-window`, no arguments | unpins it into the current context |
| `detach-window`, no arguments | unpins it; held nowhere else, it is left in no context, with today's warning |

The `previous` versions work the same way. Next and previous are read from the current context, since a pin has no place in the sequence.
