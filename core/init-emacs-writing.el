;;; -*- lexical-binding: t -*-

;; [visual-line-mode] Soft line-wrapping
(add-hook! (org-mode-hook markdown-ts-mode-hook) #'visual-line-mode)

(use-package markdown-ts-mode
  :straight (:type built-in)
  :mode (("\\.md\\'" . markdown-ts-mode)
         ("\\.markdown\\'" . markdown-ts-mode))
  :init
  ;; Third-party `markdown-mode' is pulled in as a transitive dependency and its
  ;; autoloads prepend `markdown-mode' ahead of our `:mode' entries in
  ;; `auto-mode-alist'.  Remap file-activated `markdown-mode' back to built-in
  ;; `markdown-ts-mode' regardless of load order.
  (when (treesit-available-p)
    (add-to-list 'major-mode-remap-alist '(markdown-mode . markdown-ts-mode)))
  :config
  (setq-default markdown-ts-hide-markup t
                markdown-ts-inline-images t)
  (setq
   ;; Fold bodies on open, keep all heading levels visible
   markdown-ts-default-folding 'fold-headings
   ;; Highlight fenced code blocks with the embedded language's mode
   markdown-ts-fontify-code-blocks-natively t
   ;; TAB/newline run in the code block's language when point is inside it
   markdown-ts-enable-code-block-context-mode t
   ;; org-table-like editing/auto-align when point is in a pipe table
   markdown-ts-enable-table-mode t)

  ;; markdown-ts-mode gives all 6 heading levels the same face; inherit the
  ;; Org level faces instead so they differ and follow the current theme.
  ;; Load `org-faces' first so `org-level-1..6' exist even before Org loads,
  ;; and apply via `custom-set-faces' so interactive theme reloads keep them.
  (require 'org-faces)
  (apply #'custom-set-faces
         (cl-loop for i from 1 to 6
                  collect `(,(intern (format "markdown-ts-heading-%d" i))
                            ((t (:inherit ,(intern (format "org-level-%d" i))
                                          :weight unspecified)))))))

;; [emacs-preview] Offline Org/Markdown preview via built-in xwidget-webkit
(use-package emacs-preview
  :straight (:host github :repo "Dragonshock/emacs-preview" :files (:defaults "web"))
  :commands (emacs-preview-open
             emacs-preview-open-in-browser
             emacs-preview-toggle-toc
             emacs-preview-cycle-width
             emacs-preview-cycle-font-size
             emacs-preview-export-pdf
             emacs-preview-close)
  :custom
  (emacs-preview-theme 'auto))

;; [md-babel] Execute Markdown fenced blocks through Org Babel
(use-package md-babel
  :straight (:host github :repo "roife/md-babel")
  :hook (markdown-ts-mode . md-babel-mode))

;; [typst-ts-mode]
(use-package typst-ts-mode
  :straight (:host codeberg :repo "meow_king/typst-ts-mode")
  :init
  (setq typst-ts-lsp-download-path
        (no-littering-expand-var-file-name "lsp/tinymist/tinymist"))
  (make-directory (file-name-directory typst-ts-lsp-download-path) t)
  :custom
  (typst-ts-watch-options '("--open")))

;; [auctex]
(use-package tex
  :straight auctex
  :config
  (setq TeX-parse-self t             ; parse on load
        TeX-auto-save t              ; parse on save
        ;; Use hidden directories for AUCTeX files.
        TeX-auto-local ".auctex-auto"
        TeX-style-local ".auctex-style"
        TeX-source-correlate-mode t
        TeX-source-correlate-method 'synctex
        ;; Don't start the Emacs server when correlating sources.
        TeX-source-correlate-start-server nil
        ;; Automatically insert braces after sub/superscript in `LaTeX-math-mode'.
        TeX-electric-sub-and-superscript t
        ;; Just save, don't ask before each compilation.
        TeX-save-query nil))

(use-package mermaid-mode
  :straight t
  :config
  (setq mermaid-output-format ".svg"))

(provide 'init-emacs-writing)
