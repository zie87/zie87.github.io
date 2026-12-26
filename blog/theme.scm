;; The Chirpy v6.5.5 theme (https://github.com/cotes2020/jekyll-theme-chirpy)
;; as SXML. Its compiled CSS and JavaScript are in assets/chirpy.
;;
;; Copyright (c) 2019 Cotes Chung, MIT License, see assets/chirpy/LICENSE

(define-module (blog theme)
  #:use-module (blog posts)
  #:use-module (haunt html)
  #:use-module (haunt post)
  #:use-module (haunt site)
  #:use-module (ice-9 format)
  #:use-module (ice-9 match)
  #:use-module (srfi srfi-1)
  #:use-module (srfi srfi-19)
  #:use-module (web uri)
  #:export (%description
            absolute-url
            iso-date
            json-string
            post-page
            home-page
            home-page-url
            text-page
            categories-page
            category-page
            tags-page
            tag-page
            archives-page
            not-found-page))

;;; Settings

(define %tagline
  "“We do this not because it is easy, but because we thought it would be easy” - John F. Kennedy 1962")

(define %description
  "Notes about C++ patterns, techniques and idioms, embedded development and GNU Guix.")

(define %author-url "https://github.com/zie87")

;; Title, URL and icon of the pages in the sidebar.
(define %tabs
  '(("HOME" "/" "fas fa-home")
    ("CATEGORIES" "/categories/" "fas fa-stream")
    ("TAGS" "/tags/" "fas fa-tag")
    ("ARCHIVES" "/archives/" "fas fa-archive")
    ("ABOUT" "/about/" "fas fa-info-circle")))

(define %stylesheets
  '("https://fonts.googleapis.com/css2?family=Lato&family=Source+Sans+Pro:wght@400;600;700;900&display=swap"
    "https://cdn.jsdelivr.net/npm/bootstrap@5.3.2/dist/css/bootstrap.min.css"
    "https://cdn.jsdelivr.net/npm/@fortawesome/fontawesome-free@6.5.1/css/all.min.css"
    "/assets/chirpy/chirpy.css"
    "https://cdn.jsdelivr.net/npm/tocbot@4.25.0/dist/tocbot.min.css"
    "https://cdn.jsdelivr.net/npm/loading-attribute-polyfill@2.1.1/dist/loading-attribute-polyfill.min.css"
    "https://cdn.jsdelivr.net/npm/magnific-popup@1.1.0/dist/magnific-popup.min.css"))

(define %script-libraries
  (string-append
   "https://cdn.jsdelivr.net/combine/"
   (string-join
    '("npm/jquery@3.7.1/dist/jquery.min.js"
      "npm/bootstrap@5.3.2/dist/js/bootstrap.bundle.min.js"
      "npm/simple-jekyll-search@1.10.0/dest/simple-jekyll-search.min.js"
      "npm/loading-attribute-polyfill@2.1.1/dist/loading-attribute-polyfill.umd.min.js"
      "npm/magnific-popup@1.1.0/dist/jquery.magnific-popup.min.js"
      "npm/clipboard@2.0.11/dist/clipboard.min.js"
      "npm/dayjs@1.11.10/dayjs.min.js"
      "npm/dayjs@1.11.10/locale/en.min.js"
      "npm/dayjs@1.11.10/plugin/relativeTime.min.js"
      "npm/dayjs@1.11.10/plugin/localizedFormat.min.js"
      "npm/tocbot@4.25.0/dist/tocbot.min.js")
    ",")))

;;; Helpers

