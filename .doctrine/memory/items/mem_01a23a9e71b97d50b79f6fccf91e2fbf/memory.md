`(directory (uiop:subpathname root "**/*.xml"))` returns NIL: subpathname
parses the Unix namestring literally, so `**` is not `:wild-inferiors`.

Use:

    (directory (merge-pathnames (make-pathname :directory '(:relative :wild-inferiors)
                                               :name :wild :type "xml")
                                root)
               :resolve-symlinks nil)

`:resolve-symlinks nil` matters under Nix symlink farms (see
mem.fact.lisp.nix-directory-truenames). Seen in SL-001 `interface-index`.
