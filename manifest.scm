;; Packages for building the blog, for example: guix shell -m manifest.scm -- just serve
;;
;; Untested so far. On systems without Guix, `just setup` builds Haunt from source
;; instead; keep the versions in tools/setup.sh in sync.

(specifications->manifest
  (list "bash-minimal" "coreutils" "haunt@0.4.0" "guile@3.0" "emacs-minimal" "python" "python-pygments" "just"))
