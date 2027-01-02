(in-package #:orrery.model)

;;;; Displays, as far as no window manager is needed: which output is which
;;;; monitor, which monitor is focused and what it shows, and how a step goes
;;;; from one display to the next. A monitor is whatever the caller passes: these
;;;; functions are told what they need of it. See SL-058's design § Matching and
;;;; § Direction.

(defstruct (display-identity
            (:constructor display-identity
                (name text &aux (connector (and (plusp (length name)) name))
                                (description (and (plusp (length text)) text))))
            (:copier nil))
  "What tells one display from another: CONNECTOR, the socket it is on, and
DESCRIPTION, as river gives it; each a string, or NIL when river gives none."
  (connector nil :read-only t)
  (description nil :read-only t))

(defun same-identity-p (a b)
  "True when A and B are identities with the same facts."
  (and a b
       (equal (display-identity-connector a) (display-identity-connector b))
       (equal (display-identity-description a) (display-identity-description b))))

(defun connector-of (identity)
  (and identity (display-identity-connector identity)))

(defun display-name-of (identity)
  "IDENTITY's description without the connector that ends it, which changes when
the display moves to another socket; NIL when it has none."
  (let ((description (and identity (display-identity-description identity)))
        (suffix (format nil " (~A)" (connector-of identity))))
    (if (and description (uiop:string-suffix-p description suffix))
        (subseq description 0 (- (length description) (length suffix)))
        description)))

(defun same-connector-p (output monitor)
  (and (connector-of output)
       (equal (connector-of output) (connector-of monitor))))

(defun same-description-p (output monitor)
  (and (display-name-of output)
       (equal (display-name-of output) (display-name-of monitor))))

(defun same-socket-p (output monitor)
  "True when MONITOR was last on OUTPUT's connector and nothing says it is another
display: the descriptions are the same, or OUTPUT has none."
  (and (same-connector-p output monitor)
       (or (not (display-name-of output))
           (same-description-p output monitor))))

(defun unidentified-p (output monitor)
  (declare (ignore output))
  (not (or (connector-of monitor) (display-name-of monitor))))

(defun matched-monitors (outputs monitors)
  "Which monitor each of OUTPUTS is. Both are lists of (subject . identity),
MONITORS the most recently used first, with an identity of NIL when one has none
yet. Answers (output . monitor) for each output, in the order of their
connectors, monitor NIL for a display that is new. Each pass runs over all the
outputs still unmatched, so the order given does not matter."
  (let ((outputs (sort (copy-list outputs) #'string<
                       :key (lambda (output) (or (connector-of (cdr output)) ""))))
        (matches '()))
    (dolist (matches-p (list #'same-socket-p #'same-description-p #'unidentified-p))
      (loop for (output . identity) in outputs
            for found = (and (not (assoc output matches))
                             (find-if (lambda (monitor)
                                        (funcall matches-p identity (cdr monitor)))
                                      monitors))
            when found
              do (push (cons output (car found)) matches)
                 (setf monitors (remove found monitors))))
    (loop for (output) in outputs
          collect (cons output (cdr (assoc output matches))))))

(defun focused-among (monitors &key connected-p host)
  "The focused one of MONITORS: the first that CONNECTED-P says is connected, or
when none is, the first that HOST gives no host."
  (or (find-if connected-p monitors)
      (find-if-not host monitors)))

(defun shown-context (held shared)
  "The context a monitor shows: HELD, the one it holds, else SHARED."
  (or held shared))

(defun monitors-by-position (monitors)
  "The monitors of MONITORS, a list of (monitor . rect), left to right and then top
to bottom: the order next and previous go round."
  (flet ((sorted (list coordinate)
           (stable-sort list #'< :key (lambda (entry) (funcall coordinate (cdr entry))))))
    (mapcar #'car (sorted (sorted (copy-list monitors) #'rect-y) #'rect-x))))

(defun edge-crossed (side from window)
  "The edge of FROM, the rect of an output, that a step towards SIDE goes over, as a
rect with no depth: as long as the extent of WINDOW, a rect or NIL, along it within
FROM, or the whole edge without WINDOW or with none of it there. WINDOW's own rect
would not do, since a column of a strip can lie beyond the next display."
  (let* ((across (across-side side))
         (along (if (eq across :bottom) :vertical :horizontal))
         (depth (if (eq along :vertical) :horizontal :vertical))
         (part (or (and window
                        (rect-intersection
                         from (rect-slice from along
                                          (- (side-span window across) (side-span from across))
                                          (rect-extent window along))))
                   from)))
    (rect-slice part depth
                (if (member side '(:right :bottom)) (rect-extent part depth) 0)
                0)))

(defun monitor-towards (monitors monitor side &optional window)
  "The monitor next to MONITOR towards SIDE, or NIL: the one opposite the middle of the
EDGE-CROSSED by WINDOW, the rect of what goes, or NIL, else the nearest to it. The middle,
because a window level with two belongs with the one most of it is level with. MONITORS is
a list of \(monitor . rect), MONITOR among them. Only one wholly past MONITOR's edge lies
on that side: one above it is not to its right because its middle is. Of two equally near,
the first of MONITORS: the one used last, when they come in order of use."
  (let* ((from (cdr (assoc monitor monitors)))
         (stop (step-towards (loop for (each . rect) in monitors
                                   when (strict-p rect from side)
                                     collect (focus-stop each nil rect))
                             (rect-middle (edge-crossed side from window)) side nil)))
    (and stop (focus-stop-subject stop))))

(defun crossing (side from window onto items)
  "How a step towards SIDE goes from one display to the next, as (values origin
stops), both for STEP-TOWARDS with no style. FROM and ONTO are the rects of the
output left and the one reached, WINDOW the focused window's rect, or NIL, and
ITEMS the (window . rect) of the windows ONTO shows. ORIGIN is the EDGE-CROSSED; STOPS
are ITEMS cut to ONTO, less those wholly outside."
  (values (edge-crossed side from window)
          (loop for (window . rect) in items
                for shown = (rect-intersection rect onto)
                when shown collect (focus-stop window window shown))))
