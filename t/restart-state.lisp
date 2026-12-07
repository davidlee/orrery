;;;; The restart-state codec, text half (SL-017 PHASE-01): attribute records,
;;;; encoding a snapshot, the header, and decoding a body with every check.
;;;; Pure: text lives in string streams. Bodies are literals (see
;;;; t/fixtures/restart-state.lisp); a malformed shape is a one-field
;;;; perturbation of a valid one, so what makes it a problem is the
;;;; perturbation and nothing else.

(in-package #:orrery/tests)

(def-suite* restart-state :in :unit)

;;; Helpers local to this file

(defun is-problem (description body)
  "Check that decoding the BODY literal gives no state and a problem string."
  (multiple-value-bind (saved problem) (decode-body body)
    (is (null saved) "~A: the file decoded" description)
    (is (stringp problem) "~A: no problem string, got ~S" description problem)))

(defun is-text-problem (description text)
  "Check that decoding TEXT, header and body, gives no state and a problem."
  (multiple-value-bind (saved problem) (decode-restart-text text)
    (is (null saved) "~A: the file decoded" description)
    (is (stringp problem) "~A: no problem string, got ~S" description problem)))

(defmacro are-problems (&body cases)
  "Each of CASES, (DESCRIPTION BODY-FORM), is a body that must be a problem."
  `(progn ,@(loop for (description body) in cases
                  collect `(is-problem ,description ,body))))

