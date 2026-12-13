;;;; Queries over the WM's state for the socket: the contexts, the windows and
;;;; the tree.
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
order and then the overlays', and its attributes."
  (list :id (window-id window)
        :app-id (window-app-id window)
        :title (window-title window)
        :focused (eq window (focused-window))
        ;; sequence order, then the overlays': a pinned window lists the pinned
        ;; context after the sequence contexts that hold it.
        :contexts (mapcar #'context-id
                          (let ((holding (window-contexts *wm* window)))
                            (remove-if-not
                             (lambda (context) (member context holding :test #'eq))
                             (append (context-sequence *wm*) (wm-overlays *wm*)))))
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

;;; The tree (SPEC-001): the context's own line, then an item a line, depth
;;; first. A container's line names its rule, params and weight, a window's its
;;; app id, title and id, and the focused window is marked. Ids print as `@id`,
;;; the form a designator takes, and a weight prints to two decimal places, the
;;; precision a weight is read at. The line is what the caller prints, so it is
;;; formatted here rather than by the client (DEC-119).

(defun tree-line (depth control &rest arguments)
  "The line of a tree item DEPTH levels in: two spaces a level, then CONTROL
with ARGUMENTS."
  (format nil "~v@t~?" (* 2 depth) control arguments))

(defun tree-weight-text (weight)
  "WEIGHT as a decimal to two places, without trailing zeros: 1/2 reads
\"0.5\", 1/3 \"0.33\", 3/2 \"1.5\", 2 \"2\"."
  (let ((text (string-right-trim ".0" (format nil "~,2f" weight))))
    (if (plusp (length text)) text "0")))

(defun tree-weight-mark (weight)
  "The weight marker a tree line carries: empty at WEIGHT 1, the default."
  (if (= weight 1) "" (format nil "  ×~a" (tree-weight-text weight))))

(defun tree-items (item depth weight)
  "The TREE query's items for ITEM, a container or a window, at DEPTH with the
WEIGHT its parent gave it: ITEM's, then its children's, depth first and in
order."
  (if (container-p item)
      (cons (list :depth depth :kind "container" :id (container-id item)
                  :text (tree-line depth "~(~a~)~@[ ~s~]~a"
                                   (container-rule item) (rule-params item)
                                   (tree-weight-mark weight)))
            (loop for child in (container-children item)
                  append (tree-items (child-item child) (1+ depth)
                                     (child-weight child))))
      (list (list :depth depth :kind "window" :id (window-id item)
                  :text (tree-line depth "~:[ ~;*~]~a  ~s  @~a~a"
                                   (eq item (focused-window))
                                   (window-app-id item) (window-title item)
                                   (window-id item) (tree-weight-mark weight))))))

(defquery tree (&optional (designator context nil))
  "The tree of one context: the current context, or the one DESIGNATOR names (a
context, its name, its 1-based position, or @id), with the camera's x and the
number of its floating windows. One item a line: the context's own first, then
each container and window of its tree, depth first, indented two spaces a
level, ids as `@id`, and the weight of every item whose weight is not 1, to
two decimal places."
  (:fields (depth :integer) (kind :string) (id :id) (text :string))
  (:line text)
  (with-contexts ((context (or designator (current-context))))
    (let ((cell (context-cell context)))
      (list* (list :depth 0 :kind "context" :id (context-id context)
                   :text (format nil "context @~a  camera ~a  floats ~a"
                                 (context-id context)
                                 (camera-x (cell-camera cell))
                                 (length (cell-floating cell))))
             (tree-items (cell-tree cell) 0 1)))))
