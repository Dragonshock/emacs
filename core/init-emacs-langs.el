;;; -*- lexical-binding: t -*-
;; Langs
(use-package cc-mode
  :ensure nil
  :config
  (setq c-basic-offset 4)
  (c-set-offset 'case-label '+))

(use-package c-ts-mode
  :ensure nil
  :config
  (setq c-ts-indent-offset 4))

(use-package csv-mode
  )

(use-package rainbow-csv
  :vc (:url "https://github.com/emacs-vs/rainbow-csv" :rev :newest)
  :hook ((csv-mode tsv-mode) . rainbow-csv-mode))

(use-package fish-mode
  )

(use-package js
  :ensure nil
  :config
  (setq js-indent-level 2))

(use-package css-mode
  :ensure nil
  :config
  (setq css-indent-offset 2))

(use-package jupyter-notebook
  :vc (:url "https://github.com/roife/jupyter.el" :rev :newest)
  :mode ("\\.ipynb\\'" . jupyter-notebook-mode)
  :commands jupyter-notebook-new
  :custom
  (jupyter-notebook-formula-scale 2.0))

;; [nix]
(use-package nix-mode
  :mode "\\.nix\\'")

;; [graphviz-dot]
(use-package graphviz-dot-mode
  :config
  (setq graphviz-dot-indent-width 4))

;; Major mode for editing web templates
(use-package web-mode
  :mode ("\\.[px]?html?\\'"
         "\\.\\(?:tpl\\|blade\\)\\(?:\\.php\\)?\\'"
         "\\.erb\\'"
         "\\.[lh]?eex\\'"
         "\\.jsp\\'"
         "\\.as[cp]x\\'"
         "\\.ejs\\'"
         "\\.hbs\\'"
         "\\.mustache\\'"
         "\\.svelte\\'"
         "\\.twig\\'"
         "\\.jinja2?\\'"
         "\\.eco\\'"
         "wp-content/themes/.+/.+\\.php\\'"
         "templates/.+\\.php\\'")
  :config
  (setq
   web-mode-markup-indent-offset 2
   web-mode-css-indent-offset 2
   web-mode-code-indent-offset 2
   web-mode-enable-html-entities-fontification t
   web-mode-auto-close-style 1))

;; [treesit]
(use-package treesit
  :ensure nil
  :when (treesit-available-p)
  :init
  ;; Native `setopt' loads `treesit' (via `custom-load-symbol') to reach the
  ;; defcustom's `:set' handler.  In Emacs 31.1 `treesit-major-mode-remap-alist'
  ;; is already available, so install all remappings immediately (including for
  ;; files passed on the CLI).
  (setopt treesit-enabled-modes t
            treesit-auto-install-grammar 'always)
  (when (boundp 'treesit-major-mode-remap-alist)
    (dolist (m treesit-major-mode-remap-alist)
      (add-to-list 'major-mode-remap-alist m)))
  :config
  ;; Re-run via `treesit-enabled-modes' `:set' handler once `treesit' actually
  ;; loads so any dynamically registered remappings are picked up too.
  (setopt treesit-enabled-modes t
            treesit-auto-install-grammar 'always))

(provide 'init-emacs-langs)
