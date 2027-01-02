;;;; Request recording: the request tables and REQUESTS-SENT.

(in-package #:orrery/tests)

;;; Request recording

(defparameter *zoom-requests*
  '((:inform-maximized . rwm:river-window-v1-inform-maximized)
    (:inform-unmaximized . rwm:river-window-v1-inform-unmaximized)
    (:inform-fullscreen . rwm:river-window-v1-inform-fullscreen)
    (:inform-not-fullscreen . rwm:river-window-v1-inform-not-fullscreen)
    (:exit-fullscreen . rwm:river-window-v1-exit-fullscreen)
    (:fullscreen . rwm:river-window-v1-fullscreen))
  "The six river requests that tell a client its zoom and make river draw the
window fullscreen, by the keyword REQUESTS-SENT records them under.")

(defparameter *render-requests*
  (append '((:propose-dimensions . rwm:river-window-v1-propose-dimensions)
            (:show . rwm:river-window-v1-show)
            (:hide . rwm:river-window-v1-hide)
            (:set-position . rwm:river-node-v1-set-position)
            (:set-content-clip-box . rwm:river-window-v1-set-content-clip-box)
            (:set-clip-box . rwm:river-window-v1-set-clip-box)
            (:place-top . rwm:river-node-v1-place-top))
          *zoom-requests*)
  "The river requests that arrange and render send, by the keyword REQUESTS-SENT
records them under: the six of a plan's windows and the six of a zoom.")

(defun without-clip-requests (requests)
  "REQUESTS without its :set-content-clip-box ones. A clip is derived from a
placement and the size its client reports, so it is the same request in every
arrangement and every context switch: it is stated where it is computed
(T/PLAN.LISP's render tests) and sent (its SEND-OPERATION test), and dropped
where a test states an arrangement instead."
  (remove :set-content-clip-box requests :key #'first))

(defparameter *xkb-requests*
  '((:get-seat . xkb-bindings:river-xkb-bindings-v1-get-seat)
    (:watch-modifiers . xkb-bindings:river-xkb-bindings-seat-v1-modifiers-watch)
    (:ensure-eaten . xkb-bindings:river-xkb-bindings-seat-v1-ensure-next-key-eaten)
    (:cancel-eaten . xkb-bindings:river-xkb-bindings-seat-v1-cancel-ensure-next-key-eaten)
    (:destroy-xkb-seat . xkb-bindings:river-xkb-bindings-seat-v1-destroy))
  "The river requests the bindings-seat step sends, by the keyword
REQUESTS-SENT records them under.")

(defparameter *adoption-requests*
  (append *render-requests*
          '((:set-tiled . rwm:river-window-v1-set-tiled)
            (:use-ssd . rwm:river-window-v1-use-ssd)
            (:set-capabilities . rwm:river-window-v1-set-capabilities)))
  "*RENDER-REQUESTS* and the three a window gets when it is adopted.")

(defparameter *layer-output-requests*
  '((:get-layer-output . layer-shell:river-layer-shell-v1-get-output)
    (:set-default . layer-shell:river-layer-shell-output-v1-set-default)
    (:destroy-layer-output . layer-shell:river-layer-shell-output-v1-destroy)
    (:destroy-output . rwm:river-output-v1-destroy))
  "The river requests the layer-shell output steps send, by the keyword
REQUESTS-SENT records them under.")

(defparameter *manage-requests*
  (append *xkb-requests* *adoption-requests*
          '((:get-binding . xkb-bindings:river-xkb-bindings-v1-get-xkb-binding)
            (:enable-binding . xkb-bindings:river-xkb-binding-v1-enable)
            (:destroy-binding . xkb-bindings:river-xkb-binding-v1-destroy)
            (:get-axis-binding . axis-bindings:river-axis-bindings-v1-get-axis-binding)
            (:enable-axis-binding . axis-bindings:river-axis-binding-v1-enable)
            (:destroy-axis-binding . axis-bindings:river-axis-binding-v1-destroy)
            (:destroy-seat . rwm:river-seat-v1-destroy)
            (:destroy-node . rwm:river-node-v1-destroy)
            (:destroy-window . rwm:river-window-v1-destroy)
            (:focus . rwm:river-seat-v1-focus-window)
            (:clear-focus . rwm:river-seat-v1-clear-focus)
            (:set-xcursor-theme . rwm:river-seat-v1-set-xcursor-theme)
            (:op-start-pointer . rwm:river-seat-v1-op-start-pointer)
            (:op-end . rwm:river-seat-v1-op-end)
            (:close . rwm:river-window-v1-close)
            (:manage-dirty . rwm:river-window-manager-v1-manage-dirty)
            (:stop . rwm:river-window-manager-v1-stop)))
  "Every river request one manage sequence of a WM without chrome can send, by
the keyword REQUESTS-SENT records them under.")

(defparameter *exit-session-requests*
  (list (cons :exit-session 'rwm:river-window-manager-v1-exit-session))
  "The one request a session exit sends, by the keyword REQUESTS-SENT records
it under.")

(defparameter *chrome-pointer-requests*
  '((:get-pointer . wl:wl-seat-get-pointer)
    (:pointer-release . wl:wl-pointer-release)
    (:seat-release . wl:wl-seat-release)
    (:destroy . wl:wayland-destroy)
    (:bind . wl:wl-registry-bind)
    (:destroy-seat . rwm:river-seat-v1-destroy))
  "The core protocol requests the chrome pointer sends, and the seat proxy's
destroy that follows them, by the keyword REQUESTS-SENT records them under:
get_pointer when capabilities gain a pointer; pointer and seat release when
capabilities lose it or reap removes the seat; wayland-destroy at old protocol
versions; wl_registry.bind for BIND-NAMED; and the destroyed river seat proxy.")

(defparameter *activation-requests*
  '((:add-token . activation:river-activation-manager-v1-add-token)
    (:flush . wl:wl-display-flush))
  "What sends a token to river, by the keyword REQUESTS-SENT records each under.")

(defun signal-due-p (keyword count signals)
  "True when the COUNTth call (1-based) of KEYWORD is to signal: SIGNALS has
KEYWORD, or (KEYWORD COUNT)."
  (some (lambda (signal)
          (if (consp signal)
              (and (eq keyword (first signal)) (eql count (second signal)))
              (eq keyword signal)))
        signals))

(defvar *calls-in-scope* '()
  "The calls the last REQUESTS-SENT recorded while a scope was open, the very
conses it returned: SENT-IN-SCOPE-P asks about one. Kept apart from the returned
list so every consumer keeps the call shape.")

(defun sent-in-scope-p (call)
  "True when CALL, one the last REQUESTS-SENT returned, was made inside an open
scope (a unit's model phase), not after its commit."
  (and (member call *calls-in-scope* :test #'eq) t))

(defun requests-sent (functions thunk &key results signals)
  "Call THUNK with each function of FUNCTIONS recording instead of doing its
work; return the requests, oldest first, each (KEYWORD . ARGUMENTS).
FUNCTIONS is a list of (KEYWORD . SYMBOL). A call returns what RESULTS, an
alist of KEYWORD and a function of the call's arguments, gives for its
keyword, else NIL. A call that SIGNALS names is recorded, then signals an
error: SIGNALS holds KEYWORD (every call) or (KEYWORD N) (the Nth call only).
A warning THUNK signals is recorded as (:warning text) in sequence and
muffled; a failure a containment point stops is recorded as (:contained label
condition-type), where it was reported, and nothing is written; an error it lets
escape is recorded last as (:error text). The calls made while a scope was open
are left in *CALLS-IN-SCOPE*."
  (let ((sent '())
        (scoped '())
        (counts (make-hash-table)))
    (flet ((recorder (keyword)
             (lambda (&rest arguments)
               (let ((call (cons keyword arguments)))
                 (push call sent)
                 (when *scope* (push call scoped)))
               (when (signal-due-p keyword (incf (gethash keyword counts 0)) signals)
                 (error "orrery test: ~S was made to fail." keyword))
               (let ((result (cdr (assoc keyword results))))
                 (and result (apply result arguments))))))
      (call-with-definitions
       (loop for (keyword . symbol) in functions
             collect (cons symbol (recorder keyword)))
       (lambda ()
         (handler-case
             (handler-bind ((warning (lambda (warning)
                                       (push (list :warning (princ-to-string warning)) sent)
                                       (muffle-warning warning))))
               (let ((*report-contained* (lambda (kind what condition frames)
                                           (declare (ignore kind frames))
                                           (push (list :contained what (type-of condition))
                                                 sent))))
                 (funcall thunk)))
           (error (condition) (push (list :error (princ-to-string condition)) sent))))))
    (setf *calls-in-scope* scoped)
    (nreverse sent)))

(defparameter *focus-requests*
  (mapcar (lambda (keyword) (assoc keyword *manage-requests*))
          '(:focus :clear-focus))
  "The two river requests SEND-FOCUS sends, by the keyword REQUESTS-SENT
records them under.")

(defun focus-sent (wm)
  "The requests one SEND-FOCUS of WM sends, oldest first."
  (requests-sent *focus-requests* (lambda () (send-focus wm))))

(defun theme-manage-runs-with (wm)
  "The cursor theme a test's MANAGE of WM runs with: *CURSOR-THEME* only when
every seat's proxy answers VERSION, as VERSIONED-PROXY does, else NIL. A
hand-built seat usually holds a keyword stand-in for its proxy, and the
perturbation run sets a theme (STD-001)."
  (and (every (lambda (seat) (typep (seat-proxy seat) 'versioned-proxy))
              (wm-seats wm))
       *cursor-theme*))

(defun manage-sent (wm &key signals)
  "Every request one MANAGE of WM sends, oldest first. SIGNALS makes requests
fail, as for REQUESTS-SENT. *WM* is WM, as on the WM thread, so a unit MANAGE opens
finds it. The cursor theme is THEME-MANAGE-RUNS-WITH's."
  (let ((*wm* wm)
        (*cursor-theme* (theme-manage-runs-with wm)))
    (requests-sent *manage-requests* (lambda () (manage wm)) :signals signals)))

(defun wheel-requests (wm)
  "The axis binding requests one RECONCILE-BINDINGS of WM sends, oldest first."
  (requests-sent *manage-requests* (lambda () (orrery.wm::reconcile-bindings wm))
                 :results (list (cons :get-axis-binding
                                      (lambda (manager seat binding orientation modifiers)
                                        (declare (ignore manager seat orientation modifiers))
                                        binding)))))

(defun kinds (requests)
  "The keyword of each of REQUESTS, in order."
  (mapcar #'first requests))

(defun calls-named (keyword calls)
  "The calls of CALLS recorded under KEYWORD."
  (remove-if-not (lambda (call) (eq keyword (first call))) calls))

(defun call-recording-reports (thunk describe)
  "Call THUNK with the containment sink recording: (values THUNK's value, the
reports), each DESCRIBE's answer for (KIND WHAT CONDITION FRAMES), oldest first."
  (let ((reports '()))
    (let ((*report-contained* (lambda (&rest report)
                                (push (apply describe report) reports))))
      (values (funcall thunk) (nreverse reports)))))

(defun contained-reports (thunk)
  "As CALL-RECORDING-REPORTS, each report (KIND WHAT CONDITION-TYPE FRAMES)."
  (call-recording-reports thunk
                          (lambda (kind what condition frames)
                            (list kind what (type-of condition) frames))))

(defun reported-text (thunk)
  "The text of each failure THUNK's containment points report, oldest first:
the step and the condition's report, as the stderr line gives them."
  (nth-value 1 (call-recording-reports
                thunk
                (lambda (kind what condition frames)
                  (declare (ignore kind frames))
                  (format nil "~A failed: ~A" what (condition-report condition))))))

(defun contained-in (calls)
  "The failures CALLS, as REQUESTS-SENT records them, say a containment point
stopped: (WHAT CONDITION-TYPE) for each, in order."
  (mapcar #'rest (calls-named :contained calls)))

(defun failing-sink (thunk)
  "Call THUNK with a containment sink that signals: an AROUND for
MANAGE-RECORDED, the adversary of a report that must not be the fault it
reports."
  (let ((*report-contained* (lambda (&rest report)
                              (declare (ignore report))
                              (error "the sink fails"))))
    (funcall thunk)))

(defun logged-errors (kind)
  "The conditions the error log holds under KIND, oldest first."
  (mapcar #'skipped-error-condition
          (remove kind (recent-errors) :key #'skipped-error-kind :test-not #'eq)))

(defun skipped-errors ()
  "The conditions the session's hook skipped so far, oldest first."
  (logged-errors :skipped))

(defun contained-errors ()
  "The conditions a containment point stopped so far, oldest first."
  (logged-errors :contained))

(defun window-requests (window requests)
  "The requests of REQUESTS that name WINDOW, as REQUESTS-SENT records them:
its proxy's, the :show, :hide and :clip ones, and its node's, the :position and
:place-top ones."
  (let ((proxy (window-proxy window))
        (node (orrery.wm::window-node window)))
    (remove-if-not (lambda (request)
                     (or (eq proxy (second request))
                         (eq node (second request))))
                   requests)))

(defun record-names-p (kind calls fragments)
  "True when the first KIND record of CALLS has a text containing each of
FRAGMENTS."
  (let ((text (second (first (calls-named kind calls)))))
    (and text (every (lambda (fragment) (search fragment text)) fragments) t)))

(defun warning-names-p (calls &rest fragments)
  "True when the one warning of CALLS contains each of FRAGMENTS: the operation
kind and the key it failed on."
  (record-names-p :warning calls fragments))

(defun contained-names-p (calls &rest fragments)
  "True when the label of the one failure CALLS record as contained contains
each of FRAGMENTS: the operation kind and the kind of the key it failed on."
  (record-names-p :contained calls fragments))

(defun quiet-p (calls)
  "True when CALLS holds no report of a failure: no warning recorded, no
failure contained, and no error let escape."
  (and (null (calls-named :warning calls))
       (null (calls-named :contained calls))
       (null (calls-named :error calls))))

(defun zoom-calls (calls)
  "The calls of CALLS that tell a client its zoom or make river draw a window
fullscreen, in order."
  (remove-if-not (lambda (call) (assoc (first call) *zoom-requests*)) calls))

(defun arranged (wm)
  "The requests one ARRANGE of WM sends, oldest first."
  (requests-sent *render-requests* (lambda () (arrange wm))))

(defun first-proposals (requests)
  "The proxies of the windows REQUESTS propose 0 x 0 to, in order: the client
chooses its size."
  (loop for (window width height) in (mapcar #'rest (calls-named :propose-dimensions requests))
        when (and (eql 0 width) (eql 0 height))
          collect window))

(defun sizes-told (requests)
  "(PROXY WIDTH HEIGHT) for each size REQUESTS propose, in order: not the 0 x 0 that
leaves the choice to the client (FIRST-PROPOSALS)."
  (loop for (window width height) in (mapcar #'rest (calls-named :propose-dimensions requests))
        unless (and (eql 0 width) (eql 0 height))
          collect (list window width height)))

(defun manage-after-posting (wm &rest thunks)
  "Post each of THUNKS to WM's mailbox, in order, as commands from other threads
arrive, then run one MANAGE of WM; return what MANAGE-SENT returns. The commands run in that manage's mailbox batch,
before reap and adoption."
  (dolist (thunk thunks)
    (post (wm-mailbox wm) thunk))
  (manage-sent wm))

(defun manage-while-asked (wm &rest thunks)
  "Run the manage sequence of WM that something started, THUNKS posted first, and then one
more for as long as the last sent a manage_dirty, as river answers it: the requests of each
sequence, in order. It gives up at ten."
  (loop for count from 1 to 10
        for sent = (apply #'manage-after-posting wm thunks) then (manage-sent wm)
        collect sent
        while (calls-named :manage-dirty sent)))

(defun rendered (wm)
  "The requests one RENDER of WM sends, oldest first."
  (requests-sent *render-requests* (lambda () (render wm))))

(defun times-drawn (requests window)
  "How many times REQUESTS, a render's, show WINDOW."
  (length (calls-named :show (window-requests window requests))))

(defun drawn-p (requests window)
  "True when REQUESTS, a render's, show WINDOW."
  (plusp (times-drawn requests window)))

(defun hidden-p (requests window)
  "True when REQUESTS, a render's, hide WINDOW."
  (and (calls-named :hide (window-requests window requests)) t))

(defun announce-through-river (wm proxy)
  "Deliver river's window event for PROXY, a stand-in river_window_v1, to WM
through its handler, with *WM* bound as on the WM thread; the node request is
recorded and answers the node it was given. Return the window WM announced.
The window is new: the next manage sequence adopts it."
  (let ((*wm* wm))
    (requests-sent '((:get-node . rwm:river-window-v1-get-node))
                   (lambda ()
                     (rwm:river-window-manager-v1-window
                      (make-instance 'rwm:river-window-manager-v1) proxy))
                   :results (list (cons :get-node
                                        (lambda (proxy node)
                                          (declare (ignore proxy))
                                          node)))))
  (car (last (wm-windows wm))))

(defun output-removal-sent (wm output &optional (requests *layer-output-requests*))
  "The requests of REQUESTS WM sends when river reports OUTPUT removed, oldest
first."
  (let ((*wm* wm))
    (requests-sent requests
                   (lambda () (rwm:river-output-v1-removed (output-proxy output))))))

(defun pressed-chrome (wm role &key (seat (first (wm-seats wm))) at)
  "The focus requests one ACT-ON-PRESSES of WM makes, its only seat's recorded
press on ROLE with the pointer AT (x . y), after the focus already sent is read."
  (focus-sent wm)
  (setf (seat-shell-interaction seat) role
        (seat-pointer-position seat) at)
  (let ((*wm* wm))
    (act-on-presses wm))
  (focus-sent wm))

(defparameter *reap-requests*
  (cons (cons :chrome 'orrery.wm::destroy-window-chrome) *manage-requests*)
  "The manage requests, and a recorder for the chrome a reap destroys first.")

(defun reap-sent (wm &key results)
  "Every request one REAP-CLOSED-WINDOWS of WM sends, oldest first. RESULTS as
for REQUESTS-SENT."
  (requests-sent *reap-requests* (lambda () (orrery.wm::reap-closed-windows wm))
                 :results results))

(defun adopt-windows (wm &key now signals)
  "The requests one ADOPT-NEW-WINDOWS of WM sends, oldest first, as REQUESTS-SENT
records them; SIGNALS makes requests fail, as there. NOW, when given, is the
adoption's clock, so a claim's deadline is the test's, not the machine's
\(design § Adoption with claims). *WM* is WM, so a unit a claim's callback opens
finds it."
  (let ((*wm* wm))
    (requests-sent *adoption-requests*
                   (lambda ()
                     (if now
                         (orrery.wm::adopt-new-windows wm :now now)
                         (orrery.wm::adopt-new-windows wm)))
                   :signals signals)))

(defun placed-on-top (requests)
  "The node of each :place-top of REQUESTS, in order."
  (mapcar #'second (calls-named :place-top requests)))
