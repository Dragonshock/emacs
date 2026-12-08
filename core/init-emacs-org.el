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
  :init
  (setq org-modules '(org-habit)
        org-directory (file-truename "~/org/"))
  :custom-face
  (org-quote ((t (:inherit org-block-begin-line))))
  :hook ((org-babel-after-execute . org-link-preview-refresh)
         (org-mode . org-latex-preview-mode)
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
   org-pretty-entities nil
   org-ellipsis "…"
   org-hide-emphasis-markers nil
   org-link-descriptive nil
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
  (defun +org-file-link-face (path)
    "Use a warning face for a missing local Org file link at PATH."
    (if (or (file-remote-p path)
            (file-exists-p (expand-file-name (org-link-unescape path))))
        'org-link
      '(warning org-link)))
  (org-link-set-parameters "file" :face #'+org-file-link-face)

  (keymap-set org-src-mode-map "C-c C-c" #'org-edit-src-exit)

  ;; Give custom blocks such as #+begin_question the usual block face.
  (defun +org-fontify-special-blocks (limit)
    "Add `org-block' to special block contents found before LIMIT."
    (let ((case-fold-search t))
      (while (re-search-forward "^[ \t]*#\\+begin_\\S-+" limit t)
        (let ((block (save-excursion
                       (beginning-of-line)
                       (org-element-at-point))))
          (when (eq (org-element-type block) 'special-block)
            (when-let* ((begin (org-element-property :contents-begin block))
                        (end (org-element-property :contents-end block)))
              (add-face-text-property begin end 'org-block t))))))
    nil)
  (font-lock-add-keywords 'org-mode '((+org-fontify-special-blocks)) 'append)

  ;; Keep drawer and block delimiter faces compact after theme loading.
  (dolist (face '(org-drawer org-meta-line org-block-begin-line org-block-end-line))
    (set-face-attribute face nil :inherit 'font-lock-comment-face)
    (set-face-attribute face nil :height 0.85))

  ;; Cycle the visible parent heading when point is in or just past folded text.
  (add-hook! org-cycle-tab-first-hook
    (defun +org-cycle-visible-heading ()
      "Cycle the visible parent heading at either edge of a folded subtree."
      (when-let* ((folded-region (or (org-fold-get-region-at-point 'headline)
                                     (and (> (point) (point-min))
                                          (org-fold-get-region-at-point
                                           'headline (1- (point)))))))
        (goto-char (car folded-region))
        (org-back-to-heading t)
        (org-cycle)
        t)))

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

;; [org-appear] Make invisible parts of Org elements appear visible.
;; `init-modal' is not loaded, so this does not depend on Meow.
(use-package org-appear
  :straight t
  :commands (org-appear-mode)
  :config
  (setq org-appear-autosubmarkers t
        org-appear-autoentities t
        org-appear-autokeywords t
        org-appear-autolinks t
        org-appear-inside-latex t
        org-appear-delay 0.1
        org-appear-trigger 'always)

  ;; Match `org-emphasis-regexp-components' ([:nonascii:] + 1-newline bound)
  ;; inside `org-appear' without altering global `org-element' parsing.
  (defvar +org-appear--allow-nonascii-emphasis nil
    "Non-nil inside `org-appear' so `org-element' matches CJK emphasis boundaries.")

  (defadvice! +org-appear-enable-nonascii-a (fn &rest args)
    :around '(org-appear--post-cmd
              org-appear--pre-cmd
              org-appear--show-with-lock
              org-appear-mode
              org-appear-manual-stop)
    (let ((+org-appear--allow-nonascii-emphasis t))
      (apply fn args)))

  (defadvice! +org-element--parse-generic-emphasis-nonascii-a (fn mark type)
    :around #'org-element--parse-generic-emphasis
    (if (not +org-appear--allow-nonascii-emphasis)
        (funcall fn mark type)
      (save-excursion
        (let ((origin (point))
              (limit (save-excursion (forward-line 2) (point))))
          (unless (bolp) (forward-char -1))
          (let ((opening-re
                 (rx-to-string
                  `(seq (or line-start (any space ?- ?\( ?\' ?\" ?\{ nonascii))
                        ,mark
                        (not space)))))
            (when (looking-at-p opening-re)
              (goto-char (1+ origin))
              (let ((closing-re
                     (rx-to-string
                      `(seq
                        (not space)
                        (group ,mark)
                        (or (any space ?- ?. ?, ?\; ?: ?! ?? ?\' ?\" ?\) ?\} ?\\ ?\[ nonascii)
                            line-end)))))
                (when (re-search-forward closing-re limit t)
                  (let ((closing (match-end 1)))
                    (goto-char closing)
                    (let* ((post-blank (skip-chars-forward " \t"))
                           (contents-begin (1+ origin))
                           (contents-end (1- closing)))
                      (org-element-create
                       type
                       (append
                        (list :begin origin
                              :end (point)
                              :post-blank post-blank)
                        (if (memq type '(code verbatim))
                            (list :value
                                  (org-element-deferred-create
                                   t #'org-element--substring
                                   (- contents-begin origin)
                                   (- contents-end origin)))
                          (list :contents-begin contents-begin
                                :contents-end contents-end))))))))))))))

  ;; Default Org buffers show raw markup; conceal emphasis/entities/links only
  ;; while `org-appear-mode' is active in the buffer.
  (defadvice! +org-appear-sync-conceal-a (fn &rest args)
    :around #'org-appear-mode
    (let* ((arg (car args))
           (enable (if (or (null arg) (eq arg 'toggle))
                       (not org-appear-mode)
                     (> (prefix-numeric-value arg) 0))))
      ;; Must be set BEFORE `org-appear-mode' calls `org-appear--set-elements'.
      (if enable
          (setq-local org-hide-emphasis-markers t
                      org-pretty-entities t
                      org-link-descriptive t)
        (dolist (v '(org-hide-emphasis-markers org-pretty-entities org-link-descriptive))
          (kill-local-variable v)))
      (unwind-protect
          (apply fn args)
        (let ((active (bound-and-true-p org-appear-mode)))
          (unless active
            (dolist (v '(org-hide-emphasis-markers org-pretty-entities org-link-descriptive))
              (kill-local-variable v)))
          (when (derived-mode-p 'org-mode)
            (org-restart-font-lock)
            (unless (or active font-lock-mode)
              (save-restriction
                (widen)
                (decompose-region (point-min) (point-max))))))))))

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
  :require-incrementally t
  :after org
  :hook (org-mode . org-typst-preview-mode)
  :config
  (setq org-typst-preview-scale 1.5
        org-typst-preview-image-directory
        (no-littering-expand-var-file-name "org/typst/")))

(provide 'init-emacs-org)
