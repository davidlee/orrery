;;;; Two displays on a real river (SL-058). What only river shows (STD-005): it
;;;; names a wl_output for each of its outputs, that wl_output describes itself,
;;;; and a display switched off is removed and, switched on, announced and
;;;; described again.

(in-package #:orrery/tests)

(def-suite* outputs-headless :in :integration)

(defun identified-outputs ()
  "(connector description) of each output the WM has identified, sorted by
connector."
  (in-wm (sort (loop for output in (wm-outputs *wm*)
                     for identity = (output-identity output)
                     when identity
                       collect (list (display-identity-connector identity)
                                     (display-identity-description identity)))
               #'string< :key #'first)))

(test two-displays-are-identified-and-one-switched-off-and-on-is-identified-again
  (with-headless-river (display :outputs 2)
    (with-orrery (display)
      (is-eventually (= 2 (length (identified-outputs)))
                     "river's two outputs were not both identified")
      (let ((both (identified-outputs)))
        (destructuring-bind ((one one-description) (other other-description)) both
          (is (string/= one other))
          (is-true (and one-description other-description))
          (switch-output display one nil)
          (is-eventually (= 1 (length (in-wm (wm-outputs *wm*))))
                         "the output switched off stayed")
          (switch-output display one t)
          (is-eventually (equal both (identified-outputs))
                         "the output switched on was not identified again"))))))
