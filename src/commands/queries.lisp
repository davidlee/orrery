;;;; Queries over the WM's state for the socket: the contexts and the windows.
;;;; Each is a thin gather over readers the WM already has; none writes. See
;;;; SL-011 design § Queries.

(in-package #:orrery.commands)

(defun context-item (context position)
  "CONTEXT as a plist for the CONTEXTS query, at its 1-based POSITION in the
sequence, with the ids of the windows in its cell: the tree's then the floats."
  (list :id (context-id context)
        :position position
        :name (context-name context)
        :current (eq context (current-context))
        :windows (mapcar #'window-id
                         (cell-windows (context-cell context)))))

(defquery contexts ()
  "Every context of the WM, in sequence order, with its 1-based position, its
name (null when it has none), whether it is current, and the ids of the windows
in its cell: the tree's, then the floats."
  (:fields (id :id) (position :integer) (name :string) (current :boolean)
           (windows :ids))
  (:line name position id)               ; the designator last (DEC-178)
  (loop for context in (context-sequence *wm*)
        for position from 1
        collect (context-item context position)))

;;; A window item: one shape for every query that lists windows, so one picker
;;; pipeline serves them all.

(defun window-item (window)
  "WINDOW as a plist for a window query: its id, app id and raw title, whether
the current seat focuses it, the ids of the contexts holding it, in sequence
order, and its attributes."
  (list :id (window-id window)
        :app-id (window-app-id window)
        :title (window-title window)
        :focused (eq window (focused-window))
        :contexts (mapcar #'context-id
                          (let ((holding (window-contexts *wm* window)))
                            (remove-if-not (lambda (context)
                                             (member context holding))
                                           (context-sequence *wm*))))
        :attributes (window-attributes window)))

(defmacro define-window-query (name doc windows)
  "Define NAME as a query, documented by DOC, serving a WINDOW-ITEM for each
window of the list the form WINDOWS returns."
  `(defquery ,name ()
     ,doc
     (:fields (id :id) (app-id :string) (title :string) (focused :boolean)
              (contexts :ids) (attributes :attributes))
     (:line title app-id id)             ; the designator last (DEC-178)
     (mapcar #'window-item ,windows)))

(define-window-query windows
  "Every adopted, open window, with its id, app id and raw title (null when it
has none), whether the current seat focuses it, the ids of the contexts holding
it (empty for an orphan), and its attributes: a JSON object of key to a string
or an array of strings, {} when the window has none."
  (remove-if-not (lambda (window) (attachable-p *wm* window))
                 (wm-windows *wm*)))

(define-window-query orphans
  "Every orphan, an adopted, open window in no context, as the WINDOWS query
serves it: PRD-001's \"show orphaned windows\", whose picker line ATTACH-WINDOW
takes to bring one back (IMP-057)."
  (orrery.wm:orphans *wm*))
