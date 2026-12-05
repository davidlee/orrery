;;;; Layer shell (IMP-039): binding the global when river offers it, one
;;;; layer-shell seat per live seat, and focus a layer surface can hold. No
;;;; compositor: requests are recorded, events are called as river would.

(in-package #:orrery/tests)

(def-suite* layer-shell :in :unit)

(defparameter *layer-requests*
  (append '((:get-layer-seat . layer-shell:river-layer-shell-v1-get-seat)
            (:destroy-layer-seat . layer-shell:river-layer-shell-seat-v1-destroy))
          (mapcar (lambda (keyword) (assoc keyword *manage-requests*))
                  '(:destroy-seat :focus)))
  "The river requests the layer-shell steps and SEND-FOCUS send, by the keyword
REQUESTS-SENT records them under.")

(defun fresh-layer-seat ()
  "A river-layer-shell-seat-v1 object that is connected to nothing."
  (make-instance 'layer-shell:river-layer-shell-seat-v1))

(defun focus-sent (wm)
  "The requests one SEND-FOCUS of WM sends, oldest first."
  (requests-sent *layer-requests* (lambda () (send-focus wm))))

(defun layer-seats-sent (wm)
  "The requests one RECONCILE-LAYER-SEATS of WM sends, oldest first."
  (requests-sent *layer-requests* (lambda () (reconcile-layer-seats wm))))

(defmacro with-layer-seat ((seat layer wm) &body body)
  "Run BODY with SEAT, a seat focused on window :W1, holding LAYER, a fresh
layer-shell seat, in WM, a WM of that seat alone whose focus is already sent."
  `(let* ((,seat (make-seat :seat))
          (,layer (fresh-layer-seat))
          (,wm (make-test-wm :seats (list ,seat))))
     (setf (seat-layer-seat ,seat) ,layer)
     (focus-window ,seat (make-window :w1 :n1))
     (focus-sent ,wm)
     ,@body))

;;; Binding the global

(test absent-optional-global-binds-nothing
  (let ((registry (make-instance 'orrery.session::registry)))
    (is (null (orrery.session::bind-global registry "river_layer_shell_v1"
                                           'layer-shell:river-layer-shell-v1
                                           :if-absent nil)))
    (signals error (orrery.session::bind-global registry "river_layer_shell_v1"
                                                'layer-shell:river-layer-shell-v1))))

;;; Focus: sent when it changes, so a layer surface river focused keeps the
;;; keyboard until orrery's focus changes or river reports focus_none.

(test focus-is-sent-only-when-it-changes
  (let* ((seat (make-seat :seat))
         (wm (make-test-wm :seats (list seat))))
    (is (null (focus-sent wm)) "a seat with no focus sends nothing")
    (focus-window seat (make-window :w1 :n1))
    (is (equal '((:focus :seat :w1)) (focus-sent wm)))
    (is (null (focus-sent wm)) "the same focus was sent again")
    (focus-window seat (make-window :w2 :n2))
    (is (equal '((:focus :seat :w2)) (focus-sent wm)))))

(test layer-focus-is-kept-until-focus-none
  (with-layer-seat (seat layer wm)
    (let ((*wm* wm))
      (layer-shell:river-layer-shell-seat-v1-focus-non-exclusive layer))
    (is (null (focus-sent wm)) "orrery took the keyboard from the layer surface")
    (let ((*wm* wm))
      (layer-shell:river-layer-shell-seat-v1-focus-exclusive layer))
    (is (null (focus-sent wm)) "orrery took the keyboard from the layer surface")
    (let ((*wm* wm))
      (layer-shell:river-layer-shell-seat-v1-focus-none layer))
    (is (equal '((:focus :seat :w1)) (focus-sent wm))
        "orrery's window did not get the keyboard back")))

(test changed-focus-takes-the-keyboard-from-a-layer-surface
  (with-layer-seat (seat layer wm)
    (let ((*wm* wm))
      (layer-shell:river-layer-shell-seat-v1-focus-non-exclusive layer))
    (focus-window seat (make-window :w2 :n2))
    (is (equal '((:focus :seat :w2)) (focus-sent wm)))))

(test focus-none-for-no-seat-changes-nothing
  (with-layer-seat (seat layer wm)
    (let ((*wm* wm))
      (layer-shell:river-layer-shell-seat-v1-focus-none (fresh-layer-seat)))
    (is (null (focus-sent wm)))))

;;; The layer-shell seat: one per live seat, while the global is bound

(test one-layer-seat-per-live-seat
  (let* ((live (make-seat :seat-live))
         (gone (make-seat :seat-gone))
         (wm (make-test-wm :seats (list live gone) :layer-shell :layer-shell)))
    (mark-seat-removed gone)
    (let ((sent (layer-seats-sent wm)))
      (is (equal (list (list :get-layer-seat :layer-shell (seat-layer-seat live) :seat-live))
                 sent)))
    (is (typep (seat-layer-seat live) 'layer-shell:river-layer-shell-seat-v1))
    (is (null (seat-layer-seat gone)) "a removed seat got a layer-shell seat")
    (is (null (layer-seats-sent wm)) "a seat got a second layer-shell seat")))

(test no-layer-seat-without-the-global
  (let* ((seat (make-seat :seat))
         (wm (make-test-wm :seats (list seat))))
    (is (null (layer-seats-sent wm)))
    (is (null (seat-layer-seat seat)))))

(test reap-destroys-layer-seat-before-seat
  (let* ((gone (make-seat :seat-gone))
         (layer (fresh-layer-seat))
         (wm (make-test-wm :seats (list gone))))
    (setf (seat-layer-seat gone) layer)
    (mark-seat-removed gone)
    (is (equal (list (list :destroy-layer-seat layer) (list :destroy-seat :seat-gone))
               (requests-sent *layer-requests* (lambda () (reap-removed-seats wm)))))
    (is (null (seat-layer-seat gone)))))
