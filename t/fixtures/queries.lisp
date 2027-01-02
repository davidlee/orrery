;;;; Query fixtures: a WM for the shipped queries to describe, and the decoded
;;;; items a query serves from it.

(in-package #:orrery/tests)

(defun reply-json (call outcome)
  (encode-reply (outcome-reply call outcome)))

(defun reply-items (reply)
  "The items of a decoded ok reply, as a list."
  (coerce (gethash "ok" reply) 'list))

(defun shipped-table (wire-name)
  "A table holding the shipped entry WIRE-NAME and the parameter types the
shipped queries and context commands take."
  (reduce #'table-add-type '("context" "keymap" "attributes" "string" "output")
          :key #'shipped-type
          :initial-value (table-add-entry (make-table) (shipped-entry wire-name))))

(defun served-text (wm wire-name &key lines-p (arguments '()))
  "The reply text of the shipped query WIRE-NAME, served from a table holding
it and the context and keymap parameter types, over WM with *WM* bound as on the WM thread.
ARGUMENTS is the call's parsed arguments, as MAKE-CALL :arguments takes them:
a list of designators."
  (let* ((table (shipped-table wire-name))
         (call (make-call :entry (find-entry table wire-name)
                          :arguments arguments :lines-p lines-p))
         (*wm* wm))
    (reply-json call (perform-call call table))))

(defun served-reply (wm wire-name &rest keys)
  "SERVED-TEXT of the shipped query WIRE-NAME, with KEYS, decoded."
  (com.inuoe.jzon:parse (apply #'served-text wm wire-name keys)))

(defun answered (request provider)
  "ANSWER's reply to REQUEST, a parsed request, under PROVIDER, decoded."
  (com.inuoe.jzon:parse (answer request provider)))

(defun ask (line provider)
  "ANSWER's reply to the request LINE under PROVIDER, decoded."
  (answered (parse-request line) provider))

(defun ask-table (line table)
  "ASK of LINE over a provider that always gives TABLE."
  (ask line (constantly table)))

(defun answered-reply (wm wire-name &rest arguments)
  "The decoded reply the socket's ANSWER gives a request for the shipped WIRE-NAME
with the wire ARGUMENTS, served from a table holding it: performed on the thread
of WM, running without river, as a unit, so a failure answers failed."
  (let ((table (shipped-table wire-name)))
    (call-with-running-wm
     wm
     (lambda ()
       (answered (make-request :command wire-name :arguments arguments)
                 (constantly table))))))

(defun wire-reply (wm wire-name &rest arguments)
  "The decoded reply of the shipped WIRE-NAME to a request with the wire
ARGUMENTS, text as a client sends it, validated and performed over WM with *WM*
bound as on the WM thread; or the request error validation answers before any
call is made."
  (let* ((table (shipped-table wire-name))
         (call (validate-request (make-request :command wire-name
                                               :arguments arguments)
                                 table))
         (*wm* wm))
    (if (request-error-p call)
        call
        (com.inuoe.jzon:parse (reply-json call (perform-call call table))))))

(defun served-items (wm wire-name &key lines-p (arguments '()))
  "The decoded items of the shipped query WIRE-NAME, served from a table holding
it, over WM with *WM* bound as on the WM thread, and the reply's warnings as a
second value, a list, empty when absent. ARGUMENTS is as SERVED-REPLY takes it."
  (let* ((reply (served-reply wm wire-name :lines-p lines-p :arguments arguments))
         (warnings (gethash "warnings" reply)))
    (values (reply-items reply)
            (if warnings (coerce warnings 'list) '()))))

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

(defun plan-item-form (item)
  "ITEM of the plan query as the compact list (kind id x y width height tier
windows), with JSON nulls as NIL and windows as a list."
  (flet ((value (key)
           (let ((field (item-field item key)))
             (if (eq field 'null) nil field))))
    (list (value "kind") (value "id") (value "x") (value "y")
          (value "width") (value "height") (value "tier")
          (array-list (value "windows")))))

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

(defun object-alist (object)
  "OBJECT, a decoded JSON object, as an alist sorted by name."
  (sort (alexandria:hash-table-alist object) #'string< :key #'car))
