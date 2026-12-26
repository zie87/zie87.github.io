;; Files for programs: the Atom feed, the sitemap and the search index.

(define-module (blog feeds)
  #:use-module (blog posts)
  #:use-module (blog theme)
  #:use-module (haunt html)
  #:use-module (haunt post)
  #:use-module (haunt site)
  #:use-module (ice-9 match)
  #:use-module (srfi srfi-1)
  #:use-module (sxml simple)
  #:export (atom-feed
            sitemap
            search-index))

(define (write-xml sxml port)
  (display "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n" port)
  (sxml->xml sxml port)
  (newline port))

(define (atom-feed site posts port)
  "Write an Atom feed of the newest of POSTS to PORT."
  (define author
    `(author (name ,(assq-ref (site-default-metadata site) 'author))
             (uri ,(absolute-url site "/"))))
  (define (latest-change posts)
    (reduce (lambda (a b) (if (> (date-seconds a) (date-seconds b)) a b))
            %default-date
            (map post-last-change posts)))
  (define (entry post)
    (define url (absolute-url site (post-url post)))
    `(entry
      (title ,(post-title post))
      (link (@ (href ,url) (rel "alternate") (type "text/html")
               (title ,(post-title post))))
      (published ,(iso-date (post-date post)))
      (updated ,(iso-date (post-last-change post)))
      (id ,url)
      (content (@ (type "text/html") (src ,url)))
      ,author
      ,@(map (lambda (category) `(category (@ (term ,category))))
             (post-categories post))
      (summary ,(post-snippet post 400))))
  (write-xml
   `(feed
     (@ (xmlns "http://www.w3.org/2005/Atom"))
     (id ,(absolute-url site "/"))
     (title ,(site-title site))
     (subtitle ,%description)
     (updated ,(iso-date (latest-change posts)))
     ,author
     (link (@ (rel "self") (type "application/atom+xml")
              (href ,(absolute-url site "/feed.xml"))))
     (link (@ (rel "alternate") (type "text/html") (hreflang "en")
              (href ,(absolute-url site "/"))))
     (rights ,(string-append "© " (assq-ref (site-default-metadata site) 'author)))
     (icon "/assets/img/favicons/favicon.ico")
     ,@(map entry (take posts (min 5 (length posts)))))
   port))

(define (sitemap site posts urls port)
  "Write a sitemap of POSTS and the other pages at URLS to PORT."
  (write-xml
   `(urlset
     (@ (xmlns "http://www.sitemaps.org/schemas/sitemap/0.9"))
     ,@(map (lambda (post)
              `(url (loc ,(absolute-url site (post-url post)))
                    (lastmod ,(iso-date (post-last-change post)))))
            posts)
     ,@(map (lambda (url) `(url (loc ,(absolute-url site url)))) urls))
   port))

(define (search-index posts port)
  "Write the data for assets/chirpy/search.js to PORT."
  ;; The script inserts everything but the content into the page as HTML.
  (define (html-text str)
    (json-string (sxml->html-string str)))
  (define (field name value)
    (string-append (json-string name) ": " value))
  (define (entry post)
    (string-append
     "{"
     (string-join
      (list (field "title" (html-text (post-title post)))
            (field "url" (json-string (post-url post)))
            (field "categories" (html-text (string-join (post-categories post) ", ")))
            (field "tags" (html-text (string-join (post-tags post) ", ")))
            (field "date" (json-string (iso-date (post-date post))))
            (field "snippet" (html-text (post-snippet post)))
            (field "content" (json-string (sxml->text (post-sxml post)))))
      ", ")
     "}"))
  (display "[\n" port)
  (display (string-join (map entry posts) ",\n") port)
  (display "\n]\n" port))
