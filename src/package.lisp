(defpackage #:orrery
  (:use #:cl
        #:com.andrewsoutar.cl-wayland-client
        #:com.andrewsoutar.cl-wayland-client.protocol/stable/river-window-management-v1)
  (:import-from #:com.andrewsoutar.cl-wayland-client/core
                #:wayland-proxy #:dispatch-wayland-event)
  (:export
   ;; geometry
   #:rect #:rect-x #:rect-y #:rect-width #:rect-height #:split-evenly
   ;; layout
   #:*layout* #:master-stack
   ;; mailbox
   #:make-mailbox #:post #:take-all
   ;; session
   #:*wm* #:start #:stop #:refresh #:call-in-wm #:spawn
   ;; wm state, for the REPL and tests
   #:wm-area #:wm-windows #:window-rect #:window-width #:window-height))
