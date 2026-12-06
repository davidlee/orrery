Settled by SL-011 PHASE-06's spike (SBCL 2.6.9, Linux; ASM-003 validated).

- `sb-bsd-sockets:socket-shutdown` with `:direction :io` on the listening
  socket makes a thread blocked in `socket-accept` return at once (EINVAL).
- Closing the listener's descriptor alone does not wake it: the join timed out.
- Connect-to-self is no substitute once the path is unlinked.

Related, from the same phase: stream deadlines need the accepted socket in
non-blocking mode under `sb-sys:with-deadline` (a blocking write ignores the
deadline); a socket file's identity is `sb-posix:lstat` dev/ino (`fstat`
on the socket gives the sockfs inode). Code: `src/session/control.lisp`.
