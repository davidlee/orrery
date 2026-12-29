SL-057. User agreed to preserve inherited optional shortcuts and show a brief on-screen error on use when a tool is missing, even without a notification daemon. For DEC-508 lock failures explicitly warn that the screen remains unlocked. Document optional tools beside their shortcuts in the starter config. Warn once at startup about unsupported wheel bindings on stock River. This preserves existing configs and makes missing programs visible.

The user approved replacing the original no-fallback timeout rule. Ask Noctalia first. On definite failure or two seconds without River lock confirmation, try swaylock once. Allow two seconds from fallback for confirmation. If still unconfirmed display “Lock unconfirmed”. River reports actual lock state and refuses a duplicate locker. A slow Noctalia may therefore yield the swaylock unlock screen. Confirmation from either locker ends the attempt.



## Amendment 2026-12-29 (SL-057 planning; user)

User: "let's have it use noctalia when available for a consistent UX; fall back to orrery's own OSD". A message such as a missing-tool error is a noctalia notification when noctalia is available, and Orrery's own on-screen message otherwise. It must still appear without a notification daemon.

Realisation chosen by the planner: "available" means that noctalia's client succeeded, since one that is installed but not running would lose the message; and lock messages always use Orrery's own message, since they appear when noctalia has just failed to lock.
