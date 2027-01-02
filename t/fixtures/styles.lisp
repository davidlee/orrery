;;;; Style fixtures, from the zero style to the tab-bar style.

(in-package #:orrery/tests)

(defun test-style (&rest keys &key rings &allow-other-keys)
  "A style built with MAKE-STYLE from KEYS; with none, the zero style, which
casts no float shadow unless KEYS give :float-shadow. Each element of RINGS
is a ring, or a short form (width focused unfocused [reserved-p]) for
MAKE-RING, where reserved-p defaults to true."
  (apply #'make-style
         :rings (mapcar (lambda (ring)
                          (if (listp ring)
                              (destructuring-bind (width focused unfocused
                                                   &optional (reserved-p t))
                                  ring
                                (make-ring :width width :focused focused
                                           :unfocused unfocused
                                           :reserved-p reserved-p))
                              ring))
                        rings)
         (append keys '(:float-shadow nil))))

(defun ringed-style (&key (inner-gap 0))
  "A style with an inner ring of 1 and an outer ring of 2, both reserved
\(R = 3), and INNER-GAP."
  (test-style :inner-gap inner-gap :rings '((1 0 0) (2 0 0))))

(defun barred-style (&rest keys)
  "The tab-bar test style; KEYS override its slots (test-style keywords). The
bar pairs are deliberately not the tab pairs, so a bar that took the wrong
palette reads as a failure."
  (apply #'test-style
         (append keys
                 (list :inner-gap 10
                       :rings '((1 #xa1a1a1ff #x111111ff)
                                (2 #xa2a2a2ff #x222222ff))
                       :bar-height 20
                       :tab-focused '(#xfa0000ff #xfb0000ff)
                       :tab-active '(#x00a000ff #x00b000ff)
                       :tab-inactive '(#x0000a0ff #x0000b0ff)
                       :bar-focused '(#xf10000ff #xf20000ff)
                       :bar-active '(#x00f100ff #x00f200ff)
                       :bar-inactive '(#x0000f1ff #x0000f2ff)
                       :font-family "Sans" :font-size 10))))

(defun parted-style (&rest keys)
  "BARRED-STYLE with an opaque bar border, #x888888ff, so a bar parts its tabs
with a 1px line in it; KEYS override its slots."
  (apply #'barred-style :bar-border #x888888ff keys))

(defparameter *outline-colour* #x83a598ff)

(defun outline-style (&optional (width 3))
  "A style with the selection WIDTH and *OUTLINE-COLOUR*, and nothing else."
  (test-style :selection-width width :selection-colour *outline-colour*))

(defparameter *test-font* "Hasklug Nerd Font Propo"
  "The pinned font family, spelt out so no test reads the style.")

(defun chrome-test-style ()
  "The test's own style: gaps, one reserved ring, and tab bars with distinct
colours for focused, active and inactive tabs and the pinned font, so a tab
switch redraws a bar, and a selection outline of its own width and colour. It shares only the bar height with BARRED-STYLE
(t/fixtures/styles.lisp), so it is kept separate."
  (test-style :inner-gap 8
              :rings '((2 #xFF0000FF #x00FF00FF))
              :bar-height 20
              :tab-focused '(#x0000FFFF #xFFFFFFFF)
              :tab-active '(#x404040FF #xFFFFFFFF)
              :tab-inactive '(#x202020FF #x808080FF)
              :bar-focused '(#x111111FF #xEEEEEEFF)
              :bar-active '(#x222222FF #xDDDDDDFF)
              :bar-inactive '(#x333333FF #xCCCCCCFF)
              :font-family *test-font*
              :font-size 12
              :selection-width 2
              :selection-colour #xFF00FFFF))

(defun padded-style ()
  "A style whose padding (one value per side), inner gap and reserved ring are
all non-zero, so a rect laid out without any one of them differs."
  (test-style :padding '(3 5 7 9) :inner-gap 10 :rings '((2 #xff0000ff #x00ff00ff))))

(defun float-style ()
  "A style with float-offset, float-margin and float-shadow all off their
defaults, and a gap, padding and one reserved ring, so a float placed under it
differs from one placed without any of them."
  (test-style :float-offset '(24 -12) :float-margin 48
              :float-shadow '((2 5) #x33445566)
              :padding '(4 6 8 10) :inner-gap 8
              :rings '((2 #xff0000ff #x00ff00ff))))

(defun bare-float-style (&rest keys)
  "A style whose only non-zero values are the float's: an offset of (16 16) and a
margin of 32. No padding, gap or ring, so a tile and its placement are one rect.
KEYS (test-style keywords) override or add to them."
  (apply #'test-style (append keys '(:float-offset (16 16) :float-margin 32))))

(defun worked-float-style (&rest keys)
  "The style of the floating worked example: padding 4 on every side, no gap, which a
float would not have, one reserved ring of 7 (so a tile is inset by 7 on every side) and
a float-margin of 32; KEYS (test-style keywords) override it."
  (apply #'test-style
         (append keys (list :padding '(4 4 4 4) :rings '((7 0 0))
                            :float-margin 32))))

(defun flat-barred-style (&rest keys)
  "BARRED-STYLE without a gap share or reserved ring, so a bar spans its tile.
For tests about a bar's own drawing rather than the inset box it shares with
its client; KEYS override its slots."
  (apply #'barred-style :inner-gap 0 :rings '() keys))

(defun flat-parted-style (&rest keys)
  "PARTED-STYLE without a gap share or reserved ring; see FLAT-BARRED-STYLE."
  (apply #'parted-style :inner-gap 0 :rings '() keys))

(defun classified-style (entries &rest keys)
  "A style with title bars, both borders, two rings, a shadow, a gap, a nested
gap and ENTRIES as its :classified; KEYS override its slots. No colour is one an
entry of these tests gives."
  (apply #'barred-style
         (append keys
                 (list :classified entries
                       :title-bars t
                       :inner-gap 10 :nested-gap 4 :padding '(1 2 3 4)
                       :inner-border (make-ring :width 3 :focused 11 :unfocused 12)
                       :outer-border (make-ring :width 4 :focused 13 :unfocused 14)
                       :float-shadow '((3 6) 15)
                       :bar-minimised '(16 17) :bar-border 18
                       :selection-width 2 :selection-colour 19
                       :split-width 3 :split-colour 20
                       :pad-dim 21 :float-offset '(24 -12) :float-margin 48
                       :container-border 2 :strip-centre :always
                       :title-badge "*" :icon-size 12))))

(defparameter *embed-focused* #x112233ff)
(defparameter *embed-unfocused* #x445566ff)

(defun embed-frame (width)
  "An :embed-border WIDTH wide, in the colours above."
  (list :width width :focused *embed-focused* :unfocused *embed-unfocused*))

(defparameter *inner-focused* #xff0000ff)

(defparameter *inner-unfocused* #x00ff00ff)

(defparameter *seam-border* #xa89984ff)

(defun inner-border (width)
  "An inner border WIDTH wide, in the colours above."
  (list :width width :focused *inner-focused* :unfocused *inner-unfocused*))

(defun bordered-style (&rest keys)
  "BARRED-STYLE with a bar border and an inner border, no gap and no rings, and
KEYS."
  (apply #'barred-style
         (append keys
                 (list :inner-gap 0 :rings '() :bar-border *seam-border*
                       :inner-border (inner-border 1)))))
