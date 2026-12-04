;;;; Keys: parsing, aliases, Shift normalisation, errors and printing.

(in-package #:orrery/tests)

(def-suite* keys :in :unit)

(defun invalid-key-of (designator)
  "The INVALID-KEY condition PARSE-KEY signals for DESIGNATOR, or NIL."
  (handler-case (progn (parse-key designator) nil)
    (invalid-key (condition) condition)))

(defun key-bits (string)
  "The modifier bits of the key STRING names."
  (key-modifiers (parse-key string)))

(test parses-modifiers-and-keysym
  (let ((key (parse-key "Super+Return")))
    (is (key-p key))
    (is (= #xff0d (key-keysym key)))
    (is (= 64 (key-modifiers key))))
  (let ((key (parse-key "Return")))
    (is (= #xff0d (key-keysym key)))
    (is (= 0 (key-modifiers key))))
  (let ((key (parse-key "Ctrl+Alt+Shift+x")))
    (is (= #x78 (key-keysym key)))
    (is (= 13 (key-modifiers key))))
  ;; a repeated modifier is harmless (C-24)
  (is (= 64 (key-bits "Super+Super+Return")))
  (is (= #xff0d (key-keysym (parse-key "Super+Super+Return")))))

(test modifier-names-are-aliases
  ;; concrete bit values first (C-23)
  (is (= 1 (key-bits "Shift+x")))
  (is (= 4 (key-bits "Ctrl+x")))
  (is (= 4 (key-bits "Control+x")))
  (is (= 8 (key-bits "Alt+x")))
  (is (= 8 (key-bits "Mod1+x")))
  (is (= 32 (key-bits "Mod3+x")))
  (is (= 64 (key-bits "Super+x")))
  (is (= 64 (key-bits "Mod4+x")))
  (is (= 128 (key-bits "Mod5+x")))
  ;; aliases
  (is (= (key-bits "Super+x") (key-bits "Mod4+x")))
  (is (= (key-bits "Alt+x") (key-bits "Mod1+x")))
  (is (= (key-bits "Ctrl+x") (key-bits "Control+x")))
  ;; modifier names are case-insensitive, the keysym name is not
  (is (= 64 (key-bits "super+x")))
  (is (= 64 (key-bits "SUPER+x")))
  (is (= 64 (key-bits "MoD4+x")))
  (is (= 68 (key-bits "CoNtRoL+SuPeR+x")))
  (is (= #x78 (key-keysym (parse-key "SUPER+x"))))
  ;; combining aliases does not duplicate bits
  (is (= 64 (key-bits "Super+Mod4+Return")))
  (is (= 4 (key-bits "Ctrl+Control+Return"))))

(test keysym-aliases-are-one-key
  (is (= #xff55 (keysym-from-name "Prior")))
  (is (= #xff55 (keysym-from-name "Page_Up")))
  (is (equalp (parse-key "Prior") (parse-key "Page_Up")))
  (is (equalp (parse-key "Super+Prior") (parse-key "Super+Page_Up")))
  (is (equalp (parse-key "Prior") (make-key #xff55 0)))
  (is (equalp (parse-key "Super+Prior") (make-key #xff55 64))))

(test shift-letter-normalised
  (let ((upper (parse-key "Super+Shift+Q"))
        (lower (parse-key "Super+Shift+q")))
    (is (equalp upper lower))
    (is (= #x71 (key-keysym upper)))
    (is (= #x71 (key-keysym lower)))
    (is (= 65 (key-modifiers upper))))
  ;; without Shift the upper-case keysym survives
  (let ((plain (parse-key "Super+Q")))
    (is (= #x51 (key-keysym plain)))
    (is (= 64 (key-modifiers plain))))
  ;; Shift normalisation only lowers; the bits stay
  (is (= #xff0d (key-keysym (parse-key "Shift+Return"))))
  (is (= 1 (key-bits "Shift+Return")))
  (is (equalp (parse-key "Shift+Q") (make-key #x71 1))))

(test invalid-key-reports-token
  (is (subtypep 'invalid-key 'error))
  (flet ((reports (designator text token reason)
           (let ((condition (invalid-key-of designator)))
             (is (typep condition 'invalid-key))
             (is (equal text (invalid-key-text condition)))
             (is (equal token (invalid-key-token condition)))
             (is (eq reason (invalid-key-reason condition))))))
    (reports "Super+Retrun" "Super+Retrun" "Retrun" :unknown-keysym)
    (reports "Retrun" "Retrun" "Retrun" :unknown-keysym)
    (reports "return" "return" "return" :unknown-keysym)
    (reports "Hyper+x" "Hyper+x" "Hyper" :unknown-modifier)
    (reports "" "" "" :empty-token)
    (reports "Super+" "Super+" "" :empty-token)
    (reports "Super++x" "Super++x" "" :empty-token)
    (reports 42 42 42 :not-a-designator)))

(test key-string-round-trips
  ;; the modifier order is Super, Ctrl, Alt, Shift, Mod3, Mod5 (C-27)
  (let ((all (make-key #x71 (+ 64 4 8 1 32 128))))
    (is (string= "Super+Ctrl+Alt+Shift+Mod3+Mod5+q" (key-string all)))
    (is (equalp all (parse-key (key-string all)))))
  (is (string= "Super+Return" (key-string (make-key #xff0d 64))))
  (is (string= "Ctrl+Shift+q" (key-string (make-key #x71 5))))
  (is (string= "Super+Alt+Mod3+Mod5+q" (key-string (make-key #x71 (+ 64 8 32 128)))))
  (dolist (string '("Return" "Super+Return" "Super+Shift+q" "Ctrl+Alt+Mod5+F1"
                    "Super+exclam" "Super+plus" "Shift+q"))
    (let ((key (parse-key string)))
      (is (equalp key (parse-key (key-string key)))))
    (is (equalp (parse-key string) (parse-key (key-string (parse-key string)))))))

(test parse-key-accepts-a-key
  (let ((key (make-key #xff0d 64)))
    (let ((parsed (parse-key key)))
      (is (key-p parsed))
      (is (= #xff0d (key-keysym parsed)))
      (is (= 64 (key-modifiers parsed)))
      (is (equalp key parsed))))
  (let ((key (parse-key "Super+Shift+Q")))
    (is (equalp key (parse-key key)))
    (is (= #x71 (key-keysym (parse-key key))))))

(test keysym-lookups
  (is (= #xff0d (keysym-from-name "Return")))
  (is (= #x71 (keysym-from-name "q")))
  (is (= #x51 (keysym-from-name "Q")))
  (is (= #xff55 (keysym-from-name "Prior")))
  (is (= #xff55 (keysym-from-name "Page_Up")))
  ;; case-sensitive, and unknown names are NIL
  (is (null (keysym-from-name "return")))
  (is (null (keysym-from-name "Retrun")))
  (is (string= "Return" (keysym-name #xff0d)))
  (is (string= "q" (keysym-name #x71)))
  (is (string= "Q" (keysym-name #x51)))
  (is (= #x71 (keysym-to-lower #x51)))
  (is (= #x71 (keysym-to-lower #x71)))
  (is (= #xff0d (keysym-to-lower #xff0d))))

(test key-prints-readably-tagged
  (is (string= "#<KEY Super+Return>" (prin1-to-string (parse-key "Super+Return"))))
  (is (string= "#<KEY Shift+q>" (prin1-to-string (parse-key "Shift+Q"))))
  (is (string= "#<KEY Ctrl+Alt+q>"
               (prin1-to-string (make-key #x71 (+ 4 8))))))

(test parse-key-accepts-the-arrow-and-page-keys-under-the-keymaps-modifiers
  (loop for (name keysym) in '(("Left" #xff51) ("Up" #xff52) ("Right" #xff53)
                               ("Down" #xff54) ("Prior" #xff55) ("Next" #xff56))
        do (loop for (prefix bits) in '(("Super" 64) ("Super+Shift" 65)
                                        ("Super+Alt" 72) ("Super+Alt+Shift" 73)
                                        ("Super+Ctrl" 68) ("Super+Ctrl+Shift" 69))
                 for key = (parse-key (format nil "~A+~A" prefix name))
                 do (is (= keysym (key-keysym key)) "~A+~A: keysym" prefix name)
                    (is (= bits (key-modifiers key)) "~A+~A: modifiers" prefix name))))

(test super-shift-w-parses-to-the-lower-case-keysym-with-both-modifiers
  (let ((key (parse-key "Super+Shift+w")))
    (is (= #x77 (key-keysym key)))
    (is (= 65 (key-modifiers key)))))
