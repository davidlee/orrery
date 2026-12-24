;;;; The project registry as commands and queries: its reload and its status.
;;;; The work is the session's (src/session/projects.lisp).

(in-package #:orrery.commands)

(defcommand reload-project-registry ()
  "Load the project declarations again, in the background, and export them. Done
means scheduled, not loaded: PROJECT-REGISTRY-STATUS, and a notification, say what
came of it. A load still under way gives up its place to this one. Refused while a
load is being published, and while two are unfinished."
  (request-project-load *wm*))

(defquery project-registry-status ()
  "How the project registry stands, as one item: the state of the latest load,
idle, loading, no-file, ready or failed; the path of its declaration file; the
generation of the projects now published and how many of them are active; and what
the load said, null before the first. A failed load leaves the projects published
before it."
  (:fields (state :symbol) (path :string) (generation :integer) (active :integer)
           (message :string))
  (:line state path generation active message)
  (list (project-status *wm*)))
