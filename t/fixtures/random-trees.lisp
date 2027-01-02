;;;; Random trees as data, from one seed, and the choice an index makes from a list: what
;;;; the property tests draw from.

(in-package #:orrery/tests)

;;; The one random state

(defvar *property-seed* 20260101
  "The seed every property starts from. No reach count hangs on it: the chrome
fills' rare give-way shapes come from the exemplars the property checks first
(DEC-225).")

(defvar *property-trials* 300
  "How many random trials each FOR-ALL runs. The trees are small, so it is cheap.")

(defmacro with-fixed-random-state (&body body)
  "Run BODY, the FOR-ALLs of one property, with *RANDOM-STATE* seeded from
*PROPERTY-SEED* and *PROPERTY-TRIALS* trials each."
  `(let ((*random-state* (sb-ext:seed-random-state *property-seed*))
         (*num-trials* *property-trials*))
     ,@body))

;;; Random choices (all draw from *RANDOM-STATE*)

(defun random-between (low high)
  "A random integer from LOW to HIGH, both included."
  (+ low (random (1+ (- high low)))))

(defun chance-p (n)
  "True with probability 1/N."
  (zerop (random n)))

(defun random-weight ()
  "A positive rational weight, from 1/3 to 5."
  (/ (random-between 1 5) (random-between 1 3)))

(defun random-width ()
  "A random child width: nil half the time, else a positive rational from 1/5
to 12."
  (if (chance-p 2) nil (/ (random-between 1 12) (random-between 1 5))))

;;; A generator: a thunk, as FOR-ALL wants it

(defun random-left-max ()
  "A flat :left-max plist: usually a cap of 0 to 6, so some are above the stack
size, sometimes :all, sometimes none."
  (case (random-between 0 8)
    (0 '())
    (1 (list :left-max :all))
    (t (list :left-max (random-between 0 6)))))

(defun random-params (rule)
  "Params for RULE, the flat plist of a tree literal, that respect the floor: a
:ratio and a :left-max for master-stack; for tabbed, half the time, a
:bar-height of 0 to 40; for run-h, each half the time, a :width of 1/20 to 1
and a :margin of 0 to 64."
  (case rule
    (master-stack (list* :ratio (/ (random-between 1 19) 20) (random-left-max)))
    (tabbed (if (chance-p 2) (list :bar-height (random-between 0 40)) '()))
    (run-h (append (when (chance-p 2) (list :width (/ (random-between 1 20) 20)))
                   (when (chance-p 2) (list :margin (random-between 0 64)))))
    (t '())))

(defun gen-tree-literal (&key (rules (rules-without-reserve)) root-rule
                          (max-depth 3) (max-children 4) (allow-empty t)
                          (weight #'random-weight) (width #'random-width))
  "A generator of tree literals (see t/tree-literal.lisp): containers of RULES
nested to MAX-DEPTH, up to MAX-CHILDREN children each, positive weights from
the thunk WEIGHT and widths from the thunk WIDTH, windows the distinct integers
0, 1, ... in order. With ROOT-RULE, the root container's rule is ROOT-RULE,
whatever RULES say; without it the root draws from RULES like every container.
With ALLOW-EMPTY, containers may have no children, so normalise has work;
without it every container has at least one."
  (lambda ()
    (let ((next-window 0))
      (labels ((container-form (depth &optional forced-rule)
                 (let ((rule (or forced-rule (alexandria:random-elt rules))))
                   (list* rule (random-params rule)
                          (loop repeat (random-between (if allow-empty 0 1)
                                                       max-children)
                                collect (child-form depth)))))
               (child-form (depth)
                 (let ((item (if (and (plusp depth) (chance-p 2))
                                 (container-form (1- depth))
                                 (prog1 next-window (incf next-window))))
                       (weight (funcall weight))
                       (width (funcall width)))
                   (child-literal item weight width))))
        (container-form max-depth root-rule)))))

;;; What a run records of the harness itself

(defun harness-defect (requests)
  "NIL, or the first recorded error or contained failure of a command that
signalled inside the mailbox (a containment point reports it)."
  (find-if (lambda (request) (member (first request) '(:error :contained)))
           requests))

(defun nth-modulo (list index)
  "Two values: the element of LIST at INDEX modulo its length, and whether LIST
had one."
  (if list
      (values (nth (mod index (length list)) list) t)
      (values nil nil)))
