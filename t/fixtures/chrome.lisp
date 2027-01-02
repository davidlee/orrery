;;;; Chrome items shared by the tests that read desired chrome: a plan's, what a key of a
;;;; kind names, the colours its picture holds, and the strips a window draws; and
;;;; watching a running WM draw orrery's message.

(in-package #:orrery/tests)

(defun chrome-of-kind (kind items)
  "The ITEMS whose key is of KIND, such as :ring, :bar or :pad-dim."
  (remove-if-not (lambda (item)
                   (eq kind (chrome-key-kind (chrome-item-key item))))
                 items))

(defun steps-of (kind item)
  "The steps of ITEM's picture of KIND, such as :fill or :text, in paint order."
  (remove-if-not (lambda (step) (eq kind (first step))) (chrome-item-picture item)))

(defun desired-chrome (plan size-of label-of focused outlined
                       &key split drag cell monitor)
  "The chrome PLAN asks for, flat: CHROME-PARTS, whose arguments these are, joined
bottom to top."
  (joined-chrome (chrome-parts plan size-of label-of focused outlined
                               :split split :drag drag :cell cell :monitor monitor)))

(defun step-colours (steps)
  "The colours of the fill and text STEPS, in order."
  (loop for step in steps
        when (member (first step) '(:fill :text))
          collect (if (eq :fill (first step)) (sixth step) (seventh step))))

(defun shadow-keys-of (items window)
  "The keys of the shadow strips of WINDOW among ITEMS."
  (loop for item in (chrome-of-kind :shadow items)
        for key = (chrome-item-key item)
        when (eq window (chrome-key-window key)) collect key))

(defun ring-keys-of (items window)
  "The keys of the ring strips of WINDOW among ITEMS."
  (loop for item in (chrome-of-kind :ring items)
        for key = (chrome-item-key item)
        when (eq window (chrome-key-window key)) collect key))

(defun ring-colours-of (items window)
  "The colours of the fills of WINDOW's ring strips among ITEMS, in strip order,
or NIL when it has none."
  (loop for item in (chrome-of-kind :ring items)
        for key = (chrome-item-key item)
        when (eq window (chrome-key-window key))
          append (loop for step in (chrome-item-picture item)
                       when (eq :fill (first step)) collect (sixth step))))

(defun ring-focus-colours (style)
  "The colours STYLE paints over the rings of a focused window."
  (mapcar #'ring-focused (style-rings style)))

(defun ring-unfocus-colours (style)
  "The colours STYLE paints over the rings of any other window."
  (mapcar #'ring-unfocused (style-rings style)))

(defun ring-painted-in-p (items window colours)
  "True when WINDOW's ring strips among ITEMS are painted in COLOURS, and there
are some."
  (let ((painted (remove-duplicates (ring-colours-of items window))))
    (and painted (every (lambda (colour) (member colour colours)) painted))))

;;; Strips a test presses (SL-024): river names the shell surface it hit, so a
;;; test makes the surface live in the WM's table and records the press.

(defun a-region (&key (box '(0 0 4 4)) (window 'w) (subject window) (cell :cell))
  "A press region over BOX on WINDOW inside SUBJECT, drawn from CELL."
  (make-press-region :box box :window window :subject subject :cell cell))

(defun a-strip-item (window subject cell &key (key (list :bar :child window)))
  "A folded strip item of WINDOW inside SUBJECT, drawn from CELL."
  (make-chrome-item :key key :origin (list :screen 0 0) :width 10 :height 10
                    :picture '()
                    :press-regions (list (a-region :box '(0 0 10 10) :window window
                                                  :subject subject :cell cell))))

(defun a-live-surface (wm key role item)
  "WM's live chrome table holding a surface of ROLE showing ITEM under KEY."
  (setf (gethash key (wm-chrome wm))
        (make-chrome-surface :role role :item item :surface :surface)))

;;; Orrery's own message, as the renders of a running WM draw it

(defun call-watching-message (function)
  "Call FUNCTION while each render of the WM tells whether orrery's message has a
surface. FUNCTION gets SHOWN and GONE, semaphores signalled by the first render that
leaves one with a buffer and the first after it that leaves none, and a function of
no arguments that answers, as two values, the message first shown, (TEXT . END), and
when it was gone. Nothing is asked of the WM for any of it."
  (let ((shown (sb-thread:make-semaphore :name "test message shown"))
        (gone (sb-thread:make-semaphore :name "test message gone"))
        (message nil)
        (gone-at nil)
        (render #'orrery.wm::render))
    (call-with-definitions
     (list (cons 'orrery.wm::render
                 (lambda (wm)
                   (funcall render wm)
                   (let ((surface (gethash (orrery.model::message-key) (wm-chrome wm))))
                     (cond ((and (not message) surface (chrome-surface-buffer surface))
                            (setf message (orrery.wm::wm-message wm))
                            (sb-thread:signal-semaphore shown))
                           ((and message (not gone-at) (not surface))
                            (setf gone-at (get-internal-real-time))
                            (sb-thread:signal-semaphore gone)))))))
     (lambda ()
       (funcall function shown gone (lambda () (values message gone-at)))))))

(defun title-of (window)
  "The label of WINDOW: \"title of \" and its name."
  (format nil "title of ~(~A~)" window))

(defun chrome-of (plan &key focused (label-of #'title-of) reports)
  "The desired chrome of PLAN with FOCUSED focused, each window of REPORTS
\((window width height) ...) having taken that size."
  (desired-chrome plan (apply #'reported-sizes plan reports) label-of focused nil))

(defun strips-of (plan &key focused reports)
  "The ring strips of PLAN with FOCUSED focused, each window of REPORTS
\((window width height) ...) having taken that size."
  (chrome-of-kind :ring (chrome-of plan :focused focused :reports reports)))

(defun ring-edges-of (window items)
  "The edges of the ring strips of WINDOW among ITEMS."
  (loop for item in (chrome-of-kind :ring items)
        for key = (chrome-item-key item)
        when (eq window (chrome-key-window key))
          collect (third key)))

(defun bars-of (plan &key focused (label-of #'title-of) cell)
  "The tab bars of PLAN with FOCUSED focused, drawn from CELL."
  (chrome-of-kind :bar (desired-chrome plan (reported-sizes plan) label-of
                                       focused nil :cell cell)))

(defun bar-keys (plan)
  "The chrome keys of the tab bars of PLAN, in plan order."
  (mapcar #'chrome-item-key (bars-of plan)))
