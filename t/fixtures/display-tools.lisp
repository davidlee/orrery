;;;; The outside programs a test points at its own river's display (wlr-randr,
;;;; grim, wtype), and the pictures grim takes.

(in-package #:orrery/tests)

(defvar *inherited-display* (uiop:getenv "WAYLAND_DISPLAY")
  "The WAYLAND_DISPLAY the image started with: the user's session, which no
test's program may touch.")

(defun display-socket (display)
  "The path of the socket DISPLAY, a name or a path, connects to."
  (if (uiop:string-prefix-p "/" display)
      display
      (format nil "~A/~A" (uiop:getenv "XDG_RUNTIME_DIR") display)))

(defun tool-command (display &rest command)
  "The command line that runs COMMAND on DISPLAY. An error when DISPLAY is NIL,
empty or the inherited one."
  (when (or (null display) (string= display ""))
    (error "~S would run on no display." command))
  (when (and (plusp (length *inherited-display*))
             (string= (display-socket display) (display-socket *inherited-display*)))
    (error "~S would run on the inherited display ~A." command display))
  (list* "env" (format nil "WAYLAND_DISPLAY=~A" display) command))

(defun run-tool (display &rest command)
  "Run COMMAND on DISPLAY (TOOL-COMMAND) and answer what it printed, one
character a byte. An error when it fails."
  (multiple-value-bind (output errors status)
      (uiop:run-program (apply #'tool-command display command)
                        :output :string :error-output :string
                        :external-format :latin-1 :ignore-error-status t)
    (unless (zerop status)
      (error "~S failed on ~A (status ~D): ~A" command display status errors))
    output))

(defun wlr-randr (display &rest arguments)
  "Run wlr-randr with ARGUMENTS on DISPLAY, once every output it lists there has
been seen to be a headless one."
  (dolist (line (uiop:split-string (run-tool display "wlr-randr")
                                   :separator '(#\Newline)))
    (unless (or (string= line "")
                (char= (char line 0) #\Space)
                (uiop:string-prefix-p "HEADLESS-" line))
      (error "~A has an output that is not headless: ~A" display line)))
  (apply #'run-tool display "wlr-randr" arguments))

;;; Pictures

(defun read-ppm (text)
  "(values width height start) of the binary PPM TEXT, one character a byte,
with three bytes a pixel from START on, as grim writes it."
  (let* ((magic-end (position #\Newline text))
         (size-end (position #\Newline text :start (1+ magic-end)))
         (depth-end (position #\Newline text :start (1+ size-end))))
    (unless (and (string= "P6" (subseq text 0 magic-end))
                 (string= "255" (subseq text (1+ size-end) depth-end)))
      (error "Not a PPM of one byte a channel."))
    (destructuring-bind (width height)
        (mapcar #'parse-integer
                (uiop:split-string (subseq text (1+ magic-end) size-end)))
      (values width height (1+ depth-end)))))

(defun colour-count (picture colour &key (from 0) to)
  "How many pixels of PICTURE, a PPM's text, are COLOUR, (red green blue), in
the columns from FROM up to TO, by default all of them."
  (multiple-value-bind (width height start) (read-ppm picture)
    (loop with bytes = (map 'string #'code-char colour)
          for row below height
          sum (loop for column from from below (or to width)
                    for at = (+ start (* 3 (+ column (* row width))))
                    count (string= bytes picture :start2 at :end2 (+ at 3))))))

(defun capture (display)
  "A picture of all the outputs of the river on DISPLAY, as they are laid out."
  (run-tool display "grim" "-t" "ppm" "-"))
