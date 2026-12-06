;;;; Queries over the WM's state for the socket: the contexts and the windows.
;;;; Each is a thin gather over readers the WM already has; none writes. See
;;;; SL-011 design § Queries.

(in-package #:orrery.commands)

(defun context-item (context position)
  "CONTEXT as a plist for the CONTEXTS query, at its 1-based POSITION in the
sequence, with the ids of the windows in its cell."
  (list :id (context-id context)
        :position position
        :name (context-name context)
        :current (eq context (current-context))
        :windows (mapcar #'window-id
                         (tree-windows
                          (cell-tree (context-cell context))))))

(defquery contexts ()
  "Every context of the WM, in sequence order, with its 1-based position, its
name (null when it has none), whether it is current, and the ids of the windows
in its cell."
  (:fields (id :id) (position :integer) (name :string) (current :boolean)
           (windows :ids))
  (:line name position id)               ; the designator last (DEC-178)
  (loop for context in (context-sequence *wm*)
        for position from 1
        collect (context-item context position)))

(defun window-item (window)
  "WINDOW as a plist for the WINDOWS query: its id, app id and raw title,
whether the current seat focuses it, the ids of the contexts holding it, in
sequence order, and its attributes."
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

(defquery windows ()
  "Every adopted, open window, with its id, app id and raw title (null when it
has none), whether the current seat focuses it, the ids of the contexts holding
it (empty for an orphan), and its attributes: a JSON object of key to a string
or an array of strings, {} when the window has none."
  (:fields (id :id) (app-id :string) (title :string) (focused :boolean)
           (contexts :ids) (attributes :attributes))
  (:line title app-id id)                ; the designator last (DEC-178)
  (mapcar #'window-item
          (remove-if-not (lambda (window) (attachable-p *wm* window))
                         (wm-windows *wm*))))
