;;;; PROTOTYPE driver: headless river, four foot windows, chrome, screenshots.
;;;; sbcl --load proto/demo.lisp   (with CL_SOURCE_REGISTRY as the justfile sets it)

(require :asdf)
(asdf:load-system "orrery/integration")
(load (merge-pathnames "render.lisp" (directory-namestring *load-truename*)))

(in-package #:orrery/tests)

(defparameter *out* (or (uiop:getenv "PROTO_OUT") "/tmp/"))

(defun shot (display name)
  (uiop:run-program (list "env" (format nil "WAYLAND_DISPLAY=~A" display)
                          "grim" (format nil "~A~A.png" *out* name))
                    :output t :error-output t))

(defun settle () (sleep 1.0))

(with-session (display)
  (orrery.proto::enable)
  (spawn-windows 4)
  (wait-for (function plan-sizes-reported-p))
  (settle)
  (shot display "1-borders")
  ;; root: share-h [ w1 , tabbed [ w2 w3 w4 ] ]
  (in-wm
    (destructuring-bind (w1 w2 w3 w4) (tree-windows (cell-tree (current-cell)))
      (edit-tree (current-cell)
                 (lambda (tree)
                   (declare (ignore tree))
                   (container 'share-h
                              :children (list (child w1)
                                              (child (container 'orrery.proto::tabbed
                                                                :children (list (child w2) (child w3) (child w4))))))))
      (focus-window (current-seat) w3)))
  (refresh)
  (settle)
  (shot display "2-tabs")
  (setf orrery.proto::*selection* :container)
  (refresh)
  (settle)
  (shot display "3-selection")
  (in-wm (focus-window (current-seat) (first (tree-windows (cell-tree (current-cell))))))
  (refresh)
  (settle)
  (shot display "4-selection-moved")
  (format t "~&alive: ~A~%" (wm-alive-p)))
