# ASM-007

Evidence: Emacs raises (and sends the token) only for a visible frame
(`src/pgtkterm.c:415-430`), after `make-frame-visible` waits for the map event
(`:856-866`). River configures only in `Window.manageFinish`
(`river/Window.zig:797-873`). GTK's timing is not checked (no source at
hand). Recorded in SL-052's design; the advisor agent asked that the
pre-configure case stay stated as a residual risk.
