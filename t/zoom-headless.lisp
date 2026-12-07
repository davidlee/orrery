(in-package #:orrery/tests)

;;; A zoom on a real compositor (SL-013 PHASE-05, design § Open points): what
;;; river receives in the manage sequence of a fullscreen toggle, and where the
;;; window sits after it. The test calls the command on the WM thread, so it
;;; binds no key; it installs its own tree, so it reads no default rule.

(def-suite* zoom-headless :in :integration)

(defun manage-sequences (entries)
  "ENTRIES, a request observer's record, cut into manage sequences: each is the
entries up to and including a manage_finish. The entries after the last
manage_finish are in none."
  (let ((sequences '())
        (current '()))
    (dolist (entry entries (nreverse sequences))
      (push entry current)
      (when (eq (first entry) 'rwm:river-window-manager-v1-manage-finish)
        (push (nreverse current) sequences)
        (setf current '())))))

(defun sequence-sending (request proxy entries)
  "The first manage sequence of ENTRIES that sends REQUEST, a request function's
symbol, on PROXY; NIL when none does."
  (find-if (lambda (sequence)
             (find-if (lambda (entry) (and (eq request (first entry))
                                           (eq proxy (second entry))))
                      sequence))
           (manage-sequences entries)))

(defun requests-on (proxy sequence)
  "The request functions of SEQUENCE sent on PROXY, in order."
  (loop for entry in sequence
        when (eq proxy (second entry)) collect (first entry)))

(defun toggled-sequence (request proxy command)
  "Run COMMAND on the WM thread, wait for the manage sequence that sends REQUEST
on PROXY to finish, and return it."
  (let ((before (length (observed-requests))))
    (in-wm (funcall command))
    (wait-for (lambda ()
                (sequence-sending request proxy (nthcdr before (observed-requests)))))))

(test a-fullscreen-toggle-reaches-river-in-one-manage-sequence-each-way
  "Fullscreen starts with inform_fullscreen and fullscreen in one manage
sequence, and ends with inform_not_fullscreen, exit_fullscreen and a proposal in
one: the window then sits at the size it had before."
  (with-session ()
    (with-observer
      (with-request-observer (rwm:river-window-v1 rwm:river-window-manager-v1)
        (spawn-windows 2)
        (await-plan-sizes)
        (let* ((leaves (named-windows '(a b)))
               (window (leaf 'a leaves))
               (proxy (in-wm (window-proxy window)))
               (area (in-wm-settled
                       (install-tree '(share-h () a b) leaves)
                       (setf (seat-focus (current-seat) (current-cell)) window)
                       (wm-area *wm*)))
               (tiled (rest (assoc proxy (literal-sizes '(share-h () a b)
                                                        (leaf-proxies leaves) area))))
               (output (in-wm (orrery.wm::output-rect (orrery.wm::laid-out-output *wm*))))
               (whole (list (rect-width output) (rect-height output))))
          (is (not (equal whole tiled)) "the tile is the whole output")
          (is-true (await-observed-sizes (list (cons proxy tiled)))
                   "the window never reached its tile ~S" tiled)
          (let ((start (toggled-sequence 'rwm:river-window-v1-fullscreen proxy
                                         #'toggle-fullscreen)))
            (is-true start "no manage sequence sent fullscreen")
            (is (subsetp '(rwm:river-window-v1-inform-fullscreen
                           rwm:river-window-v1-fullscreen)
                         (requests-on proxy start))
                "the sequence sent ~S" (requests-on proxy start)))
          (is-true (await-observed-sizes (list (cons proxy whole)))
                   "the window never reported the output's size ~S" whole)
          (let ((end (toggled-sequence 'rwm:river-window-v1-exit-fullscreen proxy
                                       #'toggle-fullscreen)))
            (is-true end "no manage sequence sent exit_fullscreen")
            (is (subsetp '(rwm:river-window-v1-inform-not-fullscreen
                           rwm:river-window-v1-exit-fullscreen
                           rwm:river-window-v1-propose-dimensions)
                         (requests-on proxy end))
                "the sequence sent ~S" (requests-on proxy end)))
          (is-true (await-observed-sizes (list (cons proxy tiled)))
                   "the window never went back to ~S" tiled)
          (is (equal tiled (in-wm (list (window-width window) (window-height window))))))))))

(test a-float-made-fullscreen-and-back-returns-to-its-box
  "toggle-floating lifts the window to a box; fullscreen takes it to the whole
output; ending the fullscreen puts it back at the same position and size."
  (with-session (nil (bare-float-style))
    (with-observer
      (with-request-observer (rwm:river-window-v1 rwm:river-window-manager-v1)
        (let* ((window (tile-two-windows))
               (proxy (in-wm (window-proxy window)))
               (output (in-wm (orrery.wm::output-rect (orrery.wm::laid-out-output *wm*))))
               (whole (list (rect-width output) (rect-height output))))
          (in-wm-settled (toggle-floating))
          (await-plan-sizes)
          (let* ((box (shown-rect window))
                 (box-size (cddr box)))
            (is (not (equal whole box-size)) "fixture: the box is the whole output")
            (is-true (toggled-sequence 'rwm:river-window-v1-fullscreen proxy
                                       #'toggle-fullscreen)
                     "no manage sequence sent fullscreen")
            (is-true (await-observed-sizes (list (cons proxy whole)))
                     "the window never reported the output's size ~S" whole)
            (is-true (toggled-sequence 'rwm:river-window-v1-exit-fullscreen proxy
                                       #'toggle-fullscreen)
                     "no manage sequence sent exit_fullscreen")
            (is-true (await-observed-sizes (list (cons proxy box-size)))
                     "the window never went back to ~S" box-size)
            (is (equal box (shown-rect window)))
            ;; the entry keeps the :fullscreen :off mark the toggle left
            (is (equal (list window)
                       (in-wm (mapcar #'first (floating-form (current-cell)))))
                "the window no longer floats")))))))
