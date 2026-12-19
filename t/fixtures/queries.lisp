;;;; Query fixtures: a WM for the shipped queries to describe, and the decoded
;;;; items a query serves from it.

(in-package #:orrery/tests)

(defun reply-json (call outcome)
  (encode-reply (outcome-reply call outcome)))

(defun reply-items (reply)
  "The items of a decoded ok reply, as a list."
  (coerce (gethash "ok" reply) 'list))

(defun served-items (wm wire-name &key lines-p)
  "The decoded items of the shipped query WIRE-NAME, served from a table holding
only it, over WM with *WM* bound as on the WM thread."
  (let* ((table (table-add-entry (make-table) (shipped-entry wire-name)))
         (call (make-call :entry (find-entry table wire-name)
                          :arguments '() :lines-p lines-p))
         (*wm* wm))
    (reply-items
     (com.inuoe.jzon:parse (reply-json call (perform-call call table))))))

(defun item-field (item key)
  "ITEM's field KEY; an error when the key is missing, so a missing field is not
read as false."
  (multiple-value-bind (value present) (gethash key item)
    (unless present (error "item has no ~S field" key))
    value))

(defun field-of (items id key)
  "Field KEY of the item with id ID among ITEMS."
  (item-field (find id items :key (lambda (item) (item-field item "id"))
                             :test #'string=)
              key))

(defun array-list (array)
  (coerce array 'list))

;;; The world: contexts home (a b x), "work" (c d x), an unnamed one (e) and the
;;; trailing blank one. The primary seat focuses b at home and d in work. The WM
;;; also knows o (in no context), n (not adopted) and z (closed). The test
;;; switches to "work", so recency order is work, home, unnamed, blank while
;;; sequence order is home, work, unnamed, blank.

(defun query-window (id &key app-id title adopted-p closed-p)
  "An identified window with the given fields; adopted unless ADOPTED-P is :NO."
  (let ((window (identified-window id :adopted-p (not (eq adopted-p :no)))))
    (setf (orrery.wm::window-app-id window) app-id
          (orrery.wm::window-title window) title
          (orrery.wm::window-closed-p window) closed-p)
    window))

(defun report-window-identity (window identifier width height)
  "Give WINDOW the IDENTIFIER and reported size river would, as the window
queries serve them."
  (setf (orrery.wm::window-identifier window) identifier
        (orrery.wm::window-width window) width
        (orrery.wm::window-height window) height)
  window)

(defparameter *tabbed-title* (format nil "one~Ctwo~Cthree" #\Tab #\Newline))

(defun query-world ()
  "A string-id WM, on \"work\", as in the comment above."
  (let* ((windows (list (query-window "a" :app-id "alpha" :title "Alpha")
                        (query-window "b" :app-id "beta" :title "Beta")
                        (query-window "x" :app-id "ex" :title "Ex")
                        (query-window "c" :app-id "foot" :title *tabbed-title*)
                        (query-window "d" :app-id "delta" :title "Delta")
                        (query-window "e" :app-id "term")
                        (query-window "o" :app-id "orphan" :title "Orphan")
                        (query-window "n" :adopted-p :no)
                        (query-window "z" :closed-p t)))
         (by-id (lambda (&rest ids)
                  (mapcar (lambda (id) (find id windows :key #'orrery.wm::window-id
                                                        :test #'string=))
                          ids)))
         (wm (make-test-wm
              :minter (string-minter)
              :tree (list* 'share-h nil (funcall by-id "a" "b" "x"))
              :focus (funcall by-id "a" "b")
              :contexts (list (list :name "work"
                                    :tree (list* 'share-h nil (funcall by-id "c" "d" "x"))
                                    :focus (funcall by-id "c" "d"))
                              (list :tree (list* 'share-h nil (funcall by-id "e")))))))
    (apply #'register-windows wm windows)
    (run-command wm #'switch-context "work")
    wm))

;;; Named windows and trees for the tree query tests.

(defun named-window (name)
  "An adopted window called NAME, its id, app id and title its own text, so a
line the tree query prints reads at a glance."
  (let* ((text (string-downcase (symbol-name name)))
         (window (make-window name (intern (format nil "~A-NODE" name) :keyword)
                              text)))
    (setf (window-app-id window) "editor"
          (window-title window) text
          (orrery.wm::window-new-p window) nil)
    window))

(defun named-tree-wm (form focus &key contexts)
  "A WM whose cell holds the tree literal FORM, its windows named a, b and c as
NAMED-WINDOW makes them; FOCUS is the name the one seat focuses, or a list of
names, most recent last. CONTEXTS are further contexts, most recently used
first: a list of (:NAME NAME :TREE FORM) plists, their trees literals over the
same window names."
  (let ((windows (loop for name in '(a b c) collect (cons name (named-window name)))))
    (make-test-wm :tree (sublis windows form)
                  :focus (mapcar (lambda (name) (cdr (assoc name windows)))
                                 (if (listp focus) focus (list focus)))
                  :contexts (loop for context in contexts
                                  collect (list :name (getf context :name)
                                                :tree (sublis windows
                                                              (getf context :tree)))))))