(defun in-context (&rest overrides)
  "A body whose only context is the default one with OVERRIDES."
  (body-literal :contexts (list (apply #'context-literal overrides))))

(defun other-context (&rest overrides)
  "A second valid context, sharing nothing with the default one but its window."
  (apply #'context-literal
         (append overrides
                 (list :id "b8r5y3z" :ordinal 2
                       :tree (saved-tree-literal :id "m2k7j4g")))))

(defun plus-window (&rest overrides)
  "A body with the default window and a second one, which no tree holds, with
OVERRIDES: only the window checks can fail it."
  (body-literal
   :windows (list (window-literal)
                  (apply #'window-literal
                         (append overrides
                                 (list :identifier "0f9e8d7c6b5a" :id "t4v8c2m"))))))

(defun floating-window-literal (&rest overrides)
  "A window that may float: it has a box."
  (apply #'window-literal
         (append overrides
                 (list :identifier "deadbeef0001" :id "t4v8c2m"
                       :box '(1/4 1/4 1/2 1/2)))))

(defun empty-tree-literal (id)
  "A saved container with ID, the default rule and no children."
  (saved-tree-literal :id id :children '()))

(defun saved-tree-of (saved-state)
  "The tree of the first context of SAVED-STATE."
  (saved-context-tree (first (saved-state-contexts saved-state))))

(defun note-mentions-p (name notes)
  "True when one of NOTES, strings, names NAME, in any case."
  (some (lambda (note) (search name note :test #'char-equal)) notes))

(defun long-string (length)
  "A string of LENGTH characters, a valid attribute value when short enough."
  (make-string length :initial-element #\x))

;;; Attribute records

(test an-attribute-record-as-a-window-holds-it-is-accepted
  ;; rejects: a predicate that wants the wire form (vectors) or refuses a
  ;; list value, or one that refuses the empty record every window starts with
  (is (attribute-record-p '()))
  (is (attribute-record-p '(("role" . "scratch"))))
  (is (attribute-record-p '(("role" . "scratch") ("tags" "a" "b"))))
  (is (attribute-record-p '(("tags" "only")))))

(test an-attribute-record-outside-the-grammar-is-refused
  ;; rejects: checking values but not keys, keys but not duplicates, or the
  ;; empty list that a record never holds (nil is the deletion marker)
  (is-false (attribute-record-p '(("bad key" . "x"))) "a key with a space")
  (is-false (attribute-record-p '(("" . "x"))) "an empty key")
  (is-false (attribute-record-p '((:role . "x"))) "a key that is not a string")
  (is-false (attribute-record-p '(("a" . "1") ("a" . "2"))) "a duplicate key")
  (is-false (attribute-record-p '(("a"))) "an empty list value")
  (is-false (attribute-record-p '(("a" . 1))) "a number value")
  (is-false (attribute-record-p '(("a" 1 2))) "a list of numbers")
  (is-false (attribute-record-p '("a")) "not an alist")
  (is-false (attribute-record-p "a") "not a list"))

(test an-attribute-record-over-the-length-bounds-is-refused
  (let ((over (long-string (1+ +max-attribute-value-length+))))
    (is-false (attribute-record-p (list (cons "a" over))) "an over-long string")
    (is-false (attribute-record-p (list (list "a" "fine" over)))
              "an over-long string in a list"))
  (is-false (attribute-record-p
             (list (cons "a" (loop repeat (1+ +max-attribute-array-length+)
                                   collect "x"))))
            "a list over the array bound"))

(test an-attribute-record-over-the-record-bounds-is-refused
  ;; each part is within its bound; the whole is not
  (is-false (attribute-record-p
             (loop for index below (1+ +max-attribute-keys+)
                   collect (cons (format nil "k~D" index) "v")))
            "too many keys")
  (let ((record (loop for index below +max-attribute-keys+
                      collect (cons (format nil "k~D" index)
                                    (long-string +max-attribute-value-length+)))))
    (is (every (lambda (entry)
                 (attribute-record-p (list entry)))
               record)
        "each entry alone is within bounds")
    (is-false (attribute-record-p record) "too many bytes")))

(test attribute-value-p-still-takes-the-wire-form
  ;; the wire form is a string or a vector of strings; restating it over
  ;; shared checks must not widen it to a record's list
  (is (attribute-value-p "x"))
  (is (attribute-value-p #("a" "b")))
  (is-false (attribute-value-p '("a")) "a list is a record's, not the wire's")
  (is-false (attribute-value-p 5))
  (is-false (attribute-value-p "") "an empty string")
  (is-false (attribute-value-p #()) "an empty vector")
  (is-false (attribute-value-p #(1)) "a vector of numbers")
  (is-false (attribute-value-p (long-string (1+ +max-attribute-value-length+)))
            "an over-long string"))

;;; The literals are sound

(test the-default-body-decodes-to-itself
  ;; the control for every perturbation below: if this fails, so do they,
  ;; for the wrong reason
  (let ((body (body-literal)))
    (is (equal body (saved-state-form (decode-body body))))))

(test a-saved-state-built-from-a-literal-reads-back-as-that-literal
  ;; windows are listed in identifier order, the order SAVED-STATE-FORM gives
  (let ((body (body-literal :contexts (list (context-literal :name "mail")
                                            (other-context))
                            :windows (list (window-literal)
                                           (floating-window-literal)))))
    (is (equal body (saved-state-form (apply #'saved-state-of body))))))

;;; Encoding: the header

(test the-header-gives-the-format-and-the-session
  (let ((session '(38 1042 1796629000 512000000)))
    (with-input-from-string (stream (encode-snapshot (snapshot-of) session))
      (multiple-value-bind (format read-session problem)
          (read-restart-header stream)
        (is (eql +restart-state-format+ format))
        (is (equal session read-session))
        (is (null problem))))))

(test one-stream-carries-the-header-then-the-body
  ;; D1: the session reads the header, decides, then decodes the rest of the
  ;; same stream; the body reader must not expect the header again
  (let ((text (with-output-to-string (stream)
                (encode-restart-state (snapshot-of :contexts '((:tree (share-h () a))))
                                      '(1) stream))))
    (with-input-from-string (stream text)
      (is (equal '(1) (nth-value 1 (read-restart-header stream))))
      (let ((saved (decode-restart-state stream)))
        (is (equal '((1 () "a")) (fifth (saved-tree-of saved))))))))

(test a-header-of-another-format-is-still-read
  ;; the session discards it, not the header reader
  (with-input-from-string
      (stream (printed '(:orrery-restart-state :format 2 :session (1))))
    (multiple-value-bind (format session problem) (read-restart-header stream)
      (is (eql 2 format))
      (is (equal '(1) session))
      (is (null problem)))))

(test a-header-that-is-not-one-is-a-problem-not-a-signal
  (flet ((problem-of (text)
           (with-input-from-string (stream text)
             (multiple-value-bind (format session problem)
                 (read-restart-header stream)
               (is (null format))
               (is (null session))
               problem))))
    (is (stringp (problem-of "")) "an empty file")
    (is (stringp (problem-of "(:orrery-restart-state :format")) "a truncated header")
    (is (stringp (problem-of ")")) "a stray close")
    (is (stringp (problem-of "5")) "not a list")
    (is (stringp (problem-of "(:something-else :format 1 :session (1))"))
        "a header of something else")
    (is (stringp (problem-of "(:orrery-restart-state :format 1)"))
        "a header with no session")
    (is (stringp (problem-of "(:orrery-restart-state :format 1 :session (cl-user::x))"))
        "a session that is not plain data")
    (is (stringp (problem-of "(:orrery-restart-state :format \"1\" :session (1))"))
        "a format that is not an integer")))

;;; Encoding: what it keeps

(test a-snapshot-round-trips-through-encode-and-decode
  ;; nested containers, ratio and float params, ratio weights, marks on tiles
  ;; and floats, a named context and two unnamed, a policy, visited both ways
  (let ((snapshot
           (snapshot-of
            :contexts
            (list (list :tree '(master-stack (:ratio 3/5 :scale 0.25d0)
                                (a 2/3) ((share-v () b (c 1/2)) 3) d)
                        :floating '((f 1 (:fullscreen :off)))
                        :name "mail" :policy :last)
                  (list :tree (container 'overlay :params '(:flag t :none nil)
                                         :children (list (child 'a 1 '(:maximized :on))
                                                         (child 'e 2)))
                        :visited-p nil)
                  (list :tree '(tabbed () a) :policy :after-focused))
            :windows '((f :box (1/4 1/4 1/2 1/2)))
            :focus '((0 . d) (0 . f) (2 . a)))))
    (multiple-value-bind (saved notes) (round-trip snapshot)
      (is (null notes) "notes: ~S" notes)
      (is (equal
           (body-literal
            :contexts
            (list (context-literal
                   :id "ctxa" :ordinal 1 :name "mail" :policy :last
                   :tree '(:container "222" ("ORRERY.MODEL" "MASTER-STACK")
                           (:ratio 3/5 :scale 0.25d0)
                           ((2/3 () "a")
                            (3 () (:container "223" ("ORRERY.MODEL" "SHARE-V") ()
                                   ((1 () "b") (1/2 () "c"))))
                            (1 () "d")))
                   :floating '((1 (:fullscreen :off) "f")))
                  (context-literal
                   :id "ctxb" :ordinal 2 :visited nil
                   :tree '(:container "224" ("ORRERY.MODEL" "OVERLAY")
                           (:flag t :none nil)
                           ((1 (:maximized :on) "a") (2 () "e"))))
                  (context-literal
                   :id "ctxc" :ordinal 3 :policy :after-focused
                   :tree '(:container "225" ("ORRERY.MODEL" "TABBED") ()
                           ((1 () "a")))))
            :windows (mapcar (lambda (symbol)
                               (apply #'window-literal
                                      :identifier (string-downcase symbol)
                                      :id (format nil "w~(~A~)" symbol)
                                      (when (eq symbol 'f)
                                        '(:box (1/4 1/4 1/2 1/2)))))
                             '(a b c d e f))
            :focus '(("ctxa" . "d") ("ctxa" . "f") ("ctxc" . "a")))
           (saved-state-form saved))))))

(test window-facts-round-trip
  ;; both request flags true and false, a box, a list-valued attribute, and a
  ;; window no cell holds
  (let ((snapshot
          (snapshot-of
           :contexts '((:tree (share-h () a b d)))
           :windows '((a :box (1/4 1/4 1/2 1/2)
                         :attributes (("role" . "scratch"))
                         :fullscreen-requested-p t)
                      (b :attributes (("tags" "x" "y"))
                         :maximize-requested-p t)
                      (c :box (0 0 1 1/3)
                         :fullscreen-requested-p t :maximize-requested-p t)))))
    (is (equal
         (list (window-literal :identifier "a" :id "wa" :box '(1/4 1/4 1/2 1/2)
                               :attributes '(("role" . "scratch"))
                               :fullscreen-requested t)
               (window-literal :identifier "b" :id "wb"
                               :attributes '(("tags" "x" "y"))
                               :maximize-requested t)
               (window-literal :identifier "c" :id "wc" :box '(0 0 1 1/3)
                               :fullscreen-requested t :maximize-requested t)
               (window-literal :identifier "d" :id "wd"))
         (getf (saved-state-form (round-trip snapshot)) :windows)))))

;;; Encoding: a window without facts

(test a-window-without-an-identifier-is-left-out-and-its-leaf-is-gone
  ;; g: river gave it no identifier. It leaves the facts, the floats and the
  ;; focus; its leaf keeps its place as :gone. rejects: pruning the leaf,
  ;; keeping its floating entry or focus entry, or writing it without facts
  (multiple-value-bind (saved notes)
      (round-trip (snapshot-of
                   :contexts '((:tree (share-h () a g) :floating (f g)))
                   :windows '((f :box (1/4 1/4 1/2 1/2)))
                   :without-facts '(g)
                   :focus '((0 . g) (0 . a) (0 . f))))
    (declare (ignore notes))
    (is (equal
         (body-literal
          :contexts
          (list (context-literal
                 :id "ctxa"
                 :tree '(:container "222" ("ORRERY.MODEL" "SHARE-H") ()
                         ((1 () "a") (1 () :gone)))
                 :floating '((1 () "f"))))
          :windows (list (window-literal :identifier "a" :id "wa")
                         (window-literal :identifier "f" :id "wf"
                                         :box '(1/4 1/4 1/2 1/2)))
          :focus '(("ctxa" . "a") ("ctxa" . "f")))
         (saved-state-form saved)))))

(test a-window-closed-and-not-reaped-is-left-out-and-its-leaf-is-gone
  ;; h: closed, and the sequence that published it has not yet reaped it, so
  ;; it is absent from the snapshot's windows; here it sits in a nested
  ;; container and is the only window of the second context
  (multiple-value-bind (saved notes)
      (round-trip (snapshot-of
                   :contexts '((:tree (master-stack (:ratio 3/5)
                                       a (share-v () b h)))
                               (:tree (overlay () h)))
                   :without-facts '(h)
                   :focus '((1 . h) (0 . b))))
    (declare (ignore notes))
    (is (equal
         (body-literal
          :contexts
          (list (context-literal
                 :id "ctxa"
                 :tree '(:container "222" ("ORRERY.MODEL" "MASTER-STACK")
                         (:ratio 3/5)
                         ((1 () "a")
                          (1 () (:container "223" ("ORRERY.MODEL" "SHARE-V") ()
                                 ((1 () "b") (1 () :gone)))))))
                (context-literal
                 :id "ctxb" :ordinal 2
                 :tree '(:container "224" ("ORRERY.MODEL" "OVERLAY") ()
                         ((1 () :gone)))))
          :windows (list (window-literal :identifier "a" :id "wa")
                         (window-literal :identifier "b" :id "wb"))
          :focus '(("ctxa" . "b")))
         (saved-state-form saved)))))

;;; Encoding: values outside the domain

(defun params-after-round-trip (params)
  "(values params notes): the params of a two-window share-h container that
holds PARAMS, as decoded, and the notes the encoder made. A text that does not
decode fails the calling test."
  (multiple-value-bind (saved notes problem)
      (round-trip (snapshot-of :contexts (list (list :tree `(share-h ,params a b)))))
    (is (not (null saved)) "the text did not decode: ~A" problem)
    (values (and saved (fourth (saved-tree-of saved))) notes)))

(test a-function-valued-param-is-left-out-and-noted
  (multiple-value-bind (params notes)
      (params-after-round-trip (list :ratio 3/5 :hook #'car))
    (is (equal '(:ratio 3/5) params))
    (is (note-mentions-p "hook" notes) "notes: ~S" notes)))

(test an-infinite-float-param-is-left-out-and-noted
  (multiple-value-bind (params notes)
      (params-after-round-trip
       (list :ratio 3/5 :stretch sb-ext:double-float-positive-infinity))
    (is (equal '(:ratio 3/5) params))
    (is (note-mentions-p "stretch" notes) "notes: ~S" notes)))

(test a-param-whose-value-is-a-non-keyword-symbol-is-left-out-and-noted
  (multiple-value-bind (params notes)
      (params-after-round-trip (list :ratio 3/5 :mode 'tile))
    (is (equal '(:ratio 3/5) params))
    (is (note-mentions-p "mode" notes) "notes: ~S" notes)))

(test a-param-with-a-non-keyword-key-is-left-out-and-noted
  ;; a user rule's private key, with a value that is itself plain data
  (multiple-value-bind (params notes)
      (params-after-round-trip (list :ratio 3/5 'gap 1/2))
    (is (equal '(:ratio 3/5) params))
    (is (note-mentions-p "gap" notes) "notes: ~S" notes)))

(test plain-data-params-are-kept-and-need-no-note
  ;; the filter must not over-reach: keywords, t, nil, strings, ratios, finite
  ;; floats and nested proper lists are all in the domain
  (let ((params (list :a :b :c t :d nil :e "text" :f 1/3 :g 1.5d0 :h '(1 (2 "x") :k))))
    (multiple-value-bind (kept notes) (params-after-round-trip params)
      (is (equal params kept))
      (is (null notes)))))

(test a-rule-with-no-package-is-written-as-nil-and-noted
  (with-rules ((private))
    (multiple-value-bind (saved notes problem)
        (round-trip (snapshot-of :contexts (list (list :tree `(,private () a b)))))
      (is (not (null saved)) "the text did not decode: ~A" problem)
      (is (null (third (saved-tree-of saved))))
      (is (= 1 (length notes)) "notes: ~S" notes))))

(test encoding-reads-no-rule-traits
  ;; RV-074 F-15: the encoder runs on the saver thread, and a rule's traits
  ;; belong to the WM thread. A one-child container is collapsed by normalise
  ;; only while its rule is transparent, so an encoder that normalised, or
  ;; read transparency at all, would write different text once the traits
  ;; change after the snapshot is taken.
  (let* ((snapshot (snapshot-of
                    :contexts '((:tree (share-h () (share-v () a) b)))))
         (transparent (encode-snapshot snapshot)))
    (with-rule-traits (('share-h :transparent-p nil)
                       ('share-v :transparent-p nil))
      (is (string= transparent (encode-snapshot snapshot))
          "the text changed with the rules' transparency"))))

;;; Decoding: the control, and the order of reading

(test decoding-a-body-with-a-floating-window-and-a-second-context-succeeds
  ;; the positive twin of the membership and uniqueness checks below
  (let ((body (body-literal
               :contexts (list (context-literal
                                :floating '((1 (:fullscreen :off) "deadbeef0001")))
                               (other-context))
               :windows (list (window-literal) (floating-window-literal)))))
    (is (equal body (saved-state-form (decode-body body))))))

(test two-unnamed-contexts-are-allowed
  (is (saved-state-p
       (decode-body (body-literal :contexts (list (context-literal :name nil)
                                                  (other-context :name nil)))))))

(test a-focus-entry-naming-nothing-the-state-holds-is-not-a-problem
  ;; it is dropped when the restore applies
  (is (saved-state-p
       (decode-body (body-literal :focus '(("zzzzzzz" . "a1b2c3d4e5f6")
                                           ("k3m9q2x" . "nothing-by-this-name")))))))

(test atoms-and-t-and-nil-are-data
  (is (saved-state-p
       (decode-body
        (in-context :tree (saved-tree-literal :params '(:flag t :none nil)))))))

;;; Decoding: malformed shapes

(test an-atom-that-is-not-a-keyword-t-or-nil-is-a-problem
  (are-problems
    ("a symbol as a param value"
     (in-context :tree (saved-tree-literal :params '(:mode cl-user::tile))))
    ("a symbol as a policy"
     (in-context :policy 'last))
    ("a symbol as a window attribute value"
     (body-literal :windows (list (window-literal :attributes '(("a" . cl-user::b))))))))

(test the-body-must-hold-each-key-once
  (are-problems
    ("not a list" "contexts")
    ("no focus" (list :contexts (list (context-literal))
                      :windows (list (window-literal))))
    ("an unknown key" (list* :extra 1 (body-literal)))
    ("a repeated key" (append (body-literal) (list :focus nil)))
    ("an odd plist" (append (body-literal) (list :extra)))))

(test each-context-check-is-made
  (are-problems
    ("no context" (body-literal :contexts '()))
    ("contexts that are not a list" (list :contexts 5 :windows () :focus ()))
    ("a context that is not a plist" (body-literal :contexts '("k3m9q2x")))
    ("a context with no id"
     (body-literal :contexts (list (alexandria:remove-from-plist
                                    (context-literal) :id))))
    ("a context with an unknown key"
     (body-literal :contexts (list (list* :extra 1 (context-literal)))))
    ("an id that is not a string" (in-context :id 42))
    ("an ordinal of zero" (in-context :ordinal 0))
    ("a negative ordinal" (in-context :ordinal -1))
    ("an ordinal that is not an integer" (in-context :ordinal 3/2))
    ("an ordinal that is a string" (in-context :ordinal "1"))
    ("a name that is not a string" (in-context :name 5))
    ("a policy that is no policy" (in-context :policy :middle))
    ("a policy that is a string" (in-context :policy "last"))
    ("a visited flag that is not a boolean" (in-context :visited 1))
    ("two contexts with one id"
     (body-literal :contexts (list (context-literal)
                                   (other-context :id "k3m9q2x"))))
    ("two contexts with one ordinal"
     (body-literal :contexts (list (context-literal)
                                   (other-context :ordinal 1))))
    ("two contexts with one name"
     (body-literal :contexts (list (context-literal :name "mail")
                                   (other-context :name "mail"))))))

(test each-tree-check-is-made
  (are-problems
    ("a tree that is not a list" (in-context :tree "p7w4n8d"))
    ("a tree that is not a container"
     (in-context :tree (cons :tile (rest (saved-tree-literal)))))
    ("a container with a missing part"
     (in-context :tree '(:container "p7w4n8d" ("ORRERY.MODEL" "MASTER-STACK") ())))
    ("a container with an extra part"
     (in-context :tree (append (saved-tree-literal) '(nil))))
    ("a container id that is not a string" (in-context :tree (saved-tree-literal :id 7)))
    ("a rule that is a bare string"
     (in-context :tree (saved-tree-literal :rule "MASTER-STACK")))
    ("a rule of one string"
     (in-context :tree (saved-tree-literal :rule '("ORRERY.MODEL"))))
    ("a rule of three strings"
     (in-context :tree (saved-tree-literal :rule '("A" "B" "C"))))
    ("a rule with a number in it"
     (in-context :tree (saved-tree-literal :rule '("ORRERY.MODEL" 5))))
    ("params of odd length" (in-context :tree (saved-tree-literal :params '(:ratio))))
    ("a param with a string key"
     (in-context :tree (saved-tree-literal :params '("ratio" 3/5))))
    ("a param whose value is a dotted pair"
     (in-context :tree (saved-tree-literal :params '(:ratio (1 . 2)))))
    ("children that are not a list" (in-context :tree (saved-tree-literal :children 5)))
    ("a child that is not a list" (in-context :tree (saved-tree-literal :children '(5))))
    ("a child of two parts"
     (in-context :tree (saved-tree-literal :children '((1 "a1b2c3d4e5f6")))))
    ("a child of four parts"
     (in-context :tree (saved-tree-literal
                        :children '((1 () "a1b2c3d4e5f6" :extra)))))
    ("an item that is a number"
     (in-context :tree (saved-tree-literal :children '((1 () 5)))))
    ("an item that is a keyword other than :gone"
     (in-context :tree (saved-tree-literal :children '((1 () :here)))))
    ("an item that is a malformed container"
     (in-context :tree (saved-tree-literal
                        :children `((1 () ,(empty-tree-literal 7))))))
    ("a weight of zero"
     (in-context :tree (saved-tree-literal :children '((0 () "a1b2c3d4e5f6")))))
    ("a negative weight"
     (in-context :tree (saved-tree-literal :children '((-1/2 () "a1b2c3d4e5f6")))))
    ("a weight that is a float"
     (in-context :tree (saved-tree-literal :children '((1.5d0 () "a1b2c3d4e5f6")))))
    ("a weight that is a string"
     (in-context :tree (saved-tree-literal :children '(("1" () "a1b2c3d4e5f6")))))
    ("marks of an unknown zoom"
     (in-context :tree (saved-tree-literal
                        :children '((1 (:zoomed :on) "a1b2c3d4e5f6")))))
    ("marks with an unknown state"
     (in-context :tree (saved-tree-literal
                        :children '((1 (:maximized :maybe) "a1b2c3d4e5f6")))))
    ("marks that name a zoom twice"
     (in-context :tree (saved-tree-literal
                        :children '((1 (:maximized :on :maximized :off)
                                     "a1b2c3d4e5f6")))))
    ("marks of odd length"
     (in-context :tree (saved-tree-literal
                        :children '((1 (:maximized) "a1b2c3d4e5f6")))))))

(test a-tree-at-the-depth-bound-decodes-and-one-level-deeper-is-a-problem
  ;; rejects: no bound (the 65-deep tree decodes), a bound one off either way
  (let ((at-bound (body-literal :contexts (list (context-literal
                                                 :tree (nested-tree-literal
                                                        +restart-state-max-depth+))))))
    (is (equal at-bound (saved-state-form (decode-body at-bound)))
        "a tree at the bound did not decode"))
  (is-problem "one level past the bound"
              (in-context :tree (nested-tree-literal
                                 (1+ +restart-state-max-depth+)))))

(test each-membership-check-is-made
  (are-problems
    ("an identifier twice in one tree"
     (in-context :tree (saved-tree-literal
                        :children '((1 () "a1b2c3d4e5f6") (1 () "a1b2c3d4e5f6")))))
    ("an identifier in the tree and in the floating list"
     (body-literal
      :contexts (list (context-literal
                       :tree (saved-tree-literal
                              :children '((1 () "a1b2c3d4e5f6") (1 () "deadbeef0001")))
                       :floating '((1 () "deadbeef0001"))))
      :windows (list (window-literal) (floating-window-literal))))
    ("an identifier twice in the floating list"
     (body-literal
      :contexts (list (context-literal
                       :floating '((1 () "deadbeef0001") (2 () "deadbeef0001"))))
      :windows (list (window-literal) (floating-window-literal))))
    ("a tree identifier with no facts"
     (in-context :tree (saved-tree-literal :children '((1 () "ffffffffffff")))))
    ("a floating identifier with no facts"
     (in-context :floating '((1 () "ffffffffffff"))))
    ("a floating identifier whose facts have no box"
     (body-literal
      :contexts (list (context-literal :floating '((1 () "deadbeef0001"))))
      :windows (list (window-literal) (floating-window-literal :box nil))))
    ("a floating entry that is :gone"
     (in-context :floating '((1 () :gone))))
    ("a floating entry that is not three parts"
     (in-context :floating '((1 "a1b2c3d4e5f6"))))
    ("a floating weight that is zero"
     (body-literal
      :contexts (list (context-literal :floating '((0 () "deadbeef0001"))))
      :windows (list (window-literal) (floating-window-literal))))
    ("a floating entry with bad marks"
     (body-literal
      :contexts (list (context-literal :floating '((1 (:maximized) "deadbeef0001"))))
      :windows (list (window-literal) (floating-window-literal))))))

(test each-window-check-is-made
  (are-problems
    ("windows that are not a list" (list :contexts (list (context-literal))
                                         :windows 5 :focus ()))
    ("a window that is not a plist" (body-literal :windows '("a1b2c3d4e5f6")))
    ("a window with no id"
     (body-literal :windows (list (alexandria:remove-from-plist
                                   (window-literal) :id))))
    ("a window with an unknown key"
     (body-literal :windows (list (list* :extra 1 (window-literal)))))
    ("an identifier that is not a string" (plus-window :identifier 5))
    ("an id that is not a string" (plus-window :id 5))
    ("a box of three numbers" (plus-window :box '(1/4 1/4 1/2)))
    ("a box with a zero width" (plus-window :box '(1/4 1/4 0 1/2)))
    ("a box with a negative height" (plus-window :box '(1/4 1/4 1/2 -1/2)))
    ("a box with a float" (plus-window :box '(0.25d0 1/4 1/2 1/2)))
    ("a box that is not a list" (plus-window :box 5))
    ("attributes outside the grammar"
     (plus-window :attributes '(("bad key" . "x"))))
    ("attributes with a duplicate key"
     (plus-window :attributes '(("a" . "1") ("a" . "2"))))
    ("attributes with an empty list value" (plus-window :attributes '(("a"))))
    ("attributes that are not an alist" (plus-window :attributes "a"))
    ("a fullscreen flag that is not a boolean" (plus-window :fullscreen-requested 1))
    ("a maximize flag that is not a boolean" (plus-window :maximize-requested :yes))
    ("two windows with one identifier"
     (plus-window :identifier "a1b2c3d4e5f6"))
    ("two windows with one id" (plus-window :id "q6n3w9e"))))

(test each-id-check-is-made
  (are-problems
    ("a context id outside the alphabet (an l)" (in-context :id "k3m9q2l"))
    ("a context id outside the alphabet (a zero)" (in-context :id "k3m9q20"))
    ("a context id outside the alphabet (upper case)" (in-context :id "K3M9Q2X"))
    ("a context id that is empty" (in-context :id ""))
    ("a container id outside the alphabet"
     (in-context :tree (saved-tree-literal :id "p7w4n8!")))
    ("a container id that is empty" (in-context :tree (saved-tree-literal :id "")))
    ("a nested container id outside the alphabet"
     (in-context :tree (saved-tree-literal
                        :children `((1 () ,(empty-tree-literal "p7w4 8d"))))))
    ("a window id outside the alphabet" (plus-window :id "t4v8c2o"))
    ("a window id that is empty" (plus-window :id ""))
    ("a container id shared with a context"
     (in-context :tree (saved-tree-literal :id "k3m9q2x")))
    ("a container id shared with a window"
     (in-context :tree (saved-tree-literal :id "q6n3w9e")))
    ("a window id shared with a context" (plus-window :id "k3m9q2x"))
    ("two containers with one id"
     (in-context :tree (saved-tree-literal
                        :children `((1 () "a1b2c3d4e5f6")
                                    (1 () ,(empty-tree-literal "p7w4n8d"))))))
    ("two containers with one id in two contexts"
     (body-literal :contexts (list (context-literal)
                                   (other-context
                                    :tree (saved-tree-literal :id "p7w4n8d")))))))

(test each-focus-check-is-made
  (are-problems
    ("a focus that is not a list" (body-literal :focus 5))
    ("a focus entry that is not a pair" (body-literal :focus '("a1b2c3d4e5f6")))
    ("a focus entry whose context is not a string"
     (body-literal :focus '((5 . "a1b2c3d4e5f6"))))
    ("a focus entry whose window is not a string"
     (body-literal :focus '(("k3m9q2x" . 5))))
    ("a focus entry whose window is a list"
     (body-literal :focus '(("k3m9q2x" "a1b2c3d4e5f6"))))))

;;; Decoding: text that is not data

(test a-truncated-file-is-a-problem
  (let ((text (restart-file-text (body-literal))))
    (is-text-problem "cut inside the body"
                     (subseq text 0 (- (length text) 10)))
    (is-text-problem "cut after the header"
                     (subseq text 0 (1+ (position #\Newline text))))
    (is-text-problem "an empty file" "")))

(test text-that-is-not-a-form-is-a-problem
  (is-text-problem "a stray close in the body"
                   (format nil "~A~%)" (printed (header-literal))))
  (is-text-problem "an unreadable symbol"
                   (format nil "~A~%(:contexts no-such-package:x)"
                           (printed (header-literal)))))

(defvar *reader-probe* nil
  "Set to T by anything the reader runs: a file must not make it so.")

(defstruct restart-probe
  (ran (setf *reader-probe* t)))

(defun is-read-refused (description body-text)
  "Check that a file whose body is BODY-TEXT is a problem and that nothing the
text names ran, even with *READ-EVAL* true outside the codec."
  (setf *reader-probe* nil)
  (let ((*read-eval* t))
    (is-text-problem description
                     (format nil "~A~%~A" (printed (header-literal)) body-text)))
  (is (null *reader-probe*) "~A: the reader ran the file's code" description))

(test the-reader-refuses-a-structure-literal-and-runs-nothing
  ;; #S would run the structure's constructor, and with it the slot's
  ;; initform, even with *read-eval* nil
  (is-read-refused "#S"
                   "(:contexts #S(ORRERY/TESTS::RESTART-PROBE) :windows () :focus ())"))

(test the-reader-refuses-a-label-and-ends
  ;; #1= builds a circular list a validating walk would never leave
  (is-read-refused "#1="
                   "(:contexts #1=(:a . #1#) :windows () :focus ())"))

(test the-reader-refuses-a-read-time-evaluation-and-runs-nothing
  (is-read-refused "#."
                   "(:contexts #.(setf ORRERY/TESTS::*READER-PROBE* t) :windows () :focus ())"))

(test the-reader-refuses-quote-backquote-and-comma
  (is-read-refused "quote" "(:contexts 'x :windows () :focus ())")
  (is-read-refused "backquote" "(:contexts `x :windows () :focus ())")
  (is-read-refused "comma" "(:contexts ,x :windows () :focus ())"))

(test the-header-reader-refuses-hash-forms-and-runs-nothing
  (setf *reader-probe* nil)
  (let ((*read-eval* t))
    (with-input-from-string
        (stream "(:orrery-restart-state :format #.(setf ORRERY/TESTS::*READER-PROBE* t) :session 1)")
      (multiple-value-bind (format session problem) (read-restart-header stream)
        (is (null format))
        (is (null session))
        (is (stringp problem)))))
  (is (null *reader-probe*) "the reader ran the header's code"))

;;; The ids of a saved state

(test the-ids-of-a-saved-state-are-every-context-container-and-window-id
  (let* ((state (saved-state-of
                 :contexts (list (context-literal
                                  :tree (saved-tree-literal
                                         :children `((1 () "a1b2c3d4e5f6")
                                                     (1 () ,(empty-tree-literal "h5t2v6c")))))
                                 (other-context))
                 :windows (list (window-literal)
                                (floating-window-literal))))
         (ids (saved-state-ids state))
         (expected '("k3m9q2x" "b8r5y3z"
                     "p7w4n8d" "h5t2v6c" "m2k7j4g"
                     "q6n3w9e" "t4v8c2m")))
    (is (alexandria:set-equal expected ids :test #'string=)
        "ids ~S, expected ~S" ids expected)
    (is (= (length expected) (length ids)) "an id appears twice in ~S" ids)))
