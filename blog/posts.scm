;; Queries over posts: URLs, dates, text and relations between posts.

(define-module (blog posts)
  #:use-module (haunt post)
  #:use-module (ice-9 match)
  #:use-module (ice-9 regex)
  #:use-module (srfi srfi-1)
  #:use-module (srfi srfi-19)
  #:export (register-blog-metadata!
            slugify
            post-name
            post-url
            post-categories
            post-modified
            date-seconds
            sxml->text
            post-excerpt
            post-last-change
            post-snippet
            post-reading-minutes
            post-word-count
            tag-url
            category-url
            tags-by-count
            posts-by-tag
            posts-by-category
            category-tree
            recently-updated
            related-posts
            older-and-newer))

;;; Metadata, as written by tools/org-export.el

(define (parse-date str)
  (string->date str "~Y-~m-~d ~H:~M:~S ~z"))

(define (parse-list str)
  (map string-trim-both (string-split str #\,)))

(define (register-blog-metadata!)
  (register-metadata-parser! 'date parse-date)
  (register-metadata-parser! 'last_modified parse-date)
  (register-metadata-parser! 'categories parse-list))

(define (post-categories post)
  (or (post-ref post 'categories) '()))

(define (date-seconds date)
  "Return DATE as seconds since the Unix epoch."
  (time-second (date->time-utc date)))

(define (post-last-change post)
  "Return the date POST was last modified, or published if it wasn't."
  (or (post-modified post) (post-date post)))

(define (post-modified post)
  "Return the date POST was last modified, or #f if it wasn't."
  (post-ref post 'last_modified))

;;; URLs

(define (slugify str)
  "Return STR as used in tag and category URLs."
  (string-join
   (remove string-null?
           (string-split (string-downcase str)
                         (char-set-complement char-set:letter+digit)))
   "-"))

(define (post-name post)
  "Return the file name of POST without its date prefix and extension."
  (regexp-substitute/global #f "^[0-9]{4}-[0-9]{2}-[0-9]{2}-"
                            (basename (post-file-name post) ".html")
                            'pre 'post))

(define (post-url post)
  (string-append "/posts/" (post-name post) "/"))

(define (tag-url tag)
  (string-append "/tags/" (slugify tag) "/"))

(define (category-url category)
  (string-append "/categories/" (slugify category) "/"))

;;; Text

(define (words str)
  (remove string-null? (string-split str char-set:whitespace)))

(define* (sxml->text sxml #:key line-numbers?)
  "Return the text of SXML with whitespace collapsed and without footnote markers.
The line numbers of code blocks are only included if LINE-NUMBERS? is true."
  (define (collect node result)
    (match node
      ((? string? text) (cons text result))
      (('@ . _) result)
      (('*COMMENT* . _) result)
      (('pre ('@ ('class "lineno")) . numbers)
       (if line-numbers? (fold collect result numbers) result))
      (('sup ('@ . (? (lambda (attributes) (assq 'role attributes)))) . _) result)
      (((? symbol?) . children) (fold collect result children))
      ((? list? nodes) (fold collect result nodes))
      (_ result)))
  (string-join (words (string-concatenate-reverse (collect sxml '()))) " "))

(define (find-element name sxml)
  "Return the first element called NAME in SXML, or #f."
  (match sxml
    (((? symbol? tag) . children)
     (cond ((eq? tag name) sxml)
           ((eq? tag '@) #f)
           (else (any (lambda (child) (find-element name child)) children))))
    ((? list? nodes) (any (lambda (node) (find-element name node)) nodes))
    (_ #f)))

(define (post-excerpt post)
  "Return the text of the first paragraph of POST."
  (sxml->text (or (find-element 'p (post-sxml post)) "")))

(define* (post-snippet post #:optional (limit 200))
  "Return the start of the text of POST, with at most LIMIT characters."
  (let ((text (sxml->text (post-sxml post))))
    (if (> (string-length text) limit)
        (string-append (string-trim-right (substring text 0 (- limit 3))
                                          (string->char-set " ,;:."))
                       "...")
        text)))

(define (post-word-count post)
  ;; Line numbers count as words, like they did in the Jekyll version.
  (length (words (sxml->text (post-sxml post) #:line-numbers? #t))))

(define (post-reading-minutes post)
  (max 1 (quotient (post-word-count post) 180)))

;;; Relations

(define (take-at-most lst n)
  (take lst (min n (length lst))))

(define (tags-by-count posts)
  "Return (TAG . COUNT) pairs, most used first, then by name."
  (sort (map (match-lambda ((tag . posts) (cons tag (length posts))))
             (posts/group-by-tag posts))
        (match-lambda*
          (((tag-a . count-a) (tag-b . count-b))
           (or (> count-a count-b)
               (and (= count-a count-b) (string-ci<? tag-a tag-b)))))))

(define (group-posts names posts)
  "Return (NAME . POSTS) pairs, sorted by name with the newest posts first.
NAMES returns the names that a post belongs to."
  (define posts* (posts/reverse-chronological posts))
  (map (lambda (name)
         (cons name (filter (lambda (post) (member name (names post))) posts*)))
       (sort (delete-duplicates (append-map names posts)) string-ci<?)))

(define (posts-by-tag posts)
  (group-posts post-tags posts))

(define (posts-by-category posts)
  (group-posts post-categories posts))

(define (category-tree posts)
  "Return (CATEGORY POSTS . SUBCATEGORIES) lists, with SUBCATEGORIES as
(CATEGORY . POSTS) pairs.  A post's first category is the top-level one."
  (define (top-level post)
    (take-at-most (post-categories post) 1))
  (define (subcategories post)
    (match (post-categories post)
      (() '())
      ((_ . rest) rest)))
  (map (match-lambda
         ((category . posts)
          (cons* category posts (group-posts subcategories posts))))
       (group-posts top-level posts)))

(define* (recently-updated posts #:optional (n 5))
  "Return up to N of POSTS, latest change first."
  (define (last-change post)
    (date-seconds (post-last-change post)))
  (take-at-most (sort posts (lambda (a b) (> (last-change a) (last-change b))))
                n))

(define (related-score a b)
  "Return how related the posts A and B are: a shared tag counts twice as much
as a shared category."
  (define (shared proc)
    (length (lset-intersection string=? (proc a) (proc b))))
  (+ (* 2 (shared post-tags)) (shared post-categories)))

(define* (related-posts post posts #:optional (n 3))
  "Return up to N of POSTS that are most related to POST.  Older posts win ties."
  (define scored
    (filter-map (lambda (other)
                  (let ((score (related-score post other)))
                    (and (not (eq? post other))
                         (> score 0)
                         (cons score other))))
                posts))
  (map cdr
       (take-at-most
        (sort scored
              (match-lambda*
                (((score-a . a) (score-b . b))
                 (or (> score-a score-b)
                     (and (= score-a score-b)
                          (< (date-seconds (post-date a))
                             (date-seconds (post-date b))))))))
        n)))

(define (older-and-newer post posts)
  "Return the posts published right before and after POST, or #f, as two values."
  (let loop ((posts (posts/reverse-chronological posts)) (newer #f))
    (match posts
      (() (values #f #f))
      ((current . rest)
       (if (eq? current post)
           (values (and (pair? rest) (car rest)) newer)
           (loop rest current))))))
