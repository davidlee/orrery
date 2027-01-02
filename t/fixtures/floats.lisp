;;;; WMs whose floats hold containers (SL-038, SL-045): made, their floats read back,
;;;; and a float or a part of one selected.

(in-package #:orrery/tests)

(defparameter *travel-box* '(1/10 1/5 3/10 2/5)
  "The box of the float that moves: no other float's, and no default.")

(defparameter *float-parts*
  '(((share-h () :a :b :c) :run ((:c)))
    ((share-h () (share-v () :a :b) :c) :container ((:c)))
    ((share-h () (share-v () :a :b) :c) :run ((:c)))
    ((tabbed () (tabbed () :a :b)) :container ()))
  "Each a float, how SELECT-GROUP selects of it a and b, which are only part of it, and
what is left of it without them.")

(defun float-tree-wm (form focus &key (tiles '(share-h () x y)) (others '()))
  "A WM of 800 by 600 whose cell tiles TILES and floats, in *FLOAT-BOX*, the container of
the literal FORM and then OTHERS, items; the primary seat focuses FOCUS, windows, the
most recent last."
  (wm-with-output (make-test-wm :tree tiles :focus focus
                                :floating (apply #'floats-in-box
                                                 (list form) (mapcar #'list others)))
                  :out 800 600))

(defun moving-wm (float &rest seated-wm-options)
  "A SEATED-WM of SEATED-WM-OPTIONS whose base floats FLOAT alone, in *TRAVEL-BOX*. By
default the base tiles x, \"there\" tiles y, and two seats remember nothing (:HISTORIES)."
  (let* ((histories (getf seated-wm-options :histories '(() ())))
         (wm (apply #'seated-wm histories :floats (list float)
                    (append (alexandria:remove-from-plist seated-wm-options :histories)
                            '(:tree (share-h () :x) :there (share-h () :y)))))
         (window (first (item-windows (first-float wm)))))
    (setf (floating-box (presented-cell wm) window) (apply #'rect *travel-box*))
    wm))

(defun group-command-wm (&rest moving-wm-options)
  "A MOVING-WM of MOVING-WM-OPTIONS whose base floats (share-h () (:a 2) :b), the
keyboard of its one seat on a, by default."
  (apply #'moving-wm (getf moving-wm-options :float '(share-h () (:a 2) :b))
         (append (alexandria:remove-from-plist moving-wm-options :float)
                 '(:histories (((:base :x :b :a)))))))

(defun floats-form (wm)
  "The literal for the floating list of WM's current cell."
  (floating-form (presented-cell wm)))

(defun first-float (wm)
  "The item of the first float of WM's current cell."
  (child-item (first (cell-floating (presented-cell wm)))))

(defun floating-proxies (wm)
  "The proxy of each window WM's current cell floats, in stored order."
  (mapcar (lambda (entry) (window-proxy (car entry)))
          (floating-form (presented-cell wm))))

(defun context-floats (wm context)
  "The floating literal of CONTEXT's cell, windows by name."
  (named-by-proxy (wm-windows wm) (floating-form (cell-of wm context))))

(defun floated-in (wm place)
  "The floating literal of WM's PLACE, windows by name."
  (context-floats wm (place-context wm place)))

(defun adopted-into (wm &key (policy :after-focused) minimised-p)
  "WM after it adopts a new window n under POLICY, one whose client asked to be minimised
when MINIMISED-P, as (TREE-FORM FLOATS-FORM), n in them by its name."
  (let ((new (identified-window 'n :adopted-p nil)))
    (setf (orrery.wm::window-minimize-requested-p new) minimised-p
          (context-new-window-policy (current-context wm)) policy)
    (register-windows wm new)
    (adopt-windows wm)
    (subst 'n new (list (cell-form wm) (floats-form wm)))))

(defun pasted-from (wm &rest windows)
  "WM after it pastes WINDOWS, identified ones, which no context holds."
  (apply #'register-windows wm windows)
  (setf (wm-copied-windows wm) windows)
  (run-command wm #'paste-windows)
  wm)

(defun select-group (wm how)
  "Select the whole of the float that holds the keyboard: as its container (:CONTAINER),
or as the run (:RUN) of all its children, of which the keyboard has the first of two."
  (ecase how
    (:container (select-up wm 1))
    (:run (run-command (started wm) #'span-forward))))

(defun select-part (wm how)
  "SELECT-GROUP the windows a and b as HOW, which must not be the whole float."
  (select-group wm how)
  (is (equal '(:a :b) (selected-names wm)) "fixture: a and b are not selected")
  (is (not (eq (first-float wm) (selected-container wm))) "fixture: the whole is selected"))
