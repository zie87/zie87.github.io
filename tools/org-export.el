;;; org-export.el --- Export Org posts to HTML for Haunt -*- lexical-binding: t; -*-

;; Usage: emacs -Q --batch -l tools/org-export.el OUTPUT-DIR [drafts]
;;
;; Exports posts/*.org and pages/*.org to HTML files in OUTPUT-DIR/posts and
;; OUTPUT-DIR/pages.  Pages are for texts like "About" and need no date.  With
;; the argument "drafts", drafts/*.org are exported as posts, too.
;;
;; Each HTML file starts with the metadata header
;; that Haunt's `html-reader' expects ("key: value" lines, then "---").
;; HTML files without a matching Org file are removed.
;;
;; The HTML matches what the Chirpy theme's CSS and JavaScript expect:
;;
;; - #+begin_info, tip, warning and danger blocks become callouts.
;; - Code blocks are highlighted by tools/highlight.py.  Line numbers are hidden
;;   with "#+attr_html: :class nolineno" before the block.
;; - Headings get readable IDs, the same ones Jekyll generated.  A CUSTOM_ID
;;   property overrides them.
;; - [[file:2023-05-27-type-sequence.org][text]] links to another post.
;; - [[file:../assets/img/x.png]] shows an image, #+caption: adds a caption.

;;; Code:

(require 'json)
(require 'org-entities)
(require 'ox-html)

(setq make-backup-files nil
      org-export-use-babel nil
      org-export-with-toc nil
      org-export-with-section-numbers nil
      org-export-with-smart-quotes t
      org-export-with-sub-superscripts '{}
      org-html-doctype "html5"
      org-html-toplevel-hlevel 2)

(defconst blog-tools-dir
  (file-name-directory (or load-file-name buffer-file-name)))

(defvar blog-code-blocks nil
  "Code blocks of all posts exported so far, most recent first.")

;;; Metadata

;; Dates in posts are local time in Zurich, wherever the site is built.  The
;; rule is spelled out so that it works without a time zone database.
(set-time-zone-rule "CET-1CEST,M3.5.0,M10.5.0/3")

(defconst blog-metadata-keywords
  '(("TITLE" . "title")
    ("DATE" . "date")
    ("LAST_MODIFIED" . "last_modified")
    ("KEYWORDS" . "tags")
    ("CATEGORIES" . "categories"))
  "Org keywords to export, with their Haunt metadata names.")

(defun blog-parse-date (value)
  "Return the date VALUE with seconds and time zone."
  (pcase-let ((`(,second ,minute ,hour ,day ,month ,year . ,_)
               (parse-time-string (replace-regexp-in-string "[][<>]" "" value))))
    (unless (and day month year)
      (error "Invalid date: %s" value))
    (format-time-string
     "%Y-%m-%d %H:%M:%S %z"
     (encode-time (list (or second 0) (or minute 0) (or hour 0)
                        day month year nil -1 nil)))))

(defun blog-metadata-value (key values)
  "Return the metadata text for the Org keyword KEY with VALUES."
  (pcase key
    ("TITLE" (string-join values " "))
    ((or "DATE" "LAST_MODIFIED") (blog-parse-date (car values)))
    (_ (string-join values ", "))))

(defun blog-metadata-header (required)
  "Return the Haunt metadata header for the current Org buffer.
Signal an error if one of the REQUIRED keywords is missing."
  (let ((keywords (org-collect-keywords (mapcar #'car blog-metadata-keywords))))
    (dolist (key required)
      (unless (cdr (assoc key keywords))
        (error "Missing #+%s" (downcase key))))
    (concat
     (mapconcat (lambda (entry)
                  (let ((values (cdr (assoc (car entry) keywords))))
                    (if values
                        (format "%s: %s\n" (cdr entry)
                                (blog-metadata-value (car entry) values))
                      "")))
                blog-metadata-keywords "")
     "---\n")))

;;; Headings

(defun blog-slug (text)
  "Return the ID that Jekyll's Markdown converter generates for heading TEXT."
  (let ((case-fold-search nil))
    (thread-last (org-link-display-format text)
                 (replace-regexp-in-string "\\`[^a-zA-Z]+" "")
                 (replace-regexp-in-string "[^a-zA-Z0-9 -]" "")
                 (replace-regexp-in-string " " "-")
                 (downcase))))

(defun blog-set-heading-ids (tree _backend _info)
  "Give every headline in TREE without a CUSTOM_ID a readable, unique one."
  (let ((seen (make-hash-table :test #'equal)))
    (org-element-map tree 'headline
      (lambda (headline)
        (unless (org-element-property :CUSTOM_ID headline)
          (let* ((slug (blog-slug (org-element-property :raw-value headline)))
                 (slug (if (string-empty-p slug) "section" slug))
                 (count (gethash slug seen 0)))
            (puthash slug (1+ count) seen)
            (org-element-put-property
             headline :CUSTOM_ID
             (if (zerop count) slug (format "%s-%d" slug count))))))))
  tree)

(defun blog-heading (level id title)
  "Return an HTML heading of LEVEL with ID and TITLE."
  (format (concat "<h%d id=\"%s\"><span class=\"me-2\">%s</span>"
                  "<a href=\"#%s\" class=\"anchor text-muted\">"
                  "<i class=\"fas fa-hashtag\"></i></a></h%d>\n")
          level id title id level))

(defun blog-headline (headline contents info)
  "Transcode HEADLINE with CONTENTS to HTML, using INFO."
  ;; `blog-inner-template' writes the footnotes with their own heading.
  (unless (org-element-property :footnote-section-p headline)
    (concat
     (blog-heading (min 6 (1+ (org-export-get-relative-level headline info)))
                   (org-element-property :CUSTOM_ID headline)
                   (org-export-data (org-element-property :title headline) info))
     contents)))

(defun blog-section (_section contents _info)
  "Return the CONTENTS of a section without a wrapper."
  contents)

;;; Code

(defun blog-code-placeholder (index)
  "Return the text that stands for code block INDEX until it is highlighted."
  (format "@@blog-code-%d@@" index))

(defun blog-add-code-block (language code classes)
  "Remember CODE in LANGUAGE with extra CSS CLASSES and return a placeholder."
  (push (list :language language
              :code (concat (string-trim-right code "\n+") "\n")
              :classes classes)
        blog-code-blocks)
  (concat (blog-code-placeholder (1- (length blog-code-blocks))) "\n"))

(defun blog-code-block (block _contents _info)
  "Transcode the source, example or fixed-width BLOCK to HTML."
  (let ((code (org-element-property :value block)))
    (blog-add-code-block
     (let ((language (downcase (or (org-element-property :language block) "text"))))
       (if (equal language "text") "plaintext" language))
     (if (or org-src-preserve-indentation
             (org-element-property :preserve-indent block))
         code
       (org-remove-indentation code))
     (org-export-read-attribute :attr_html block :class))))

(defun blog-inline-code (code _contents _info)
  "Transcode the inline CODE to HTML."
  (format "<code class=\"language-plaintext highlighter-rouge\">%s</code>"
          (org-html-encode-plain-text (org-element-property :value code))))

(defun blog-highlight (blocks)
  "Return the highlighted HTML for each of BLOCKS."
  (when blocks
    (with-temp-buffer
      (let* ((coding-system-for-read 'utf-8-unix)
             (coding-system-for-write 'utf-8-unix)
             (input (json-encode
                     (vconcat
                      (mapcar (lambda (block)
                                `((language . ,(plist-get block :language))
                                  (code . ,(plist-get block :code))))
                              blocks))))
             (errors (make-temp-file "blog-highlight"))
             (status (unwind-protect
                         (prog1 (call-process-region
                                 input nil "python3" nil (list t errors) nil
                                 (expand-file-name "highlight.py" blog-tools-dir))
                           (setq errors (with-temp-buffer
                                          (insert-file-contents errors)
                                          (prog1 (buffer-string)
                                            (delete-file errors))))))))
        (unless (eq status 0)
          (error "Highlighting failed: %s" (string-trim errors)))
        (goto-char (point-min))
        (append (json-parse-buffer) nil)))))

(defun blog-code-html (block highlighted)
  "Return the theme's markup for BLOCK with its HIGHLIGHTED code."
  (let* ((language (plist-get block :language))
         (classes (plist-get block :classes))
         (label (if (member language '("bash" "sh" "shell"))
                    "Shell"
                  (capitalize language)))
         (lines (cl-count ?\n (plist-get block :code))))
    (concat
     (format "<div class=\"language-%s %shighlighter-rouge\">"
             language (if classes (concat classes " ") ""))
     (format "<div class=\"code-header\"><span data-label-text=\"%s\">" label)
     "<i class=\"fas fa-code fa-fw small\"></i></span>"
     "<button aria-label=\"copy\" data-title-succeed=\"Copied!\">"
     "<i class=\"far fa-clipboard\"></i></button></div>"
     "<div class=\"highlight\"><code><table class=\"rouge-table\"><tbody><tr>"
     "<td class=\"rouge-gutter gl\"><pre class=\"lineno\">"
     (mapconcat (lambda (line) (format "%d\n" line)) (number-sequence 1 lines) "")
     "</pre></td><td class=\"rouge-code\"><pre>"
     highlighted
     "</pre></td></tr></tbody></table></code></div></div>")))

(defun blog-insert-code-blocks (html blocks-html)
  "Replace the placeholders in HTML with their entry in the vector BLOCKS-HTML."
  (replace-regexp-in-string
   "@@blog-code-\\([0-9]+\\)@@"
   (lambda (match)
     (save-match-data
       (string-match "[0-9]+" match)
       (aref blocks-html (string-to-number (match-string 0 match)))))
   html t t))

;;; Callouts

(defun blog-special-block (block contents info)
  "Transcode the special BLOCK with CONTENTS to HTML, using INFO."
  (let ((type (downcase (org-element-property :type block))))
    (if (member type '("info" "tip" "warning" "danger"))
        (format "<blockquote class=\"prompt-%s\">\n%s</blockquote>" type contents)
      (org-html-special-block block contents info))))

;;; Lists

(defun blog-plain-list (plain-list contents _info)
  "Transcode PLAIN-LIST with CONTENTS to HTML.
The theme only styles lists without a class, so Org's own is left out."
  (let ((tag (pcase (org-element-property :type plain-list)
               ('ordered "ol")
               ('descriptive "dl")
               (_ "ul"))))
    (format "<%s>\n%s</%s>" tag contents tag)))

;;; Links and images

(defun blog-post-name (file)
  "Return the name of the post in FILE as used in its URL."
  (replace-regexp-in-string "\\`[0-9]\\{4\\}-[0-9]\\{2\\}-[0-9]\\{2\\}-" ""
                            (file-name-base file)))

(defun blog-file-url (path search)
  "Return the URL for the local file PATH, with the Org search option SEARCH."
  (let* ((file (expand-file-name path))
         (root (locate-dominating-file default-directory "assets"))
         (relative (and root (file-relative-name file root))))
    (unless (file-exists-p file)
      (error "Link to missing file: %s" path))
    (cond
     ((equal (file-name-extension file) "org")
      (concat (if (equal (file-name-nondirectory
                          (directory-file-name (file-name-directory file)))
                         "pages")
                  "/"
                "/posts/")
              (blog-post-name file) "/"
              (cond ((null search) "")
                    ((string-prefix-p "#" search) search)
                    (t (concat "#" (blog-slug search))))))
     ((and relative (string-prefix-p "assets/" relative))
      (concat "/" relative))
     (t (error "Link to a file that is not published: %s" path)))))

(defun blog-image-p (link)
  "Return non-nil if LINK should be shown as an image."
  (and (not (org-element-contents link))
       (string-match-p "\\.\\(png\\|jpe?g\\|gif\\|svg\\|webp\\)\\'"
                       (org-element-property :path link))))

(defun blog-link (link contents info)
  "Transcode LINK with description CONTENTS to HTML, using INFO."
  (let ((type (org-element-property :type link))
        (path (org-element-property :path link)))
    (if (not (or (equal type "file")
                 (and (member type '("http" "https")) (blog-image-p link))))
        (org-html-link link contents info)
      (let ((url (org-html-encode-plain-text
                  (if (equal type "file")
                      (blog-file-url path (org-element-property :search-option link))
                    (concat type ":" path)))))
        (if (blog-image-p link)
            (let ((alt (or (org-export-read-attribute
                            :attr_html (org-element-lineage link '(paragraph)) :alt)
                           (file-name-base path))))
              (format (concat "<a href=\"%s\" class=\"popup img-link shimmer\">"
                              "<img src=\"%s\" alt=\"%s\" loading=\"lazy\"></a>")
                      url url (org-html-encode-plain-text alt)))
          (format "<a href=\"%s\">%s</a>" url (or contents url)))))))

(defun blog-paragraph (paragraph contents info)
  "Transcode PARAGRAPH with CONTENTS to HTML, using INFO."
  (if (org-element-map (org-element-contents paragraph) 'link #'blog-image-p info t)
      (let ((caption (org-export-get-caption paragraph)))
        (format "<p>%s%s</p>" (string-trim contents)
                (if caption
                    (format " <em>%s</em>" (org-export-data caption info))
                  "")))
    (org-html-paragraph paragraph contents info)))

;;; Footnotes

(defun blog-footnote-reference (reference _contents info)
  "Transcode the footnote REFERENCE to HTML, using INFO."
  (let ((n (org-export-get-footnote-number reference info)))
    (format (concat "<sup%s role=\"doc-noteref\"><a href=\"#fn:%d\""
                    " class=\"footnote\" rel=\"footnote\">%d</a></sup>")
            (if (org-export-footnote-first-reference-p reference info)
                (format " id=\"fnref:%d\"" n)
              "")
            n n)))

(defun blog-footnote (n definition info)
  "Return the list item for footnote N with DEFINITION, using INFO."
  (let* ((text (string-trim (org-export-data definition info)))
         (text (if (string-suffix-p "</p>" text) text (format "<p>%s</p>" text))))
    (format "<li id=\"fn:%d\" role=\"doc-endnote\">%s%s</li>\n"
            n
            (string-trim-right (string-remove-suffix "</p>" text))
            (format (concat " <a href=\"#fnref:%d\" class=\"reversefootnote\""
                            " role=\"doc-backlink\">&#8617;</a></p>")
                    n))))

(defun blog-inner-template (contents info)
  "Return the post CONTENTS followed by its footnotes, using INFO."
  (let ((footnotes (org-export-collect-footnote-definitions info)))
    (concat
     contents
     (when footnotes
       (concat
        (blog-heading 2 "footnotes" "Footnotes")
        "<div class=\"footnotes\" role=\"doc-endnotes\"><ol>\n"
        (mapconcat (pcase-lambda (`(,n ,_label ,definition))
                     (blog-footnote n definition info))
                   footnotes "")
        "</ol></div>\n")))))

;;; Entities

(defun blog-entity-character (entity)
  "Return the character for the named HTML ENTITY, or nil if it is unknown."
  (let ((entry (seq-find (lambda (entry)
                           ;; Some entries have a word instead, e.g. "deg" for &deg;.
                           (and (consp entry)
                                (equal (nth 3 entry) entity)
                                (<= (length (nth 6 entry)) 1)))
                         org-entities)))
    (nth 6 entry)))

(defun blog-decode-entities (html)
  "Replace entities in HTML with characters, except those that need escaping.
Haunt's HTML parser only understands the basic ones."
  (let ((case-fold-search nil))
    (replace-regexp-in-string
     "&\\(?:#x[0-9a-fA-F]+\\|#[0-9]+\\|[a-zA-Z][a-zA-Z0-9]*\\);"
     (lambda (entity)
       (let ((name (substring entity 1 -1)))
         (cond
          ((member name '("amp" "lt" "gt" "quot")) entity)
          ((string-prefix-p "#x" name) (string (string-to-number (substring name 2) 16)))
          ((string-prefix-p "#" name) (string (string-to-number (substring name 1))))
          ((blog-entity-character entity))
          (t (error "Unknown HTML entity: %s" entity)))))
     html t t)))

;;; Export

(org-export-define-derived-backend 'blog-html 'html
  :filters-alist '((:filter-parse-tree . blog-set-heading-ids))
  :translate-alist
  '((code . blog-inline-code)
    (example-block . blog-code-block)
    (fixed-width . blog-code-block)
    (footnote-reference . blog-footnote-reference)
    (headline . blog-headline)
    (inline-src-block . blog-inline-code)
    (inner-template . blog-inner-template)
    (link . blog-link)
    (paragraph . blog-paragraph)
    (plain-list . blog-plain-list)
    (section . blog-section)
    (special-block . blog-special-block)
    (src-block . blog-code-block)
    (verbatim . blog-inline-code)))

(setf (alist-get 'bold org-html-text-markup-alist) "<strong>%s</strong>"
      (alist-get 'italic org-html-text-markup-alist) "<em>%s</em>")

(defun blog-export-file (source required)
  "Return the metadata header and HTML of the Org file SOURCE.
Signal an error if one of the REQUIRED keywords is missing.
Code blocks are left as placeholders."
  (condition-case err
      (with-temp-buffer
        (insert-file-contents source)
        (setq default-directory (file-name-directory source))
        (let ((org-inhibit-startup t))
          (org-mode))
        (concat (blog-metadata-header required)
                (blog-decode-entities (org-export-as 'blog-html nil nil t))))
    (error (error "%s: %s" (file-relative-name source)
                  (error-message-string err)))))

(defun blog-export-directories (source-dirs output-dir required)
  "Export every Org file in SOURCE-DIRS to OUTPUT-DIR.
Signal an error if one of the REQUIRED keywords is missing in a file."
  (setq blog-code-blocks nil)
  (let* ((output-dir (file-name-as-directory (expand-file-name output-dir)))
         (posts (mapcar (lambda (source)
                          (cons (concat output-dir (file-name-base source) ".html")
                                (blog-export-file source required)))
                        (mapcan (lambda (source-dir)
                                  (directory-files (expand-file-name source-dir)
                                                   t "\\`[^.#].*\\.org\\'"))
                                source-dirs)))
         (blocks (reverse blog-code-blocks))
         (blocks-html (vconcat (cl-mapcar #'blog-code-html
                                          blocks (blog-highlight blocks))))
         (coding-system-for-write 'utf-8-unix))
    (make-directory output-dir t)
    (pcase-dolist (`(,output . ,html) posts)
      (with-temp-file output
        (insert (blog-insert-code-blocks html blocks-html))))
    (dolist (file (directory-files output-dir t "\\.html\\'"))
      (unless (assoc file posts)
        (delete-file file)))
    (message "Exported %d file(s) to %s" (length posts)
             (file-relative-name output-dir))))

(pcase command-line-args-left
  (`(,output-dir . ,(and options (or 'nil '("drafts"))))
   (setq command-line-args-left nil)
   (condition-case err
       (progn
         (blog-export-directories (if options '("posts" "drafts") '("posts"))
                                  (expand-file-name "posts" output-dir)
                                  '("TITLE" "DATE"))
         (blog-export-directories '("pages")
                                  (expand-file-name "pages" output-dir)
                                  '("TITLE")))
     (error (message "error: %s" (error-message-string err))
            (kill-emacs 1))))
  (_ (message "usage: org-export.el OUTPUT-DIR [drafts]")
     (kill-emacs 2)))

;;; org-export.el ends here
