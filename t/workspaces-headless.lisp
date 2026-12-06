(in-package #:orrery/tests)

;;; Workspaces on a real compositor (IMP-062): a bar, here a test client of
;;; ext-workspace-v1 as noctalia is one, sees the contexts river re-exports
;;; from orrery's river-workspace-v1, and its activate request switches.

(def-suite* workspaces-headless :in :integration)

;;; The bar: one ext-workspace-v1 client. Its handlers fill *BAR*, a table of
;;; handle to (NAME COORDINATE ACTIVE-P); they run on the thread that
;;; dispatches the bar's connection, the test's own.

(defvar *bar* nil
  "The running bar client's workspaces: handle to (NAME COORDINATE ACTIVE-P).")

(defun bar-entry (handle)
  (or (gethash handle *bar*) (setf (gethash handle *bar*) (list nil nil nil))))

(defmethod ext:ext-workspace-manager-v1-workspace
    ((manager ext:ext-workspace-manager-v1) handle)
  (bar-entry handle))

(defmethod ext:ext-workspace-handle-v1-name ((handle ext:ext-workspace-handle-v1) name)
  (setf (first (bar-entry handle)) name))

(defmethod ext:ext-workspace-handle-v1-coordinates ((handle ext:ext-workspace-handle-v1) coordinates)
  ;; COORDINATES is (SIZE . POINTER); orrery sends one uint32.
  (setf (second (bar-entry handle))
        (and (>= (car coordinates) 4) (cffi:mem-ref (cdr coordinates) :uint32))))

(defmethod ext:ext-workspace-handle-v1-state ((handle ext:ext-workspace-handle-v1) state)
  (setf (third (bar-entry handle))
        (logbitp 0 (if (consp state) (car state) state))))

(defmethod ext:ext-workspace-handle-v1-removed ((handle ext:ext-workspace-handle-v1))
  (remhash handle *bar*))

(defun call-with-bar (display function)
  "Connect a bar to DISPLAY and call FUNCTION with its display connection and
workspace manager, *BAR* bound to its view; disconnect afterwards."
  (let ((*bar* (make-hash-table))
        (connection (wl:wl-display-connect display)))
    (unwind-protect
         (let ((registry (wl:wl-display-get-registry connection
                                                  (make-instance 'orrery.session::registry))))
           (wl:wl-display-roundtrip connection)
           (funcall function connection
                    (orrery.session::bind-global registry "ext_workspace_manager_v1"
                                                 'ext:ext-workspace-manager-v1)))
      (wl:wl-display-disconnect connection))))

(defun bar-shows (connection)
  "What the bar on CONNECTION shows once its events are in: (NAME COORDINATE
ACTIVE-P) per workspace, by coordinate."
  (wl:wl-display-roundtrip connection)
  (sort (loop for entry being the hash-values of *bar* collect (copy-list entry))
        #'< :key (lambda (entry) (or (second entry) 0))))

(defun await-bar (connection expected)
  "Wait until the bar on CONNECTION shows EXPECTED; return what it last showed."
  (let (shown)
    (wait-for (lambda () (equal expected (setf shown (bar-shows connection)))))
    shown))

(test bar-shows-contexts-and-its-activate-switches
  (with-session (display)
    (spawn-windows 1)                   ; the first context is no longer blank
    (call-with-bar
     display
     (lambda (connection manager)
       (is (equal '(("1" 1 t) ("2" 2 nil)) (await-bar connection '(("1" 1 t) ("2" 2 nil)))))
       (let ((second (find "2" (alexandria:hash-table-keys *bar*)
                           :key (lambda (handle) (first (gethash handle *bar*)))
                           :test #'equal)))
         (ext:ext-workspace-handle-v1-activate second)
         (ext:ext-workspace-manager-v1-commit manager))
       (is (equal '(("1" 1 nil) ("2" 2 t)) (await-bar connection '(("1" 1 nil) ("2" 2 t)))))
       (is (= 1 (in-wm (position (current-context) (context-sequence *wm*)))))))))
