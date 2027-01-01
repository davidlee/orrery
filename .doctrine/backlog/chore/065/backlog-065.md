# CHR-065: More helpers are shared between test files outside t/fixtures (STD-003)

STD-003: no test file defines a helper that another test file uses. SL-058's audit (RV-329, F-16) moved the fifteen that the display
tests use. Others are left, for example `host-wm`, `home-cell`, `float-tree-wm`, `select-group` and `command-wm`. Find them by
script: each `defun`, `defmacro` and `defparameter` of a `t/*.lisp` file that another such file names. Near CHR-031 (a check
for names defined twice), which could report these too.
