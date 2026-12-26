;; Packages for building the blog, for example: guix shell -m manifest.scm -- just serve
;;
;; They are also the content of the container image that is used on GitHub and on
;; systems without Guix. Run `just image` after changing them.

(specifications->manifest
  (list "bash-minimal" "coreutils" "haunt@0.4.0" "guile@3.0" "emacs-minimal"
        "python" "python-pygments" "just"))
