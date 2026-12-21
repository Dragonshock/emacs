;;; -*- lexical-binding: t -*-

;; [org-persist]
(use-package org-persist
  :init
  (setq org-persist-directory (no-littering-expand-var-file-name "org/persist/")))

;; [org]
(use-package org
  :straight t
  :require-incrementally
  (calendar find-func format-spec org-macs org-compat org-faces
            org-entities org-fold-core org-fold oc org-keys ol org-table
            org-footnote org-list org-pcomplete org-src org-macro ob t)
  :preface
  (defvar +org-latex-preview-max-buffer-size (* 256 1024)
    "Skip auto-enabling `org-latex-preview-mode' in buffers larger than this.")

  (defvar +org-latex-preview-tools-available 'unchecked
    "Cached availability of both `latex' and `dvisvgm' on `exec-path'.")

  (defun +org-latex-preview-tools-available-p ()
    "Return non-nil when both `latex' and `dvisvgm' are executable."
    (when (eq +org-latex-preview-tools-available 'unchecked)
      (setq +org-latex-preview-tools-available
            (and (executable-find "latex")
                 (executable-find "dvisvgm")
                 t)))
    +org-latex-preview-tools-available)

  (defun +org-latex-preview-mode-maybe-h ()
    "Enable `org-latex-preview-mode' when LaTeX/dvisvgm exist and buffer is modest."
    (when (and (not (+hidden-buffer-p))
               (+org-latex-preview-tools-available-p)
               (< (buffer-size) +org-latex-preview-max-buffer-size))
      (org-latex-preview-mode 1)))
  :init
  (setq org-modules '(org-habit)
        org-directory (file-truename "~/notes/"))
  :custom-face
  (org-quote ((t (:inherit org-block-begin-line))))
  :hook ((org-babel-after-execute . org-link-preview-refresh)
         (org-mode . +org-latex-preview-mode-maybe-h)
         (org-mode . (lambda () (setq-local dabbrev-abbrev-skip-leading-regexp "[=*]"))))
  :config
  ;; Keep generated LaTeX previews in org-persist's cache.
  (setopt org-latex-preview-cache 'persist)
  (setq
   ;; Recognize a), A), a., and A. as list markers.
   org-list-allow-alphabetical t
   ;; Always use shift to select; 'everywhere is the modern name for the
   ;; old 'always (ORG-NEWS: timestamps gained their own exception value).
   org-support-shift-select 'everywhere

   ;; subscription: Use {} for sub- or super- scripts
   org-use-sub-superscripts '{}
   org-export-with-sub-superscripts '{}

   ;; prettify
   org-startup-indented t
   ;; Respect #+startup visibility, archived trees, drawers, and hidden blocks.
   org-startup-folded nil
   org-ellipsis "…"
   org-hide-emphasis-markers t
   ;; Sparse trees should filter visibility without making every match look
   ;; like an active region.
   org-highlight-sparse-tree-matches nil
   ;; Highlight quote and verse blocks
   org-fontify-quote-and-verse-blocks t
   ;; Highlight the whole line for headings
   org-fontify-whole-heading-line t
   org-image-actual-width nil
   org-priority-faces '((?A . error)
                        (?B . warning)
                        (?C . shadow))

   ;; Edit settings
   org-auto-align-tags nil
   org-tags-column 0
   org-M-RET-may-split-line nil
   org-insert-heading-respect-content t

   ;; Source blocks
   org-src-preserve-indentation t
   org-src-window-setup 'other-window

   ;; Store ID-based attachments centrally and inherit them in subtrees.
   org-attach-id-dir (expand-file-name ".attach/" org-directory)
   org-attach-store-link-p 'attached
   org-attach-use-inheritance t

   ;; Keep numbering opt-out explicit.
   org-num-face '(:inherit org-special-keyword :underline nil :weight bold)
   org-num-skip-tags '("noexport" "nonum")

   ;; better keybindings
   org-special-ctrl-a/e t
   org-special-ctrl-k t
   org-ctrl-k-protect-subtree 'error
   org-fold-catch-invisible-edits 'show-and-error

   org-imenu-depth 4)

  ;; Common web and local-note link abbreviations.
  (dolist (abbrev '(("github" . "https://github.com/%s")
                    ("youtube" . "https://youtube.com/watch?v=%s")
                    ("google" . "https://google.com/search?q=%s")
                    ("gmap" . "https://maps.google.com/maps?q=%s")
                    ("wiki" . "https://en.wikipedia.org/wiki/%s")
                    ("wolfram" . "https://wolframalpha.com/input/?i=%s")
                    ("org" . (lambda (path) (abbreviate-file-name (expand-file-name path org-directory))))))
    (add-to-list 'org-link-abbrev-alist abbrev))

  ;; Open file links in place, directories in Dired, and flag broken links.
  (setf (alist-get 'file org-link-frame-setup) #'find-file)
  (add-to-list 'org-file-apps '(directory . emacs))
  (add-to-list 'org-file-apps '(remote . emacs))
  (defvar +org-file-link-face-cache (make-hash-table :test #'equal)
    "Memoized `+org-file-link-face' results: PATH -> (FACE . TIMESTAMP).")
  (defvar +org-file-link-face-cache-ttl 60
    "Seconds a cached `+org-file-link-face' stat result remains valid.")

  (defun +org-file-link-face (path)
    "Use a warning face for a missing local Org file link at PATH.
Caches local `file-exists-p' checks for `+org-file-link-face-cache-ttl'
seconds to avoid repeated synchronous stat() calls during font-lock."
    (if (file-remote-p path)
        'org-link
      (let* ((key (expand-file-name (org-link-unescape path)))
             (now (float-time))
             (hit (gethash key +org-file-link-face-cache)))
        (if (and hit (< (- now (cdr hit)) +org-file-link-face-cache-ttl))
            (car hit)
          (when (> (hash-table-count +org-file-link-face-cache) 512)
            (clrhash +org-file-link-face-cache))
          (let ((face (if (file-exists-p key) 'org-link '(warning org-link))))
            (puthash key (cons face now) +org-file-link-face-cache)
            face)))))
  (org-link-set-parameters "file" :face #'+org-file-link-face)

  (keymap-set org-src-mode-map "C-c C-c" #'org-edit-src-exit)

  ;; Fontifying source blocks runs the block's major mode in a hidden, reused
  ;; " *org-src-fontification:<mode>*" buffer.  The `delay-mode-hooks' macro
  ;; only binds the variable buffer-locally, which does not survive the buffer
  ;; switch inside `org-src-font-lock-fontify-block'.  Binding its default value
  ;; suppresses all major-mode and `after-change-major-mode-hook' minor modes
  ;; (Flymake, Flyspell, Envrc, Symbol-Overlay, Corfu, etc.) and prevents
  ;; `bash-ts-mode' from redirecting to `sh-mode' on every `sh' block under zsh.
  ;; Map generic `conf' blocks to `conf-unix' because `conf-mode' skips its
  ;; auto-dispatch when `delay-mode-hooks' is non-nil.
  (add-to-list 'org-src-lang-modes '("conf" . conf-unix))
  (defun +org-src-fontify-delay-mode-hooks-a (fn lang start end)
    "Fontify LANG between START and END with `delay-mode-hooks' defaulted to t."
    (let ((old (default-value 'delay-mode-hooks)))
      (unwind-protect
          (progn
            (setq-default delay-mode-hooks t)
            (funcall fn lang start end))
        (setq-default delay-mode-hooks old))))
  (advice-add 'org-src-font-lock-fontify-block :around #'+org-src-fontify-delay-mode-hooks-a)

  ;; Give custom blocks such as #+begin_question the usual block face,
  ;; skipping built-in Org block types before invoking `org-element-at-point'.
  (defconst +org-builtin-block-names
    '("center" "comment" "example" "export" "quote" "src" "verse")
    "Built-in Org block names handled natively and never `special-block's.")

  (defun +org-fontify-special-blocks (limit)
    "Add `org-block' to special block contents found before LIMIT."
    (let ((case-fold-search t))
      (while (re-search-forward "^[ \t]*#\\+begin_\\(\\S-+\\)" limit t)
        (unless (member (downcase (match-string-no-properties 1))
                        +org-builtin-block-names)
          (let ((block (save-excursion
                         (beginning-of-line)
                         (org-element-at-point))))
            (when (eq (org-element-type block) 'special-block)
              (when-let* ((begin (org-element-property :contents-begin block))
                          (end (org-element-property :contents-end block)))
                (add-face-text-property begin end 'org-block t)))))))
    nil)
  (font-lock-add-keywords 'org-mode '((+org-fontify-special-blocks)) 'append)

  ;; Keep drawer and block delimiter faces compact after theme loading.
  (dolist (face '(org-drawer org-meta-line org-block-begin-line org-block-end-line))
    (set-face-attribute face nil :inherit 'font-lock-comment-face)
    (set-face-attribute face nil :height 0.85))

  ;; Cycle the visible parent heading when point is in or just past folded text.
  (defun +org-cycle-visible-heading ()
    "Cycle the visible parent heading at either edge of a folded subtree."
    (when-let* ((folded-region (or (org-fold-get-region-at-point 'headline)
                                   (and (> (point) (point-min))
                                        (org-fold-get-region-at-point
                                         'headline (1- (point)))))))
      (goto-char (car folded-region))
      (org-back-to-heading t)
      (org-cycle)
      t))
  (add-hook 'org-cycle-tab-first-hook #'+org-cycle-visible-heading)

  ;; Better Org Latex Preview
  (setq org-latex-preview-process-default 'dvisvgm
        org-highlight-latex-and-related '(latex))
  (plist-put org-latex-preview-appearance-options :scale 1.2)
  ;; Let LaTeX and Typst previews show the surrounding face's background.
  (plist-put org-latex-preview-appearance-options :background "Transparent")

  ;; Allow CJK characters and full-width punctuation next to
  ;; emphasis markers.  Keep ASCII letters excluded to avoid
  ;; treating paths and identifiers as emphasis.
  (setq org-emphasis-regexp-components '("-[:space:]('\"{[:nonascii:]"
                                         "-[:space:].,:!?;'\")}\\[[:nonascii:]"
                                         "[:space:]"
                                         "."
                                         1))
  (org-set-emph-re 'org-emphasis-regexp-components org-emphasis-regexp-components))

;; `org-element' and its `org-persist' dependency need Org loaded first.
(use-package org-element
  :require-incrementally (org t))

;; [ob-mermaid] Generate Mermaid diagrams through Org Babel
(use-package ob-mermaid
  :straight t
  :after org
  :commands (org-babel-execute:mermaid)
  :init
  (with-eval-after-load 'org
    (org-babel-do-load-languages
     'org-babel-load-languages
     (append org-babel-load-languages '((mermaid . t)))))
  :config
  (let ((config (no-littering-expand-etc-file-name "mermaid/config.json")))
    (when (file-exists-p config)
      (setq ob-mermaid-default-config-file config))))

;; [ox]
(use-package ox
  :config
  (setq org-export-with-smart-quotes t
        org-html-validation-link nil
        org-latex-prefer-user-labels t))

;; [htmlize] Syntax highlighting for exported HTML source blocks
(use-package htmlize
  :straight t)

;; [org-typst-preview] Render native Typst formulae asynchronously.
(use-package org-typst-preview
  :straight (:host github :repo "roife/org-typst-preview")
  :after org
  :preface
  (defvar +org-typst-preview-max-buffer-size (* 256 1024)
    "Skip auto-enabling `org-typst-preview-mode' in buffers larger than this.")

  (defvar +org-typst-preview-tool-available 'unchecked
    "Cached availability of the Typst executable on `exec-path'.")

  (defun +org-typst-preview-mode-maybe-h ()
    "Enable `org-typst-preview-mode' when Typst is installed and buffer is modest."
    (when (eq +org-typst-preview-tool-available 'unchecked)
      (setq +org-typst-preview-tool-available
            (and (executable-find (or (bound-and-true-p org-typst-preview-executable)
                                      "typst"))
                 t)))
    (when (and (not (+hidden-buffer-p))
               +org-typst-preview-tool-available
               (< (buffer-size) +org-typst-preview-max-buffer-size))
      (org-typst-preview-mode 1)))
  :hook (org-mode . +org-typst-preview-mode-maybe-h)
  :config
  (setq org-typst-preview-scale 1.5
        org-typst-preview-image-directory
        (no-littering-expand-var-file-name "org/typst/")))

(provide 'init-emacs-org)
