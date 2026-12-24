;;;; The exports, read back as values by parsers that are not the library's:
;;;; Python's json and tomllib.

(in-package #:orrery.projects/tests)
(in-suite :projects)

(defparameter *decoder* "
import json, sys, tomllib

def lisp(value):
    if value is True: return 't'
    if value is False: return ':false'
    if value is None: return ':null'
    if isinstance(value, int): return str(value)
    if isinstance(value, str):
        return '\"' + value.replace('\\\\', '\\\\\\\\').replace('\"', '\\\\\"') + '\"'
    if isinstance(value, dict): value = [[k, value[k]] for k in sorted(value)]
    return '(' + ' '.join(map(lisp, value)) + ')'

path = sys.argv[1]
parser = tomllib if path.endswith('.toml') else json
with open(path, 'rb') as file:
    text = file.read().decode('utf-8')
sys.stdout.buffer.write(lisp(parser.loads(text)).encode('utf-8'))
"
  "Prints a JSON or TOML file as a Lisp value: objects and tables as lists of
\(key value) in key order, false as :FALSE and null as :NULL.")

(defun decoded (format)
  "The value of the site's export in FORMAT, json or toml."
  (let ((*read-eval* nil))
    (read-from-string
     (uiop:run-program (list "python3" "-c" *decoder* (export-path format))
                       :output :string :external-format :utf-8))))

(defun exported (format &rest declarations)
  "The value in FORMAT of the export of DECLARATIONS."
  (with-site
    (apply #'publish *registry* declarations)
    (export-site)
    (decoded format)))

(defparameter *described*
  '((:name "all" :root "/srv/my project" :description "A thing" :colour "#ABCDEF"
     :additional-roots ("/srv/b" "/srv/a") :related ("Bare ID"))
    ("Bare ID" :name "bare" :active nil))
  "A project with every field and one with none it may lack.")

(test json-holds-the-version-1-fields-of-every-project
  (is (equal '(("projects"
                ((("active" t) ("additional_roots" ("/srv/b" "/srv/a"))
                  ("colour" "#abcdef") ("description" "A thing") ("id" "all")
                  ("name" "all") ("related" ("Bare ID")) ("root" "/srv/my project"))
                 (("active" :false) ("additional_roots" ()) ("colour" :null)
                  ("description" :null) ("id" "Bare ID") ("name" "bare")
                  ("related" ("all")) ("root" :null))))
               ("version" 1))
             (apply #'exported "json" *described*))))

(test toml-omits-what-is-absent
  (is (equal '(("projects"
                ((("active" t) ("additional_roots" ("/srv/b" "/srv/a"))
                  ("colour" "#abcdef") ("description" "A thing") ("id" "all")
                  ("name" "all") ("related" ("Bare ID")) ("root" "/srv/my project"))
                 (("active" :false) ("additional_roots" ()) ("id" "Bare ID")
                  ("name" "bare") ("related" ("all")))))
               ("version" 1))
             (apply #'exported "toml" *described*))))

(test an-empty-registry-exports-no-projects
  (dolist (format '("json" "toml"))
    (is (equal '(("projects" ()) ("version" 1)) (exported format)))))

(defun every-kind-of-character ()
  "Latin-1, controls, quotes and backslash included, and some characters beyond."
  (concatenate 'string
               (loop for code below 256 collect (code-char code))
               (mapcar #'code-char '(#x3BB #xD7FF #xE000 #xFFFF #x1F600 #x10FFFF))))

(test any-text-is-read-back-as-it-was
  (let* ((text (every-kind-of-character))
         ;; a path may hold all of it but NUL, and / would divide it
         (path (uiop:strcat "/" (remove #\/ (remove (code-char 0) text)))))
    (dolist (format '("json" "toml"))
      (let ((project (caadar (exported format `(:name "a" :description ,text
                                                :additional-roots (,path))))))
        (is (equal `("description" ,text) (assoc "description" project :test #'equal)))
        (is (equal `("additional_roots" (,path))
                   (assoc "additional_roots" project :test #'equal)))))))
