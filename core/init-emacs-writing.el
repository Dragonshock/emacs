;;; -*- lexical-binding: t -*-

;; [visual-line-mode] Soft line-wrapping
(dolist (hook '(org-mode-hook markdown-ts-mode-hook))
  (add-hook hook #'visual-line-mode))

(use-package markdown-ts-mode
  :ensure nil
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
   ;; Keep headings unfolded on open; `'fold-headings' spawns dozens of
   ;; Tree-sitter parsers per file (~300ms overhead on warm opens).
   markdown-ts-default-folding nil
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

;; [md-babel] Execute Markdown fenced blocks through Org Babel
(use-package md-babel
  :vc (:url "https://github.com/roife/md-babel" :rev :newest)
  :hook (markdown-ts-mode . md-babel-mode))

;; [typst-ts-mode]
(use-package typst-ts-mode
  :vc (:url "https://codeberg.org/meow_king/typst-ts-mode" :rev :newest)
  :init
  (setq typst-ts-lsp-download-path
        (no-littering-expand-var-file-name "lsp/tinymist/tinymist"))
  (make-directory (file-name-directory typst-ts-lsp-download-path) t)
  :custom
  (typst-ts-watch-options '("--open")))

;; [auctex]
(use-package tex
  :ensure auctex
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
  :config
  (setq mermaid-output-format ".svg"))

;; [omd] Offline Markdown/Org live preview via bundled Go omd-server
(+package-vc-register
 '(omd :url "https://github.com/Dragonshock/emacs-omd"
       :shell-command "make build" :main-file "omd.el"))
(use-package omd
  :vc (:url "https://github.com/Dragonshock/emacs-omd"
      :shell-command "make build"
      :main-file "omd.el")
  :commands (omd-mode
             omd-open-in-webkit
             omd-open-in-browser
             omd-restart-server
             omd-stop-server)
  :custom
  ;; Prefer embedded xwidget-webkit in GUI Emacs; fall back to external browser otherwise
  (omd-preview-target 'auto)
  ;; Sync light/dark preview theme with the active Emacs frame
  (omd-theme 'emacs)
  ;; Keep cursor line synchronized with the preview scroll position
  (omd-sync-scroll t)
  ;; 80ms throttle + 100ms trailing debounce for smooth live updates while typing
  (omd-throttle-interval 0.08)
  (omd-debounce-delay 0.1))

(provide 'init-emacs-writing)
