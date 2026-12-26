;; Site definition for Haunt. `just build` exports posts/*.org and pages/*.org to
;; HTML in _build first and then builds the site into _build/site.

(use-modules (blog feeds)
             (blog posts)
             (blog theme)
             (haunt artifact)
             (haunt builder assets)
             (haunt html)
             (haunt post)
             (haunt reader)
             (haunt site)
             (ice-9 match)
             (srfi srfi-1))

(define %posts-per-page 10)

(register-blog-metadata!)

(define (split-into-pages posts)
  "Return POSTS as a list of lists with up to %POSTS-PER-PAGE posts each."
  (if (<= (length posts) %posts-per-page)
      (list posts)
      (call-with-values (lambda () (split-at posts %posts-per-page))
        (lambda (page rest)
          (cons page (split-into-pages rest))))))

(define (html-pages site posts)
  "Return (URL . SXML) pairs for all pages except the posts."
  (define home-pages (split-into-pages posts))
  (define total (length home-pages))
  (append
   (map (lambda (n posts-on-page)
          (cons (home-page-url n)
                (home-page site posts posts-on-page n total)))
        (iota total 1) home-pages)
   (map (lambda (source)
          (let ((url (string-append "/" (post-name source) "/")))
            (cons url (text-page site posts source url))))
        (read-posts "_build/pages" (site-file-filter site) (site-readers site)))
   (list (cons "/categories/" (categories-page site posts))
         (cons "/tags/" (tags-page site posts))
         (cons "/archives/" (archives-page site posts)))
   (map (match-lambda
          ((category . listed)
           (cons (category-url category) (category-page site posts category listed))))
        (posts-by-category posts))
   (map (match-lambda
          ((tag . listed)
           (cons (tag-url tag) (tag-page site posts tag listed))))
        (posts-by-tag posts))))

(define (blog-builder site unsorted-posts)
  (define posts (posts/reverse-chronological unsorted-posts))
  (define pages (html-pages site posts))
  (define (html-artifact url sxml)
    (serialized-artifact (string-append url "index.html") sxml sxml->html))
  (define (text-artifact file-name write)
    (serialized-artifact file-name #f (lambda (_ port) (write port))))
  (append
   (map (lambda (post)
          (html-artifact (post-url post) (post-page site posts post)))
        posts)
   (map (match-lambda ((url . sxml) (html-artifact url sxml))) pages)
   (list
    (verbatim-artifact "assets/sw.min.js" "/sw.min.js")
    (serialized-artifact "/404.html" (not-found-page site posts) sxml->html)
    (text-artifact "/feed.xml" (lambda (port) (atom-feed site posts port)))
    (text-artifact "/sitemap.xml"
                   (lambda (port) (sitemap site posts (map car pages) port)))
    (text-artifact "/assets/js/data/search.json"
                   (lambda (port) (search-index posts port)))
    (text-artifact "/robots.txt"
                   (lambda (port)
                     (display "User-agent: *\nAllow: /\n\nSitemap: " port)
                     (display (absolute-url site "/sitemap.xml") port)
                     (newline port))))))

(site #:title "Zie87"
      #:domain "zie87.github.io"
      #:posts-directory "_build/posts"
      #:build-directory "_build/site"
      #:default-metadata '((author . "Tobias Zindl"))
      #:readers (list html-reader)
      #:builders (list blog-builder
                       (static-directory "assets/img")
                       (static-directory "assets/chirpy")))