(define (icon classes)
  `(i (@ (class ,classes))))

(define (absolute-url site path)
  (string-append (symbol->string (site-scheme site)) "://" (site-domain site) path))

(define (iso-date date)
  ;; ISO 8601 with a colon in the time zone, e.g. 2023-05-27T17:29:39+02:00
  (let* ((offset (quotient (date-zone-offset date) 60))
         (minutes (abs offset)))
    (string-append (date->string date "~Y-~m-~dT~H:~M:~S")
                   (format #f "~a~2,'0d:~2,'0d"
                           (if (negative? offset) "-" "+")
                           (quotient minutes 60)
                           (remainder minutes 60)))))

(define* (time-element date #:key tooltip? class)
  `(time (@ ,@(if class `((class ,class)) '())
            (data-ts ,(date-seconds date))
            (data-df "ll")
            ,@(if tooltip?
                  '((data-bs-toggle "tooltip") (data-bs-placement "bottom"))
                  '()))
         ,(string-append (date->string date "~b ")
                         (number->string (date-day date))
                         (date->string date ", ~Y"))))

(define (json-string str)
  "Return STR as a JSON string that is safe inside a <script> element."
  (call-with-output-string
    (lambda (port)
      (display #\" port)
      (string-for-each
       (lambda (char)
         (cond ((memv char '(#\" #\\))
                (display #\\ port)
                (display char port))
               ((or (char=? char #\<) (char<? char #\space))
                (format port "\\u~4,'0x" (char->integer char)))
               (else (display char port))))
       str)
      (display #\" port))))

;;; Page parts

(define* (head site #:key title description path post)
  (define site-name (site-title site))
  (define url (absolute-url site path))
  `(head
    (meta (@ (charset "utf-8")))
    (meta (@ (name "theme-color") (media "(prefers-color-scheme: light)")
             (content "#f7f7f7")))
    (meta (@ (name "theme-color") (media "(prefers-color-scheme: dark)")
             (content "#1b1b1e")))
    (meta (@ (name "viewport")
             (content "width=device-width, user-scalable=no initial-scale=1, shrink-to-fit=no, viewport-fit=cover")))
    (title ,(if title (string-append title " | " site-name) site-name))
    (meta (@ (name "description") (content ,description)))
    (link (@ (rel "canonical") (href ,url)))
    (meta (@ (property "og:title") (content ,(or title site-name))))
    (meta (@ (property "og:locale") (content "en")))
    (meta (@ (property "og:description") (content ,description)))
    (meta (@ (property "og:url") (content ,url)))
    (meta (@ (property "og:site_name") (content ,site-name)))
    (meta (@ (property "og:type") (content ,(if post "article" "website"))))
    (meta (@ (name "twitter:card") (content "summary")))
    (meta (@ (property "twitter:title") (content ,(or title site-name))))
    ,@(if post (post-head-metadata post description url) '())
    (link (@ (rel "apple-touch-icon") (sizes "180x180")
             (href "/assets/img/favicons/apple-touch-icon.png")))
    (link (@ (rel "icon") (type "image/png") (sizes "32x32")
             (href "/assets/img/favicons/favicon-32x32.png")))
    (link (@ (rel "icon") (type "image/png") (sizes "16x16")
             (href "/assets/img/favicons/favicon-16x16.png")))
    (link (@ (rel "manifest") (href "/assets/img/favicons/site.webmanifest")))
    (link (@ (rel "shortcut icon") (href "/assets/img/favicons/favicon.ico")))
    (meta (@ (name "msapplication-TileColor") (content "#da532c")))
    (meta (@ (name "msapplication-config")
             (content "/assets/img/favicons/browserconfig.xml")))
    (link (@ (rel "preconnect") (href "https://fonts.googleapis.com")))
    (link (@ (rel "preconnect") (href "https://fonts.gstatic.com") (crossorigin "")))
    (link (@ (rel "preconnect") (href "https://cdn.jsdelivr.net")))
    ,@(map (lambda (url) `(link (@ (rel "stylesheet") (href ,url))))
           %stylesheets)
    ;; Not deferred: sets the color scheme before the page is shown.
    (script (@ (src "/assets/chirpy/mode-toggle.js")))))

(define (post-head-metadata post description url)
  (define published (iso-date (post-date post)))
  (define modified (iso-date (post-last-change post)))
  `((meta (@ (property "article:published_time") (content ,published)))
    (script (@ (type "application/ld+json"))
            ,(format #f "{\"@context\":\"https://schema.org\",\"@type\":\"BlogPosting\",\"dateModified\":~a,\"datePublished\":~a,\"description\":~a,\"headline\":~a,\"mainEntityOfPage\":{\"@type\":\"WebPage\",\"@id\":~a},\"url\":~a}"
                     (json-string modified) (json-string published)
                     (json-string description) (json-string (post-title post))
                     (json-string url) (json-string url)))))

(define (sidebar site path)
  ;; The further pages of the post list belong to the home page.
  (define tab-url (if (string-prefix? "/page" path) "/" path))
  (define (external-link url label icon-classes rel)
    `(a (@ (href ,url) (aria-label ,label) (target "_blank") (rel ,rel))
        ,(icon icon-classes)))
  `(aside
    (@ (aria-label "Sidebar") (id "sidebar")
       (class "d-flex flex-column align-items-end"))
    (header
     (@ (class "profile-wrapper"))
     (a (@ (href "/") (id "avatar") (class "rounded-circle"))
        (img (@ (src "/assets/img/avatar.png") (width "112") (height "112")
                (alt "avatar"))))
     (h1 (@ (class "site-title")) (a (@ (href "/")) ,(site-title site)))
     (p (@ (class "site-subtitle fst-italic mb-0")) ,%tagline))
    (nav
     (@ (class "flex-column flex-grow-1 w-100 ps-0"))
     (ul (@ (class "nav"))
         ,@(map (match-lambda
                  ((title url icon-classes)
                   `(li (@ (class ,(if (string=? url tab-url)
                                       "nav-item active"
                                       "nav-item")))
                        (a (@ (href ,url) (class "nav-link"))
                           ,(icon (string-append "fa-fw " icon-classes))
                           " " (span ,title)))))
                %tabs)))
    (div
     (@ (class "sidebar-bottom d-flex flex-wrap align-items-center w-100"))
     (button (@ (type "button") (class "mode-toggle btn") (aria-label "Switch Mode"))
             ,(icon "fas fa-adjust"))
     (span (@ (class "icon-border")))
     ,(external-link %author-url "github" "fab fa-github" "noopener noreferrer")
     ,(external-link "https://fosstodon.org/@zie" "mastodon" "fab fa-mastodon"
                     "noopener noreferrer me")
     ;; Assembled in the browser to keep the address from simple crawlers.
     (a (@ (href "javascript:location.href = 'mailto:' + ['zie.develop','gmail.com'].join('@')")
           (aria-label "email"))
        ,(icon "fas fa-envelope"))
     (a (@ (href "/feed.xml") (aria-label "rss")) ,(icon "fas fa-rss")))))

(define (topbar heading title parent)
  `(header
    (@ (id "topbar-wrapper") (aria-label "Top Bar"))
    (div
     (@ (id "topbar")
        (class "d-flex align-items-center justify-content-between px-lg-3 h-100"))
     (nav (@ (id "breadcrumb") (aria-label "Breadcrumb"))
          ,@(if title
                `((span " " (a (@ (href "/")) "Home") " ") " "
                  ,@(match parent
                      (#f '())
                      ((name . url) `((span " " (a (@ (href ,url)) ,name) " ") " ")))
                  (span ,title))
                '((span "Home"))))
     (button (@ (type "button") (id "sidebar-trigger") (class "btn btn-link"))
             ,(icon "fas fa-bars fa-fw"))
     (div (@ (id "topbar-title")) ,heading)
     (button (@ (type "button") (id "search-trigger") (class "btn btn-link"))
             ,(icon "fas fa-search fa-fw"))
     (search (@ (class "align-items-center ms-3 ms-lg-0"))
             ,(icon "fas fa-search fa-fw")
             (input (@ (class "form-control") (id "search-input") (type "search")
                       (aria-label "search") (autocomplete "off")
                       (placeholder "Search..."))))
     (button (@ (type "button") (class "btn btn-link text-decoration-none")
                (id "search-cancel"))
             "Cancel"))))

(define (trending-tags posts)
  (define tags (tags-by-count posts))
  `(section
    (h2 (@ (class "panel-heading")) "Trending Tags")
    (div (@ (class "d-flex flex-wrap mt-3 mb-1 me-3"))
         ,@(map (match-lambda
                  ((tag . _)
                   `(a (@ (class "post-tag btn btn-outline-primary")
                          (href ,(tag-url tag)))
                       ,tag)))
                (take tags (min 10 (length tags)))))))

(define (panel posts toc?)
  (define updated (recently-updated posts))
  `(aside
    (@ (aria-label "Panel") (id "panel-wrapper") (class "col-xl-3 ps-2 mb-5 text-muted"))
    (div
     (@ (class "access"))
     ,@(if (null? updated)
           '()
           `((section
              (@ (id "access-lastmod"))
              (h2 (@ (class "panel-heading")) "Recently Updated")
              (ul (@ (class "content list-unstyled ps-0 pb-1 ms-1 mt-2"))
                  ,@(map (lambda (post)
                           `(li (@ (class "text-truncate lh-lg"))
                                (a (@ (href ,(post-url post))) ,(post-title post))))
                         updated)))))
     ,(trending-tags posts))
    ,@(if toc?
          '((section
             (@ (id "toc-wrapper") (class "ps-0 pe-4"))
             (h2 (@ (class "panel-heading ps-3 pt-2 mb-2")) "Contents")
             (nav (@ (id "toc")))))
          '())))

(define (footer site)
  `(footer
    (@ (aria-label "Site Info")
       (class "d-flex flex-column justify-content-center text-muted flex-lg-row justify-content-lg-between align-items-lg-center pb-lg-3"))
    (p "© " (time ,(date->string (current-date) "~Y")) " "
       (a (@ (href ,%author-url)) ,(assq-ref (site-default-metadata site) 'author))
       ". "
       (span (@ (data-bs-toggle "tooltip") (data-bs-placement "top")
                (title "Except where otherwise noted, the blog posts on this site are licensed under the Creative Commons Attribution 4.0 International (CC BY 4.0) License by the author."))
             "Some rights reserved."))
    (p "Using the "
       (a (@ (href "https://github.com/cotes2020/jekyll-theme-chirpy")
             (target "_blank") (rel "noopener"))
          "Chirpy")
       " theme for "
       (a (@ (href "https://dthompson.us/projects/haunt.html")
             (target "_blank") (rel "noopener"))
          "Haunt")
       ".")))

(define* (page site posts #:key title description (path "/") post parent
               (heading (or title (site-title site))) script toc? content (tail '()))
  "Return a complete page.  CONTENT is the main column and TAIL is shown below it.
PARENT is the (NAME . URL) of the page above this one, if it isn't the home page.
SCRIPT is the name of the theme's script for this kind of page."
  `((doctype "html")
    (html
     (@ (lang "en"))
     ,(head site #:title title #:description (or description %description)
            #:path path #:post post)
     (body
      ,(sidebar site path)
      (div
       (@ (id "main-wrapper") (class "d-flex justify-content-center"))
       (div
        (@ (class "container d-flex flex-column px-xxl-5"))
        ,(topbar heading title parent)
        (div (@ (class "row flex-grow-1"))
             (main (@ (aria-label "Main Content")
                      (class "col-12 col-lg-11 col-xl-9 px-md-4"))
                   ,content)
             ,(panel posts toc?))
        (div (@ (class "row"))
             (div (@ (id "tail-wrapper") (class "col-12 col-lg-11 col-xl-9 px-md-4"))
                  ,@tail
                  ,(footer site)))
        (div (@ (id "search-result-wrapper")
                (class "d-flex justify-content-center unloaded"))
             (div (@ (class "col-11 content"))
                  (div (@ (id "search-hints")) ,(trending-tags posts))
                  (div (@ (id "search-results")
                          (class "d-flex flex-wrap justify-content-center text-muted mt-3"))))))
       (aside (@ (aria-label "Scroll to Top"))
              (button (@ (id "back-to-top") (type "button")
                         (class "btn btn-lg btn-box-shadow"))
                      ,(icon "fas fa-angle-up"))))
      (div (@ (id "mask")))
      (script (@ (src ,%script-libraries)))
      (script (@ (defer "") (src ,(string-append "/assets/chirpy/" script ".min.js"))))
      (script (@ (src "/assets/chirpy/search.js")))))))

;;; Posts

(define (post-header post)
  `(header
    (h1 (@ (data-toc-skip "")) ,(post-title post))
    (div
     (@ (class "post-meta text-muted"))
     (span " Posted " ,(time-element (post-date post) #:tooltip? #t) " ")
     ,@(if (post-modified post)
           `(" " (span " Updated " ,(time-element (post-modified post) #:tooltip? #t) " "))
           '())
     (div
      (@ (class "d-flex justify-content-between"))
      (span "By " (em (a (@ (href ,%author-url)) ,(post-author post))))
      (span (@ (class "readtime") (data-bs-toggle "tooltip")
               (data-bs-placement "bottom")
               (title ,(format #f "~a words" (post-word-count post))))
            (em ,(format #f "~a min" (post-reading-minutes post))) " read")))))

(define (share-links site post)
  (define title
    (uri-encode (string-append (post-title post) " - " (site-title site))))
  (define url (uri-encode (absolute-url site (post-url post))))
  (define (share-link name href icon-classes)
    `(a (@ (href ,href) (target "_blank") (rel "noopener")
           (data-bs-toggle "tooltip") (data-bs-placement "top")
           (title ,name) (aria-label ,name))
        ,(icon (string-append "fa-fw " icon-classes))))
  `(div
    (@ (class "share-wrapper d-flex align-items-center"))
    (span (@ (class "share-label text-muted")) "Share")
    (span
     (@ (class "share-icons"))
     ,(share-link "Twitter"
                  (string-append "https://twitter.com/intent/tweet?text=" title
                                 "&url=" url)
                  "fab fa-twitter")
     " "
     ,(share-link "Facebook"
                  (string-append "https://www.facebook.com/sharer/sharer.php?title="
                                 title "&u=" url)
                  "fab fa-facebook-square")
     " "
     ,(share-link "Telegram"
                  (string-append "https://t.me/share/url?url=" url "&text=" title)
                  "fab fa-telegram")
     " "
     (button (@ (id "copy-link") (aria-label "Copy link") (class "btn small")
                (data-bs-toggle "tooltip") (data-bs-placement "top")
                (title "Copy link") (data-title-succeed "Link copied successfully!"))
             ,(icon "fa-fw fas fa-link pe-none fs-6")))))

(define (post-footer site post)
  (define categories
    (map (lambda (category) `(a (@ (href ,(category-url category))) ,category))
         (post-categories post)))
  `(div
    (@ (class "post-tail-wrapper text-muted"))
    ,@(if (null? categories)
          '()
          `((div (@ (class "post-meta mb-3"))
                 ,(icon "far fa-folder-open fa-fw me-1") " "
                 ,@(cdr (append-map (lambda (link) (list ", " link)) categories)))))
    ,@(if (null? (post-tags post))
          '()
          `((div (@ (class "post-tags"))
                 ,(icon "fa fa-tags fa-fw me-1")
                 ,@(append-map (lambda (tag)
                                 `(" " (a (@ (href ,(tag-url tag))
                                             (class "post-tag no-text-decoration"))
                                          ,tag)))
                               (post-tags post)))))
    (div
     (@ (class "post-tail-bottom d-flex justify-content-between align-items-center mt-5 pb-2"))
     (div (@ (class "license-wrapper"))
          "This post is licensed under "
          (a (@ (href "https://creativecommons.org/licenses/by/4.0/")) "CC BY 4.0")
          " by the author.")
     ,(share-links site post))))

(define (further-reading post posts)
  (match (related-posts post posts)
    (() '())
    (related
     `((aside
        (@ (id "related-posts") (aria-labelledby "related-label"))
        (h3 (@ (class "mb-4") (id "related-label")) "Further Reading")
        (nav
         (@ (class "row row-cols-1 row-cols-md-2 row-cols-xl-3 g-4 mb-4"))
         ,@(map (lambda (post)
                  `(article
                    (@ (class "col"))
                    (a (@ (href ,(post-url post)) (class "post-preview card h-100"))
                       (div (@ (class "card-body"))
                            ,(time-element (post-date post))
                            (h4 (@ (class "pt-0 my-2")) ,(post-title post))
                            (div (@ (class "text-muted"))
                                 (p ,(post-snippet post)))))))
                related)))))))

(define (post-navigation post posts)
  (define (button target label)
    (if target
        `(a (@ (href ,(post-url target)) (class "btn btn-outline-primary")
               (aria-label ,label))
            (p ,(post-title target)))
        `(div (@ (class "btn btn-outline-primary disabled") (aria-label ,label))
              (p "-"))))
  (call-with-values (lambda () (older-and-newer post posts))
    (lambda (older newer)
      `(nav (@ (class "post-navigation d-flex justify-content-between")
               (aria-label "Post Navigation"))
            ,(button older "Older")
            ,(button newer "Newer")))))

(define (post-page site posts post)
  "Return the page for POST, one of all POSTS."
  (page site posts
        #:title (post-title post)
        #:description (post-excerpt post)
        #:path (post-url post)
        #:post post
        #:heading "Post"
        #:script "post"
        #:toc? #t
        #:content `(article (@ (class "px-1"))
                            ,(post-header post)
                            (div (@ (class "content")) ,(post-sxml post))
                            ,(post-footer site post))
        #:tail `(,@(further-reading post posts)
                 ,(post-navigation post posts))))

;;; Home

(define (post-card post)
  `(article
    (@ (class "card-wrapper card"))
    (a (@ (href ,(post-url post))
          (class "post-preview row g-0 flex-md-row-reverse"))
       (div
        (@ (class "col-md-12"))
        (div
         (@ (class "card-body d-flex flex-column"))
         (h1 (@ (class "card-title my-2 mt-md-0")) ,(post-title post))
         (div (@ (class "card-text content mt-0 mb-3"))
              (p ,(post-snippet post)))
         (div (@ (class "post-meta flex-grow-1 d-flex align-items-end"))
              (div (@ (class "me-auto"))
                   ,(icon "far fa-calendar fa-fw me-1") " "
                   ,(time-element (post-date post)) " "
                   ,@(if (null? (post-categories post))
                         '()
                         `(,(icon "far fa-folder-open fa-fw me-1") " "
                           (span (@ (class "categories"))
                                 ,(string-join (post-categories post) ", ")))))))))))

(define (home-page-url n)
  (if (= n 1) "/" (format #f "/page~a/" n)))

(define (pagination current total)
  (define (item n content label state)
    `(li (@ (class ,(string-append "page-item" state)))
         (a (@ (class "page-link")
               (href ,(if (<= 1 n total) (home-page-url n) "#"))
               ,@(if label `((aria-label ,label)) '()))
            ,content)))
  (define (arrow n direction label)
    (item n (icon (string-append "fas fa-angle-" direction)) label
          (if (<= 1 n total) "" " disabled")))
  `(nav (@ (aria-label "Page Navigation"))
        (ul (@ (class "pagination align-items-center mt-4 mb-0"))
            ,(arrow (- current 1) "left" "previous-page")
            ,@(map (lambda (n)
                     (item n (number->string n) #f (if (= n current) " active" "")))
                   (iota total 1))
            (li (@ (class "page-index align-middle"))
                (span ,current) " " (span (@ (class "text-muted")) "/ " ,total))
            ,(arrow (+ current 1) "right" "next-page"))))

(define (home-page site posts posts-on-page current total)
  "Return page number CURRENT of TOTAL of the home page, listing POSTS-ON-PAGE."
  (page site posts
        #:path (home-page-url current)
        #:script "home"
        #:content `((div (@ (id "post-list") (class "flex-grow-1 px-xl-1"))
                         ,@(map post-card posts-on-page))
                    ,@(if (> total 1) (list (pagination current total)) '()))))

;;; Other pages

(define* (titled-page site posts title path script content #:key description)
  (page site posts
        #:title title
        #:description description
        #:path path
        #:script script
        #:content `(article (@ (class "px-1"))
                            (h1 (@ (class "dynamic-title")) ,title)
                            (div (@ (class "content")) ,content))))

(define (text-page site posts source path)
  "Return the page at PATH for SOURCE, which was read from pages/."
  (titled-page site posts (post-title source) path "page" (post-sxml source)
               #:description (post-excerpt source)))

(define (not-found-page site posts)
  (titled-page site posts "404: Page not found" "/404.html" "page"
               '(p (@ (class "lead"))
                   "Sorry, we've misplaced that URL or it's pointing to something that doesn't exist.")))

(define (count-label n singular plural)
  (format #f "~a ~a" n (if (= n 1) singular plural)))

(define (categories-page site posts)
  (define (category-link category)
    `(a (@ (href ,(category-url category)) (class "mx-2")) ,category))
  (define (label . counts)
    `(span (@ (class "text-muted small font-weight-light"))
           ,(string-join counts ", ")))
  (define (post-count posts)
    (count-label (length posts) "post" "posts"))
  (define (card index entry)
    (match entry
      ((category posts . subcategories)
       (define header-id (format #f "h_~a" index))
       (define list-id (format #f "l_~a" index))
       (define nested? (pair? subcategories))
       `(div
         (@ (class "card categories"))
         (div
          (@ (id ,header-id)
             (class "card-header d-flex justify-content-between hide-border-bottom"))
          (span (@ (class "ms-2"))
                ,(icon (if nested? "far fa-folder-open fa-fw" "far fa-folder fa-fw")) " "
                ,(category-link category) " "
                ,(if nested?
                     (label (count-label (length subcategories) "category" "categories")
                            (post-count posts))
                     (label (post-count posts))))
          ,(if nested?
               `(a (@ (href ,(string-append "#" list-id)) (data-bs-toggle "collapse")
                      (aria-expanded "true")
                      (aria-label ,(string-append header-id "-trigger"))
                      (class "category-trigger hide-border-bottom"))
                   ,(icon "fas fa-fw fa-angle-down"))
               `(span (@ (data-bs-toggle "collapse")
                         (class "category-trigger hide-border-bottom disabled"))
                      ,(icon "fas fa-fw fa-angle-right"))))
         ,@(if nested?
               `((div (@ (id ,list-id) (class "collapse show") (aria-expanded "true"))
                      (ul (@ (class "list-group"))
                          ,@(map (match-lambda
                                   ((category . posts)
                                    `(li (@ (class "list-group-item"))
                                         ,(icon "far fa-folder fa-fw") " "
                                         ,(category-link category) " "
                                         ,(label (post-count posts)))))
                                 subcategories))))
               '())))))
  (define tree (category-tree posts))
  (titled-page site posts "Categories" "/categories/" "categories"
               (map card (iota (length tree)) tree)))

(define (tags-page site posts)
  (titled-page site posts "Tags" "/tags/" "commons"
               `(div (@ (id "tags") (class "d-flex flex-wrap mx-xl-2"))
                     ,@(map (match-lambda
                              ((tag . posts)
                               `(div (a (@ (class "tag") (href ,(tag-url tag)))
                                        ,tag
                                        (span (@ (class "text-muted"))
                                              ,(length posts))))))
                            (posts-by-tag posts)))))

(define (post-list-page site posts name listed path heading parent id icon-classes)
  "Return the page at PATH for the category or tag NAME with the posts LISTED."
  (page site posts
        #:title name
        #:heading heading
        #:parent parent
        #:path path
        #:script "misc"
        #:content
        `(article
          (@ (class "px-1"))
          (div
           (@ (id ,id))
           (h1 (@ (class "ps-lg-2"))
               ,(icon icon-classes) " " ,name " "
               (span (@ (class "lead text-muted ps-2")) ,(length listed)))
           (ul (@ (class "content ps-0"))
               ,@(map (lambda (post)
                        `(li (@ (class "d-flex justify-content-between px-md-3"))
                             (a (@ (href ,(post-url post))) ,(post-title post))
                             (span (@ (class "dash flex-grow-1")))
                             ,(time-element (post-date post)
                                            #:class "text-muted small text-nowrap")))
                      listed))))))

(define (category-page site posts category listed)
  (post-list-page site posts category listed (category-url category)
                  "Category" '("Categories" . "/categories/")
                  "page-category" "far fa-folder-open fa-fw text-muted"))

(define (tag-page site posts tag listed)
  (post-list-page site posts tag listed (tag-url tag)
                  "Tag" '("Tags" . "/tags/")
                  "page-tag" "fa fa-tag fa-fw text-muted"))

(define (archives-page site posts)
  "Return the list of POSTS, which are sorted from new to old, by year."
  (define (post-year post)
    (date-year (post-date post)))
  (define (entry post)
    (define date (post-date post))
    (define seconds (date-seconds date))
    `(li (span (@ (class "date day") (data-ts ,seconds) (data-df "DD"))
               ,(date->string date "~d"))
         " "
         (span (@ (class "date month small text-muted ms-1")
                  (data-ts ,seconds) (data-df "MMM"))
               ,(date->string date "~b"))
         " "
         (a (@ (href ,(post-url post))) ,(post-title post))))
  (define (year-section year)
    `((time (@ (class "year lead d-block")) ,year)
      (ul (@ (class "list-unstyled"))
          ,@(map entry (filter (lambda (post) (= (post-year post) year)) posts)))))
  (titled-page site posts "Archives" "/archives/" "misc"
               `(div (@ (id "archives") (class "pl-xl-3"))
                     ,@(append-map year-section
                                   (delete-duplicates (map post-year posts))))))
