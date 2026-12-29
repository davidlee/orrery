;;;; Style values: rings, styles, colours, gap-shares, reserved-width,
;;;; style-with. See design § Style.

(in-package #:orrery/tests)

(def-suite* style :in :unit)

;;; defaults

(test make-ring-defaults
  (let ((ring (make-ring)))
    (is (ring-p ring))
    (is (eql 0 (ring-width ring)))
    (is (eql 0 (ring-focused ring)))
    (is (eql 0 (ring-unfocused ring)))
    (is (eq t (ring-reserved-p ring)))))

(test make-ring-stores-what-it-is-given
  (let ((ring (make-ring :width 3 :focused #xd79921ff :unfocused "#112233"
                         :reserved-p nil)))
    (is (eql 3 (ring-width ring)))
    (is (eql #xd79921ff (ring-focused ring)))
    (is (eql #x112233ff (ring-unfocused ring)))
    (is (null (ring-reserved-p ring)))))

(test the-zero-style-has-every-slot-at-its-default
  ;; (make-style) is the zero style
  (let ((style (make-style)))
    (is (style-p style))
    (is (eql 0 (style-inner-gap style)))
    (is (equal '(0 0 0 0) (style-padding style)))
    (is (null (style-rings style)))
    (is (eql 0 (style-bar-height style)))
    (is (null (style-title-bars style)))
    (is (null (style-dialog-title-bars style)))
    (is (null (style-bar-focused style)))
    (is (null (style-bar-active style)))
    (is (null (style-bar-inactive style)))
    (is (null (style-bar-minimised style)))
    (is (eql 0 (style-bar-border style)))
    (is (null (style-tab-focused style)))
    (is (null (style-tab-active style)))
    (is (null (style-tab-inactive style)))
    (is (null (style-font-family style)))
    (is (eql 0 (style-font-size style)))
    (is (eql 0 (style-selection-width style)))
    (is (eql 0 (style-selection-colour style)))
    (is (eql 0 (style-split-width style)))
    (is (eql 0 (style-split-colour style)))
    (is (equal '(16 16) (style-float-offset style)))
    (is (eql 32 (style-float-margin style)))
    (is (equal '((3 6) #x00000014) (style-float-shadow style)))
    (is (null (style-classified style)))))

(test make-style-stores-what-it-is-given
  (let* ((ring (make-ring :width 2))
         (style (make-style :inner-gap 8 :padding '(1 -2 3 -4) :rings (list ring)
                            :bar-height 22
                            :tab-focused '(#xff0000ff "#00ff00")
                            :tab-active '("#0000ff80" "#ffffff")
                            :tab-inactive '(0 1)
                            :title-bars t
                            :bar-focused '(#xff0000ff "#00ff00")
                            :bar-active '("#0000ff80" "#ffffff")
                            :bar-inactive '(0 1)
                            :bar-minimised '(2 "#333333")
                            :bar-border "#a1a1a1"
                            :font-family "Some Font" :font-size 13
                            :selection-width 3 :selection-colour "#83a598"
                            :split-width 12 :split-colour "#8ec07c80")))
    (is (eql 8 (style-inner-gap style)))
    (is (equal '(1 -2 3 -4) (style-padding style)))
    (is (equal (list ring) (style-rings style)))
    (is (eql 22 (style-bar-height style)))
    (is (equal '(#xff0000ff #x00ff00ff) (style-tab-focused style)))
    (is (equal '(#x0000ff80 #xffffffff) (style-tab-active style)))
    (is (equal '(0 1) (style-tab-inactive style)))
    (is (eq t (style-title-bars style)))
    (is (equal '(#xff0000ff #x00ff00ff) (style-bar-focused style)))
    (is (equal '(#x0000ff80 #xffffffff) (style-bar-active style)))
    (is (equal '(0 1) (style-bar-inactive style)))
    (is (equal '(2 #x333333ff) (style-bar-minimised style)))
    (is (eql #xa1a1a1ff (style-bar-border style)))
    (is (string= "Some Font" (style-font-family style)))
    (is (eql 13 (style-font-size style)))
    (is (eql 3 (style-selection-width style)))
    (is (eql #x83a598ff (style-selection-colour style)))
    (is (eql 12 (style-split-width style)))
    (is (eql #x8ec07c80 (style-split-colour style))))
  (is (equal '((("state" "blocked") :rises t))
             (style-classified (make-style :classified '(((state "blocked") :rises t)))))))

(test make-style-stores-the-float-values-it-is-given
  (let ((style (make-style :float-offset '(-3 7) :float-margin 0
                           :float-shadow '((2 5 9) "#11223344"))))
    (is (equal '(-3 7) (style-float-offset style)))
    (is (eql 0 (style-float-margin style)))
    (is (equal '((2 5 9) #x11223344) (style-float-shadow style))))
  (is (null (style-float-shadow (make-style :float-shadow nil))))
  (let ((style (float-style)))
    (is (equal '(24 -12) (style-float-offset style)))
    (is (eql 48 (style-float-margin style)))
    (is (equal '((2 5) #x33445566) (style-float-shadow style)))))

(defun documented-style-slots ()
  "The keywords in the first column of the table \"What you can set\" of the user
docs, in order."
  (let* ((lines (uiop:read-file-lines
                 (asdf:system-relative-pathname "orrery" "docs/configuration.md")))
         (section (rest (member "## What you can set" lines :test #'string=)))
         (table (ldiff section (member "## " section :test #'uiop:string-prefix-p))))
    (loop for line in table
          when (uiop:string-prefix-p "| `:" line)
            append (loop for (nil name) on (uiop:split-string
                                            (second (uiop:split-string line :separator "|"))
                                            :separator "`")
                           by #'cddr
                         when name
                           collect (alexandria:make-keyword
                                    (string-upcase (string-left-trim ":" name)))))))

(test the-user-docs-describe-every-style-slot-once
  (let ((documented (documented-style-slots)))
    (is (null (set-difference +style-slots+ documented))
        "slots docs/configuration.md leaves out: ~S"
        (set-difference +style-slots+ documented))
    (is (null (set-difference documented +style-slots+))
        "settings docs/configuration.md describes that no style has: ~S"
        (set-difference documented +style-slots+))
    (is (= (length documented) (length (remove-duplicates documented))))))

;;; colour

(test colour-forms-give-one-integer
  ;; integer, "#rrggbb" (alpha ff) and "#rrggbbaa" are the three forms
  (is (eql #xd79921ff (colour #xd79921ff)))
  (is (eql #xd79921ff (colour "#d79921")))
  (is (eql #xd79921ff (colour "#D79921")))
  (is (eql #xd79921ff (colour "#d79921ff")))
  (is (eql #xd7992180 (colour "#d7992180")))
  (is (eql #xd79921aa (colour "#D79921aA")))
  (is (eql #xd79921aa (colour "#d79921AA"))))

(test colour-integer-bounds-are-inclusive
  (is (eql 0 (colour 0)))
  (is (eql #xFFFFFFFF (colour #xFFFFFFFF)))
  (is (eql #x000000ff (colour "#000000"))))

(test colour-rejects-malformed-designators
  (dolist (bad (list "#d7992" "#d799211" "#d799211ff" "d79921" "d79921ff"
                     "#d7992g" "#d79 21" "#-d7992" "#+d7992" "" "#"
                     -1 (1+ #xFFFFFFFF) nil 'red :red 1.5 1.0d0 1/2
                     '(1 2 3) #\a))
    (let ((designator bad))
      (signals error (colour designator)))))

;;; rings

(test make-ring-rejects-bad-slots
  (let ((negative -1) (fraction 1.5) (word "3") (text "oops") (symbol 'yes)
        (bad-colour "#12"))
    (signals error (make-ring :width negative))
    (signals error (make-ring :width fraction))
    (signals error (make-ring :width word))
    (signals error (make-ring :focused bad-colour))
    (signals error (make-ring :unfocused negative))
    (signals error (make-ring :reserved-p text))
    (signals error (make-ring :reserved-p symbol))
    (signals error (make-ring :reserved-p 1))))

;;; style slot checks

(test make-style-rejects-bad-numbers
  (let ((negative -1) (fraction 1/2) (word "8"))
    (signals error (make-style :inner-gap negative))
    (signals error (make-style :inner-gap fraction))
    (signals error (make-style :inner-gap word))
    (signals error (make-style :bar-height negative))
    (signals error (make-style :bar-height fraction))
    (signals error (make-style :font-size negative))
    (signals error (make-style :font-size word))
    (signals error (make-style :selection-width negative))
    (signals error (make-style :selection-width fraction))
    (signals error (make-style :selection-width word))))

(test make-style-rejects-a-bad-selection-colour
  (let ((short "#12") (negative -1) (symbol 'red) (nothing nil))
    (signals error (make-style :selection-colour short))
    (signals error (make-style :selection-colour negative))
    (signals error (make-style :selection-colour symbol))
    (signals error (make-style :selection-colour nothing))))

(test make-style-rejects-bad-padding
  (let ((three '(1 2 3)) (five '(1 2 3 4 5)) (fraction '(1 2 3 1/2))
        (word '(1 2 3 "4")) (atom 4) (dotted (cons 1 (cons 2 (cons 3 4)))))
    (signals error (make-style :padding three))
    (signals error (make-style :padding five))
    (signals error (make-style :padding fraction))
    (signals error (make-style :padding word))
    (signals error (make-style :padding atom))
    (signals error (make-style :padding dotted))))

(test make-style-allows-negative-padding
  (is (equal '(-5 -5 -5 -5) (style-padding (make-style :padding '(-5 -5 -5 -5))))))

(test make-style-rejects-bad-rings
  (let ((short-form '((1 "#000000" "#ffffff"))) (not-a-list (make-ring))
        (mixed (list (make-ring) 3)) (dotted (cons (make-ring) (make-ring))))
    (signals error (make-style :rings short-form))
    (signals error (make-style :rings not-a-list))
    (signals error (make-style :rings mixed))
    (signals error (make-style :rings dotted))))

(test make-style-rejects-a-reserved-ring-after-an-unreserved-one
  (let ((reserved (make-ring :width 1))
        (unreserved (make-ring :width 1 :reserved-p nil)))
    ;; reserved first, then unreserved, is the legal order
    (is (= 2 (length (style-rings (make-style :rings (list reserved unreserved))))))
    (is (= 2 (length (style-rings (make-style :rings (list unreserved unreserved))))))
    (let ((bad (list unreserved reserved)))
      (signals error (make-style :rings bad)))
    (let ((bad (list reserved unreserved reserved)))
      (signals error (make-style :rings bad)))))

(test make-style-rejects-bad-bar-and-tab-colours
  ;; one constructor path for both palettes: a bar pair is checked like a tab's
  (dolist (slot '(:tab-focused :tab-active :tab-inactive
                  :bar-focused :bar-active :bar-inactive :bar-minimised))
    (let ((one '("#000000")) (three '("#000000" "#111111" "#222222"))
          (bad-colour '("#000000" "#12")) (atom "#000000") (empty '(0 1 . 2)))
      (signals error (make-style slot one))
      (signals error (make-style slot three))
      (signals error (make-style slot bad-colour))
      (signals error (make-style slot atom))
      (signals error (make-style slot empty)))))

(test make-style-rejects-a-non-boolean-title-bars
  (is (eq t (style-title-bars (make-style :title-bars t))))
  (is (null (style-title-bars (make-style :title-bars nil))))
  (dolist (value '(1 0 "t" :yes (t)))
    (signals error (make-style :title-bars value))
    (signals error (make-style :dialog-title-bars value))))

(test make-style-rejects-a-bad-float-offset
  ;; D1: a list of exactly two integers, either sign
  (is (equal '(0 -4) (style-float-offset (make-style :float-offset '(0 -4)))))
  (let ((short '(1)) (long '(1 2 3)) (fraction '(1 2.5)) (atom 5)
        (nothing nil) (dotted '(1 . 2)))
    (signals error (make-style :float-offset short))
    (signals error (make-style :float-offset long))
    (signals error (make-style :float-offset fraction))
    (signals error (make-style :float-offset atom))
    (signals error (make-style :float-offset nothing))
    (signals error (make-style :float-offset dotted))))

(test make-style-rejects-a-bad-float-margin
  ;; D2: a non-negative integer, as every count
  (is (eql 0 (style-float-margin (make-style :float-margin 0))))
  (let ((negative -1) (fraction 1/2) (word "8"))
    (signals error (make-style :float-margin negative))
    (signals error (make-style :float-margin fraction))
    (signals error (make-style :float-margin word))))

(test make-style-rejects-a-bad-float-shadow
  ;; D3: nil, or (offsets colour): offsets a non-empty list of positive
  ;; integers, colour a colour designator
  (is (equal '((1) #x000000ff)
             (style-float-shadow (make-style :float-shadow '((1) "#000000")))))
  (let ((zero '((0) 1)) (negative '((3 -1) 1)) (fraction '((3/2) 1))
        (word '(("3") 1)) (no-offsets '(() 1)) (bad-colour '((3) "#12"))
        (negative-colour '((3) -1)) (no-colour '((3))) (extra '((3) 1 2))
        (atom 5) (flat '(3 1)) (dotted '((3 . 4) 1)))
    (signals error (make-style :float-shadow zero))
    (signals error (make-style :float-shadow negative))
    (signals error (make-style :float-shadow fraction))
    (signals error (make-style :float-shadow word))
    (signals error (make-style :float-shadow no-offsets))
    (signals error (make-style :float-shadow bad-colour))
    (signals error (make-style :float-shadow negative-colour))
    (signals error (make-style :float-shadow no-colour))
    (signals error (make-style :float-shadow extra))
    (signals error (make-style :float-shadow atom))
    (signals error (make-style :float-shadow flat))
    (signals error (make-style :float-shadow dotted))))

(test make-style-copies-the-float-lists-it-is-given
  (let* ((offset (list 1 2))
         (offsets (list 3 6))
         (style (make-style :float-offset offset
                            :float-shadow (list offsets 1))))
    (setf (first offset) 99
          (first offsets) 99)
    (is (equal '(1 2) (style-float-offset style)))
    (is (equal '((3 6) 1) (style-float-shadow style)))))

(test a-styles-strip-centring-is-off-by-default-checked-and-kept-by-style-with
  (let ((zero (make-style)))
    (is (eq :never (style-strip-centre zero)))
    (is (null (style-strip-centre-fitting zero))))
  (let ((style (style-with (make-style) :strip-centre :on-overflow
                                        :strip-centre-fitting t)))
    (is (eq :on-overflow (style-strip-centre style)))
    (is (eq t (style-strip-centre-fitting style)))
    (is (eq :on-overflow (style-strip-centre (style-with style :inner-gap 2))))
    (is (eq t (style-strip-centre-fitting (style-with style :inner-gap 2)))))
  (dolist (centre '(:always :never))
    (is (eq centre (style-strip-centre (make-style :strip-centre centre)))))
  (signals error (make-style :strip-centre :middle))
  (signals error (make-style :strip-centre nil))
  (signals error (make-style :strip-centre-fitting 1)))

(test make-style-rejects-bad-font-family
  (let ((symbol 'monospace) (number 12) (list '("Mono")))
    (signals error (make-style :font-family symbol))
    (signals error (make-style :font-family number))
    (signals error (make-style :font-family list))))

;;; ring order and derived values

(test gap-shares-split-the-gap-in-two
  ;; the first share is the floor, the second the ceiling
  (is (equal '(4 4) (multiple-value-list (gap-shares (make-style :inner-gap 8)))))
  (is (equal '(2 3) (multiple-value-list (gap-shares (make-style :inner-gap 5)))))
  (is (equal '(0 1) (multiple-value-list (gap-shares (make-style :inner-gap 1)))))
  (is (equal '(0 0) (multiple-value-list (gap-shares (make-style :inner-gap 0)))))
  (is (equal '(0 0) (multiple-value-list (gap-shares (make-style))))))

(test reserved-width-sums-the-reserved-rings
  (is (eql 0 (reserved-width (make-style))))
  (is (eql 3 (reserved-width (make-style :rings (list (make-ring :width 1)
                                                       (make-ring :width 2)))))))

(test reserved-width-ignores-unreserved-rings
  (is (eql 1 (reserved-width
              (make-style :rings (list (make-ring :width 1)
                                       (make-ring :width 5 :reserved-p nil))))))
  (is (eql 0 (reserved-width
              (make-style :rings (list (make-ring :width 5 :reserved-p nil)))))))

;;; style-with

(test a-container-border-is-a-width-in-the-inner-borders-colours
  (flet ((width (value &optional (inner-border '(:width 1)))
           (let ((line (orrery.model::container-line
                        (make-style :container-border value :inner-border inner-border))))
             (if line (ring-width line) 0))))
    (is (= 0 (width nil)))
    (is (= 1 (width t)))
    (is (= 3 (width 3)))
    (is (= 0 (width 3 nil)) "none without an inner border to colour it"))
  (signals error (make-style :container-border "#123456")))

(test bar-border-survives-style-with-and-rejects-an-invalid-colour
  (let* ((style (make-style :bar-border "#123456"))
         (copy (style-with style :inner-gap 7)))
    (is (eql #x123456ff (style-bar-border style)))
    (is (eql #x123456ff (style-bar-border copy)))
    (signals error (make-style :bar-border "#bad"))
    (signals error (style-with style :bar-border "#bad"))))

(test style-with-no-changes-is-an-equal-style
  (let* ((style (test-style :inner-gap 3 :padding '(1 2 3 4)
                            :rings '((2 "#000000" "#ffffff")
                                     (1 0 0 nil))
                            :bar-height 20 :font-family "F" :font-size 9
                            :tab-focused '(1 2)))
         (same (style-with style)))
    (is (style-p same))
    (is (eql 3 (style-inner-gap same)))
    (is (equal '(1 2 3 4) (style-padding same)))
    (is (= 2 (length (style-rings same))))
    (is (eql 20 (style-bar-height same)))
    (is (equal '(1 2) (style-tab-focused same)))
    (is (string= "F" (style-font-family same)))
    (is (eql 9 (style-font-size same)))))

(test style-with-changes-each-slot-and-keeps-the-rest
  (let* ((base (test-style :inner-gap 3 :padding '(1 2 3 4)
                           :rings '((2 "#000000" "#ffffff"))
                           :bar-height 20 :font-family "F" :font-size 9
                           :tab-focused '(1 2) :tab-active '(3 4)
                           :tab-inactive '(5 6)
                           :bar-focused '(19 20) :bar-active '(21 22)
                           :bar-inactive '(23 24) :bar-minimised '(25 26)))
         (ring (make-ring :width 7 :unfocused "#d79921")))
    (flet ((same-but (slot style)
             ;; every slot but SLOT, as in BASE
             (dolist (other '(:inner-gap :padding :bar-height :font-family
                              :font-size :tab-focused :tab-active
                              :tab-inactive :title-bars :bar-focused
                              :bar-active :bar-inactive :bar-minimised))
               (unless (eq other slot)
                 (is (equal (slot-of base other) (slot-of style other))
                     "~S changed with ~S" other slot)))
             (unless (eq slot :rings)
               (is (equal (style-rings base) (style-rings style))
                   "rings changed with ~S" slot))))
      (let ((new (style-with base :inner-gap 9)))
        (is (eql 9 (style-inner-gap new)))
        (same-but :inner-gap new))
      (let ((new (style-with base :padding '(-1 -2 -3 -4))))
        (is (equal '(-1 -2 -3 -4) (style-padding new)))
        (same-but :padding new))
      (let ((new (style-with base :rings (list ring))))
        (is (equal (list ring) (style-rings new)))
        (same-but :rings new))
      (let ((new (style-with base :bar-height 30)))
        (is (eql 30 (style-bar-height new)))
        (same-but :bar-height new))
      (let ((new (style-with base :tab-focused '("#010203" "#040506"))))
        (is (equal '(#x010203ff #x040506ff) (style-tab-focused new)))
        (same-but :tab-focused new))
      (let ((new (style-with base :tab-active '(7 8))))
        (is (equal '(7 8) (style-tab-active new)))
        (same-but :tab-active new))
      (let ((new (style-with base :bar-focused '(13 14))))
        (is (equal '(13 14) (style-bar-focused new)))
        (same-but :bar-focused new))
      (let ((new (style-with base :bar-active nil)))
        (is (null (style-bar-active new)))
        (same-but :bar-active new))
      (let ((new (style-with base :bar-inactive '(15 16))))
        (is (equal '(15 16) (style-bar-inactive new)))
        (same-but :bar-inactive new))
      (let ((new (style-with base :bar-minimised '(17 18))))
        (is (equal '(17 18) (style-bar-minimised new)))
        (same-but :bar-minimised new))
      (let ((new (style-with base :title-bars t)))
        (is (eq t (style-title-bars new)))
        (same-but :title-bars new))
      (let ((new (style-with base :tab-inactive nil)))
        (is (null (style-tab-inactive new)))
        (same-but :tab-inactive new))
      (let ((new (style-with base :font-family "Other")))
        (is (string= "Other" (style-font-family new)))
        (same-but :font-family new))
      (let ((new (style-with base :font-size 11)))
        (is (eql 11 (style-font-size new)))
        (same-but :font-size new))
      (let ((new (style-with base :inner-gap 1 :bar-height 2)))
        (is (eql 1 (style-inner-gap new)))
        (is (eql 2 (style-bar-height new)))))))

(defun slot-of (style slot)
  "The value of SLOT, a keyword naming one of STYLE's slots other than :rings."
  (ecase slot
    (:inner-gap (style-inner-gap style))
    (:padding (style-padding style))
    (:bar-height (style-bar-height style))
    (:font-family (style-font-family style))
    (:font-size (style-font-size style))
    (:tab-focused (style-tab-focused style))
    (:tab-active (style-tab-active style))
    (:tab-inactive (style-tab-inactive style))
    (:title-bars (style-title-bars style))
    (:bar-focused (style-bar-focused style))
    (:bar-active (style-bar-active style))
    (:bar-inactive (style-bar-inactive style))
    (:bar-minimised (style-bar-minimised style))))

(test style-with-keeps-and-changes-the-selection-slots
  (let* ((base (make-style :inner-gap 3 :selection-width 2
                           :selection-colour "#112233"))
         (same (style-with base))
         (new-width (style-with base :selection-width 5))
         (new-colour (style-with base :selection-colour "#445566")))
    (is (eql 2 (style-selection-width same)))
    (is (eql #x112233ff (style-selection-colour same)))
    (is (eql 5 (style-selection-width new-width)))
    (is (eql #x112233ff (style-selection-colour new-width)))
    (is (eql 2 (style-selection-width new-colour)))
    (is (eql #x445566ff (style-selection-colour new-colour)))
    (is (eql 3 (style-inner-gap new-colour)))))

(defun float-valued-styles ()
  "Styles whose float-offset, float-margin and float-shadow are each off their
defaults: the float fixture, one with a zero margin and no shadow, and one that
differs from the defaults in the shadow only."
  (list (float-style)
        (test-style :float-offset '(-3 7) :float-margin 0 :float-shadow nil)
        (test-style :float-shadow '((9) #x01020304))))

(test style-with-an-unrelated-slot-keeps-the-float-values
  ;; RV-071 F-9: a style-with that forgets a slot gives it back as its default
  (dolist (style (float-valued-styles))
    (let ((new (style-with style :padding '(1 2 3 4))))
      (is (equal '(1 2 3 4) (style-padding new)) "fixture: the change is made")
      (is (equal (style-float-offset style) (style-float-offset new)))
      (is (eql (style-float-margin style) (style-float-margin new)))
      (is (equal (style-float-shadow style) (style-float-shadow new))))))

(test style-with-changes-each-float-value-and-keeps-the-rest
  (let* ((base (float-style))
         (offset (style-with base :float-offset '(1 2)))
         (margin (style-with base :float-margin 7))
         (shadow (style-with base :float-shadow nil)))
    (is (equal '(1 2) (style-float-offset offset)))
    (is (eql 7 (style-float-margin margin)))
    (is (null (style-float-shadow shadow)))
    (is (equal '(:float-offset) (differing-slots base offset)))
    (is (equal '(:float-margin) (differing-slots base margin)))
    (is (equal '(:float-shadow) (differing-slots base shadow)))))

(test style-with-an-invalid-value-signals-and-changes-nothing
  (let* ((style (make-style :inner-gap 3 :padding '(1 2 3 4)))
         (negative -1) (short '(1 2 3)) (text "x") (bad-colours '("#12" "#34"))
         (unreserved (make-ring :reserved-p nil)) (reserved (make-ring)))
    (dolist (changes (list (list :inner-gap negative)
                           (list :padding short)
                           (list :rings (list unreserved reserved))
                           (list :bar-height negative)
                           (list :tab-focused bad-colours)
                           (list :tab-active bad-colours)
                           (list :tab-inactive bad-colours)
                           (list :font-family 12)
                           (list :font-size text)
                           (list :selection-width negative)
                           (list :selection-colour (first bad-colours))
                           (list :split-width negative)
                           (list :split-colour (first bad-colours))
                           (list :classified (list text))
                           ;; one good change does not rescue a bad one
                           (list :inner-gap 4 :bar-height negative)))
      (let ((result :untouched))
        (signals error (setf result (apply #'style-with style changes)))
        (is (eq :untouched result) "~S returned ~S" changes result)))
    (is (eql 3 (style-inner-gap style)))
    (is (equal '(1 2 3 4) (style-padding style)))))

(test style-with-an-unknown-keyword-signals
  (let ((style (make-style)))
    (signals error (style-with style :no-such-slot 1))
    (signals error (style-with style :inner-gap 1 :no-such-slot 1))))

;;; values do not change

(test style-slots-have-no-writer
  ;; a style and a ring are values: no (setf style-padding) and the like
  (dolist (writer '((setf ring-width) (setf ring-focused) (setf ring-unfocused)
                    (setf ring-reserved-p)
                    (setf style-inner-gap) (setf style-padding)
                    (setf style-rings) (setf style-bar-height)
                    (setf style-tab-focused) (setf style-tab-active)
                    (setf style-tab-inactive) (setf style-font-family)
                    (setf style-font-size) (setf style-selection-width)
                    (setf style-selection-colour)
                    (setf style-split-width) (setf style-split-colour)
                    (setf style-classified)))
    (is-false (fboundp writer) "~S exists" writer)))

(test style-and-ring-have-no-copier
  (is-false (fboundp 'copy-style))
  (is-false (fboundp 'copy-ring)))

(test make-style-copies-the-lists-and-strings-it-is-given
  (let* ((padding (list 1 2 3 4))
         (ring (make-ring :width 1))
         (rings (list ring))
         (tab (list "#000000" "#ffffff"))
         (family (copy-seq "Some Font"))
         (value (copy-seq "blocked"))
         (entry (list (list "state" value) :bar-focused tab))
         (style (make-style :padding padding :rings rings :tab-focused tab
                            :tab-active tab :tab-inactive tab
                            :font-family family :classified (list entry))))
    (setf (first padding) 99
          (first rings) nil
          (first tab) 99
          (char family 0) #\X
          (char value 0) #\X
          (second entry) :rises)
    (is (equal '((("state" "blocked") :bar-focused (#x000000ff #xffffffff)))
               (style-classified style)))
    (is (equal '(1 2 3 4) (style-padding style)))
    (is (equal (list ring) (style-rings style)))
    (is (equal '(#x000000ff #xffffffff) (style-tab-focused style)))
    (is (equal '(#x000000ff #xffffffff) (style-tab-active style)))
    (is (equal '(#x000000ff #xffffffff) (style-tab-inactive style)))
    (is (string= "Some Font" (style-font-family style)))))

(test style-with-copies-the-lists-and-strings-it-is-given
  (let* ((padding (list 1 2 3 4))
         (ring (make-ring :width 1))
         (rings (list ring))
         (tab (list 1 2))
         (family (copy-seq "Some Font"))
         (entry (list (list "state" "blocked") :rises t))
         (style (style-with (make-style) :padding padding :rings rings
                                         :tab-focused tab :font-family family
                                         :classified (list entry))))
    (setf (first padding) 99
          (first rings) nil
          (first tab) 99
          (char family 0) #\X
          (third entry) nil)
    (is (equal '((("state" "blocked") :rises t)) (style-classified style)))
    (is (equal '(1 2 3 4) (style-padding style)))
    (is (equal (list ring) (style-rings style)))
    (is (equal '(1 2) (style-tab-focused style)))
    (is (string= "Some Font" (style-font-family style)))))

(test style-with-leaves-the-old-style-unchanged
  (let* ((old (make-style :inner-gap 3))
         (new (style-with old :inner-gap 5)))
    (is (eql 3 (style-inner-gap old)))
    (is (eql 5 (style-inner-gap new)))
    (is (not (eq old new)))))

;;; test-style (fixtures)

(test test-style-with-no-arguments-is-the-zero-style
  (let ((style (test-style)))
    (is (style-p style))
    (is (null (style-rings style)))
    (is (eql 0 (style-inner-gap style)))
    (is (equal '(0 0 0 0) (style-padding style)))
    (is (eql 0 (reserved-width style)))))

(test test-style-passes-keys-to-make-style
  (let ((style (test-style :inner-gap 6 :font-size 12)))
    (is (eql 6 (style-inner-gap style)))
    (is (eql 12 (style-font-size style)))))

(test test-style-turns-short-ring-forms-into-rings
  ;; (width focused unfocused [reserved-p]); reserved-p defaults to true
  (let* ((style (test-style :rings '((2 "#112233" "#445566")
                                     (1 #xff0000ff 0 nil))))
         (inner (first (style-rings style)))
         (outer (second (style-rings style))))
    (is (ring-p inner))
    (is (eql 2 (ring-width inner)))
    (is (eql #x112233ff (ring-focused inner)))
    (is (eql #x445566ff (ring-unfocused inner)))
    (is (eq t (ring-reserved-p inner)))
    (is (eql 1 (ring-width outer)))
    (is (eql #xff0000ff (ring-focused outer)))
    (is (eql 0 (ring-unfocused outer)))
    (is (null (ring-reserved-p outer)))))

(test test-style-passes-ring-structs-through
  (let* ((ring (make-ring :width 4 :reserved-p nil))
         (style (test-style :rings (list ring))))
    (is (equal (list ring) (style-rings style)))))

;;; The pad dim colour (SL-030 PHASE-06): checked like every chrome colour and
;;; carried by style-with. No test reads the shipped default.

(test pad-dim-colour-is-checked-and-carried-by-make-style-and-style-with
  (let ((bad-colours (list "#12" -1 'red nil))
        (good "#11223344"))
    (dolist (bad bad-colours)
      (signals error (make-style :pad-dim bad)))
    (let* ((base (make-style :inner-gap 3))
           (with (style-with base :pad-dim good))
           (made (make-style :pad-dim good)))
      (dolist (bad bad-colours)
        (signals error (style-with base :pad-dim bad)))
      (is (eql #x11223344 (style-pad-dim made)))
      (is (eql #x11223344 (style-pad-dim with)))
      (is (eql 3 (style-inner-gap with))
          "style-with :pad-dim lost the base's other slots")
      (is (eql #x11223344
               (style-pad-dim (style-with with :inner-gap 7)))
          "an unrelated style-with lost the pad dim colour"))))

;;; The pinned tier's look (IMP-150): :pinned is a plist of changes laid over the
;;; pinned context's style; :title-badge is a string put before every bar label.

(test pinned-changes-are-checked-and-carried-by-make-style-and-style-with
  (let ((changes '(:bar-focused ("#af3a03" "#ffffff") :title-badge "p ")))
    (dolist (bad (list '(:bar-focused "#af3a03")   ; a bad value
                       '(:no-such-key 1)           ; an unknown key
                       '(:bar-focused)             ; not a plist
                       '(:pinned ())               ; nested
                       '(:title-bars t)            ; a context's own setting
                       "#af3a03"))
      (signals error (make-style :pinned bad)))
    (is (equal changes (style-pinned (make-style :pinned changes))))
    (is (equal changes
               (style-pinned (style-with (make-style :pinned changes) :inner-gap 7)))
        "an unrelated style-with lost the pinned changes")))

(test a-shaded-colour-steps-its-lightness-away-and-is-more-saturated
  ;; #996633 is hsl(30, 0.5, 0.4): room to go 0.2 darker, so hsl(30, 0.6,
  ;; 0.2): #523314
  (is (= #x523314ff (orrery.model::shaded #x996633ff)))
  ;; a grey has no saturation to raise; alpha is kept
  (is (= #x4d4d4d80 (orrery.model::shaded #x80808080)))
  ;; saturation stops at full
  (is (= #x940000ff (orrery.model::shaded #xfa0000ff)))
  ;; a dark fill, lightness 0.157, has no room below: 0.2 lighter
  (is (= #x5b5b5bff (orrery.model::shaded #x282828ff))))

(test icon-size-is-nil-or-a-count
  (is (null (style-icon-size (make-style))))
  (is (= 22 (style-icon-size (style-with (make-style) :icon-size 22))))
  (signals error (make-style :icon-size -1)))

(test layout-icons-are-a-plist-of-rule-and-string-or-icon
  (is (null (style-layout-icons (make-style))))
  (is (equal '(tabbed "T" share-h (:grid 2 (:rect 0 0 1 1)))
             (style-layout-icons
              (style-with (make-style)
                          :layout-icons '(tabbed "T"
                                          share-h (:grid 2 (:rect 0 0 1 1)))))))
  (signals error (make-style :layout-icons '(tabbed)))
  (signals error (make-style :layout-icons '(tabbed t)))
  (signals error (make-style :layout-icons '(tabbed (:grid 2 (:rect 0 0 3 3)))))
  (signals error (make-style :layout-icons '("T" tabbed))))

(test title-badge-is-nil-or-a-string
  (is (null (style-title-badge (make-style))))
  (is (equal "p " (style-title-badge (style-with (make-style) :title-badge "p "))))
  (signals error (make-style :title-badge 'pin)))

(test pinned-style-lays-the-pinned-changes-over-a-style
  (let ((style (make-style :inner-gap 3 :bar-focused '(1 2)
                           :pinned '(:bar-focused (5 6) :title-badge "p "))))
    (let ((plain (make-style :inner-gap 3)))
      (is (eq plain (pinned-style plain)) "a style without pinned changes was copied"))
    (let ((pinned (pinned-style style)))
      (is (equal '(5 6) (style-bar-focused pinned)))
      (is (equal "p " (style-title-badge pinned)))
      (is (eql 3 (style-inner-gap pinned)) "an unrelated setting was lost"))))

;;; The classified changes (SL-056): :classified is a list of entries, each a
;;; classification and the colours a matching subject takes.

(defun one-line (value)
  "VALUE as an error message prints it, on one line."
  (let ((*print-pretty* nil))
    (prin1-to-string value)))

(defun style-refusal (&rest keys)
  "The message MAKE-STYLE refuses KEYS with, or NIL when it takes them."
  (handler-case (progn (apply #'make-style keys) nil)
    (error (e)
      (let ((*print-pretty* nil))
        (princ-to-string e)))))

(test classified-entries-are-checked-and-normalised
  (let* ((given (list '((:project "Orrery") :inner-border (:focused "#458588"))
                      '(("State" "working")
                        :rises nil
                        :bar-inactive ("#3c3836" "#b8bb26")
                        :outer-border (:unfocused "#000000" :focused 7)
                        :rings (nil (:unfocused "#000000"))
                        :float-shadow "#00000080")
                      ;; an unregistered classifier, and a classification again
                      '((no-such-classifier "x") :tab-focused (1 2))
                      '((state "working") :rises t)))
         (before (one-line given))
         (expected '((("project" "Orrery") :inner-border (:focused #x458588ff))
                     (("state" "working")
                      :rises nil
                      :bar-inactive (#x3c3836ff #xb8bb26ff)
                      :outer-border (:unfocused #x000000ff :focused 7)
                      :rings (nil (:unfocused #x000000ff))
                      :float-shadow #x00000080)
                     (("no-such-classifier" "x") :tab-focused (1 2))
                     (("state" "working") :rises t)))
         (style (make-style :classified given)))
    (is (equal expected (style-classified style)))
    (is (equal before (one-line given)) "the caller's list was changed")
    (is (equal expected (style-classified (style-with style :inner-gap 7))))
    (is (equal expected (style-classified (style-with (make-style)
                                                      :classified (style-classified style))))))
  (dolist (pair '(:bar-focused :bar-active :bar-inactive :bar-minimised
                  :tab-focused :tab-active :tab-inactive))
    (is (null (style-refusal :classified `(((a "b") ,pair (1 2)))))
        "~S was refused" pair)))

(test classified-refuses-what-is-not-a-window-colour
  (let ((good '((state "working") :bar-focused (1 2))))
    (dolist (bad (list* "not-an-entry" 3 '() '(state "a") '((state) :rises t)
                        '((state "a" "b")) '((state . "a")) '((state "a") . 3)
                        '((state "a") :rises t . 3) '((state "a") :rises)
                        ;; names and values
                        '(("sta te" "a")) '((3 "a")) '((#\a "a")) '(("" "a"))
                        '((state "")) '((state 3)) '((state working))
                        (mapcar (lambda (changes) (cons '(state "a") changes))
                                '(;; sizes, and what is not a window's own
                                  (:inner-gap 3) (:bar-height 3) (:container-border 1)
                                  (:bar-border 1) (:embed-border (:focused 1))
                                  (:inner-border (:width 2)) (:outer-border (:reserved-p t))
                                  (:rings ((:width 1))) (:float-shadow ((2 4) 1))
                                  (:pinned ()) (:classified ()) (:no-such-key 1)
                                  ;; a pair takes nothing away
                                  (:bar-focused nil)
                                  ;; a key given twice
                                  (:bar-focused (1 2) :bar-focused (3 4))
                                  (:inner-border (:focused 1 :focused 2))
                                  (:rings ((:unfocused 1 :unfocused 2)))
                                  ;; ill-typed
                                  (:bar-focused (1)) (:tab-active "#000000")
                                  (:tab-inactive (1 "#12")) (:inner-border "#000000")
                                  (:inner-border (:focused "#12")) (:inner-border (:focused nil))
                                  (:inner-border (:focused . 1)) (:outer-border (:focused 1 . 2))
                                  (:rings 3) (:rings (3)) (:rings (nil . 3))
                                  (:float-shadow nil) (:rises 1)))))
      (let ((message (style-refusal :classified (list good bad))))
        (is (and message
                 (search ":CLASSIFIED" message)
                 (search (one-line bad) message)
                 (not (search (one-line good) message)))
            "~S gave ~S" bad message))))
  (dolist (bad (list "entries" 3 (cons '((state "a")) 3)))
    (let ((message (style-refusal :classified bad)))
      (is (and message
               (search ":CLASSIFIED" message)
               (search (one-line bad) message))
          "~S gave ~S" bad message))))

(test pinned-refuses-classified
  (let ((message (style-refusal :pinned '(:classified (((state "a") :rises t))))))
    (is (and message (search ":PINNED" message) (search ":CLASSIFIED" message))
        "got ~S" message)))

(test classified-changes-merge-leaf-by-leaf
  (let* ((earlier '(:rises t :bar-focused (1 2) :tab-active (3 4)
                    :inner-border (:focused 10) :outer-border (:focused 11 :unfocused 12)
                    :rings ((:focused 20) (:focused 21)) :float-shadow 30))
         (later '(:bar-focused (5 6) :rises nil
                  :inner-border (:unfocused 13) :outer-border (:focused 14)
                  :rings (nil (:unfocused 22) (:focused 23))))
         (before (one-line (list earlier later)))
         (merged (orrery.model::merged-classified-changes (list earlier later))))
    (flet ((leaf (&rest path)
             (reduce (lambda (value step)
                       (if (integerp step) (nth step value) (getf value step)))
                     path :initial-value merged)))
      (is (equal '(5 6) (leaf :bar-focused)) "a later pair replaces a pair whole")
      (is (equal '(3 4) (leaf :tab-active)))
      (is (eql 10 (leaf :inner-border :focused)))
      (is (eql 13 (leaf :inner-border :unfocused)))
      (is (eql 14 (leaf :outer-border :focused)))
      (is (eql 12 (leaf :outer-border :unfocused)))
      (is (eql 20 (leaf :rings 0 :focused)) "a NIL position leaves the ring")
      (is (eql 21 (leaf :rings 1 :focused)))
      (is (eql 22 (leaf :rings 1 :unfocused)))
      (is (eql 23 (leaf :rings 2 :focused)))
      (is (eql 30 (leaf :float-shadow)))
      (is (eq :absent (getf merged :rises :absent))))
    (is (equal before (one-line (list earlier later))) "an entry was changed"))
  (is (eql 2 (getf (orrery.model::merged-classified-changes
                    '((:float-shadow 1) (:float-shadow 2)))
                   :float-shadow)))
  (is (null (orrery.model::merged-classified-changes '()))))

(defun classified-over (style changes)
  "STYLE with the merged classified CHANGES laid over it."
  (apply #'style-with style (orrery.model::classified-settings changes style)))

(defun ring-values (ring)
  (list (ring-width ring) (ring-focused ring) (ring-unfocused ring) (ring-reserved-p ring)))

(test classified-changes-inherit-sizes
  (let* ((style (make-style :inner-border '(:width 2 :focused 1 :unfocused 2)
                            :outer-border '(:width 3 :focused 3 :unfocused 4 :reserved-p nil)
                            :rings (list (make-ring :width 4 :focused 5 :unfocused 6)
                                         (make-ring :width 5 :focused 7 :unfocused 8
                                                    :reserved-p nil))
                            :float-shadow '((2 5) 9)))
         (new (classified-over style '(:bar-inactive (40 41)
                                       :inner-border (:focused 10)
                                       :outer-border (:unfocused 11)
                                       :rings (nil (:focused 12) (:focused 13))
                                       :float-shadow 14))))
    (is (equal '(40 41) (style-bar-inactive new)))
    (is (equal '(2 10 2 t) (ring-values (style-inner-border new))))
    (is (equal '(3 3 11 nil) (ring-values (style-outer-border new))))
    (is (equal '((4 5 6 t) (5 12 8 nil)) (mapcar #'ring-values (style-rings new))))
    (is (equal '((2 5) 14) (style-float-shadow new)))
    (is (null (orrery.model::classified-settings '(:rings (nil nil (:focused 1))) style))
        "colours past the last ring set nothing"))
  (let ((bare (make-style :float-shadow nil)))
    (is (null (orrery.model::classified-settings
               '(:inner-border (:focused 1) :outer-border (:focused 1)
                 :rings ((:focused 1)) :float-shadow 1)
               bare)))
    (is (equal '(1 2) (style-bar-focused (classified-over bare '(:bar-focused (1 2))))))))
