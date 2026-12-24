;;;; The immutable project record, its public readers and the rules for names,
;;;; IDs and colours.

(in-package #:orrery.projects)

(defun detached (value)
  "A copy of VALUE that shares no string or cons with it."
  (typecase value
    (string (copy-seq value))
    (cons (mapcar #'detached value))
    (t value)))

(defstruct (project (:constructor %make-project) (:conc-name %project-)
                    (:copier nil) (:predicate nil))
  (id nil :read-only t)
  (name nil :read-only t)
  (description nil :read-only t)
  (root nil :read-only t)
  (additional-roots nil :read-only t)
  (active t :read-only t)
  (colour nil :read-only t))

(defun make-project (&rest fields)
  "A project that owns its copies of FIELDS, keyed as the record's slots."
  (apply #'%make-project (detached fields)))

(macrolet ((define-readers (&rest readers)
             `(progn
                ,@(loop for (name slot documentation) in readers
                        collect `(defun ,name (project)
                                   ,documentation
                                   (detached (,slot project)))))))
  (define-readers
    (project-id %project-id "PROJECT's stable ID.")
    (project-name %project-name "PROJECT's lowercase unique name.")
    (project-description %project-description "PROJECT's description, or NIL.")
    (project-root %project-root "PROJECT's primary root, or NIL.")
    (project-additional-roots %project-additional-roots
     "PROJECT's further roots, in declaration order.")
    (project-active %project-active "True when PROJECT is offered for picking.")
    (project-colour %project-colour "PROJECT's colour as #rrggbb, or NIL.")))

(defun project-roots (project)
  (remove nil (cons (%project-root project) (%project-additional-roots project))))

;;; Names, IDs and colours

(defconstant +max-id-length+ 256
  "The most characters in an ID: an ID must fit a context attribute, whose
bound is +MAX-ATTRIBUTE-VALUE-LENGTH+ in orrery's src/model/attributes.lisp.")

(defun id-p (string)
  "True when STRING can be an ID: 1 to +MAX-ID-LENGTH+ Unicode scalar values,
none a control character."
  (and (<= 1 (length string) +max-id-length+)
       (encodable-p string)
       (notany (lambda (character)
                 (eq (sb-unicode:general-category character) :cc))
               string)))

(defun ascii-downcase (string)
  "STRING with its ASCII capitals, and no other character, lowercased."
  (map 'string (lambda (c) (if (char<= #\A c #\Z) (char-downcase c) c)) string))

(defun name-char-p (character)
  (or (char<= #\a character #\z)
      (char<= #\0 character #\9)
      (find character "_-")))

(defun name-p (string)
  "True when STRING is a name: [a-z0-9_-] with at least one letter or digit."
  (and (every #'name-char-p string)
       (notevery (lambda (c) (find c "_-")) string)))

(defun fold-name (string)
  "STRING folded towards a name: lowercased, . to _ and other strangers to -."
  (map 'string (lambda (c)
                 (cond ((name-char-p c) c)
                       ((char= c #\.) #\_)
                       (t #\-)))
       (ascii-downcase string)))

(defun root-basename (root)
  "The last component of the normalised ROOT; NIL for no root or for /."
  (when (and root (string/= root "/"))
    (subseq root (1+ (position #\/ root :from-end t)))))

(defun colour-p (string)
  "True when STRING is #RRGGBB."
  (and (= (length string) 7)
       (char= (char string 0) #\#)
       (every (lambda (c) (find c "0123456789abcdefABCDEF")) (subseq string 1))))
