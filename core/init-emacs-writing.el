;;; -*- lexical-binding: t -*-

;; [visual-fill-column] Center text in markdown and org
(use-package visual-fill-column
  :straight t
  :config
  (setq-default visual-fill-column-center-text t))

;; [visual-line-mode] Soft line-wrapping
(add-hook! (org-mode-hook markdown-ts-mode-hook) #'visual-line-mode)

;; [pangu] Add pangu spaces
(use-package pangu-spacing
  :straight t)

(use-package markdown-ts-mode
  :straight (:type built-in)
  :mode (("\\.md\\'" . markdown-ts-mode)
         ("\\.markdown\\'" . markdown-ts-mode))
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
  (dotimes (i 6)
    (set-face-attribute (intern (format "markdown-ts-heading-%d" (1+ i))) nil
                        :inherit (intern (format "org-level-%d" (1+ i)))
                        :weight 'unspecified)))

;; [etaf-md] Markdown reading view on ETAF/Ebox
;; Upstream's read-only projection (emacs-taf/etaf) keeps every framework
;; package as packages/<pkg>/<pkg>.el plus packages/<pkg>/lisp/*.el, with no
;; lisp/ at the repository root, so the default :files matches nothing. These
;; two globs pull the entry file and its implementation files into the build
;; root; upstream's entry files look for a lisp/ sub-directory beside them and
;; fall back to the flattened layout when it is absent.
;; All seven recipes share one :repo, so straight derives the same :local-repo
;; "etaf" and clones the projection once. etaf-doc and etaf-media are hard
;; requirements of etaf-md and must be registered and built before it.
;; etaf-install provides the native-module installer (etaf-install-native /
;; etaf-install-doctor); the module itself never goes through straight.  The
;; two native/manifest.json files are copied into the build tree (the sub-list
;; keeps the "native" directory) so the installer can discover them.
(dolist (recipe '((ecss :type git :host github :repo "emacs-taf/etaf"
                       :files ("packages/ecss/*.el" "packages/ecss/lisp/*.el"))
                  (ebox :type git :host github :repo "emacs-taf/etaf"
                        :files ("packages/ebox/*.el" "packages/ebox/lisp/*.el"))
                  (etaf-ui :type git :host github :repo "emacs-taf/etaf"
                           :files ("packages/etaf-ui/*.el" "packages/etaf-ui/lisp/*.el"))
                  (etaf :type git :host github :repo "emacs-taf/etaf"
                        :files ("packages/etaf/*.el" "packages/etaf/lisp/*.el"))
                  (etaf-doc :type git :host github :repo "emacs-taf/etaf"
                            :files ("packages/etaf-doc/*.el" "packages/etaf-doc/lisp/*.el"
                                    ("native" "packages/etaf-doc/native/manifest.json")))
                  (etaf-media :type git :host github :repo "emacs-taf/etaf"
                              :files ("packages/etaf-media/*.el" "packages/etaf-media/lisp/*.el"
                                      ("native" "packages/etaf-media/native/manifest.json")))
                  (etaf-install :type git :host github :repo "emacs-taf/etaf"
                                :files ("packages/etaf-install/*.el" "packages/etaf-install/lisp/*.el"))))
  (straight-register-package recipe))
(dolist (package '(ecss ebox etaf-ui etaf etaf-doc etaf-media etaf-install))
  (straight-use-package package))

(use-package etaf-md
  ;; Upstream 0.3.19 dropped scripts/mermaid-render.mjs; Mermaid and MathJax
  ;; now go through etaf-doc's QuickJS native module, so :defaults suffices.
  :straight (:host github :repo "emacs-taf/etaf-md" :files (:defaults))
  :commands (etaf-md-open etaf-md-preview)
  :config
  ;; 'auto: derive page colors from the active frame's faces, paint no page
  ;; background (also: dark / light / sepia)
  (setq etaf-md-theme 'auto))

;; [md-babel] Execute Markdown fenced blocks through Org Babel
(use-package md-babel
  :straight (:host github :repo "roife/md-babel")
  :hook (markdown-ts-mode . md-babel-mode))

;; [typst-ts-mode]
(use-package typst-ts-mode
  :straight (:host sourcehut :repo "meow_king/typst-ts-mode")
  :init
  (setq typst-ts-lsp-download-path
        (no-littering-expand-var-file-name "lsp/tinymist/tinymist"))
  (make-directory (file-name-directory typst-ts-lsp-download-path) t)
  :custom
  (typst-ts-watch-options "--open"))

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

;; [cdlatex]
(use-package cdlatex
  :straight t)

;; [reftex]
(use-package reftex
  :straight (:type built-in))

(use-package mermaid-mode
  :straight t
  :config
  (setq mermaid-output-format ".svg"))

(provide 'init-emacs-writing)
