;;; -*- lexical-binding: t -*-

;; [hl-line] Highlight current line
(use-package hl-line
  :ensure nil
  :hook (after-init . global-hl-line-mode)
  :config
  (setq hl-line-sticky-flag nil
        ;; Highlight starts from EOL, to avoid conflicts with other overlays
        hl-line-range-function (lambda () (cons (line-end-position)
                                                (line-beginning-position 2)))))

;; [whitespace] Show visualize TAB, (HARD) SPC, newline
(use-package whitespace
  :ensure nil
  :hook ((prog-mode conf-mode yaml-ts-mode) . whitespace-mode)
  :config
  ;; only show bad whitespace
  (setq whitespace-style
        '(face trailing empty indentation space-before-tab space-after-tab)))

;; [display-fill-column-indicator] Show a line at 80 char
(use-package display-fill-column-indicator
  :ensure nil
  :hook (prog-mode . display-fill-column-indicator-mode))

;; [rainbow-mode] Colorize color names in buffers
(use-package rainbow-mode
  :bind (:map help-mode-map
              ("r" . rainbow-mode))
  :hook ((html-mode mhtml-ts-mode css-mode css-ts-mode) . rainbow-mode))

;; [hl-todo] Highlight TODO and similar keywords in comments and strings
(use-package hl-todo
  :custom-face
  (hl-todo ((t (:inherit default :height 0.9 :width condensed :weight bold :inverse-video t))))
  :hook (((prog-mode conf-mode yaml-ts-mode) . hl-todo-mode))
  :config
  (defface +hl-todo-error-face
    '((t (:inherit (error hl-todo))))
    "Frame-adaptive face for error-level `hl-todo' keywords."
    :group 'hl-todo)
  (defface +hl-todo-warning-face
    '((t (:inherit (warning hl-todo))))
    "Frame-adaptive face for warning-level `hl-todo' keywords."
    :group 'hl-todo)
  (defface +hl-todo-success-face
    '((t (:inherit (success hl-todo))))
    "Frame-adaptive face for progress/done `hl-todo' keywords."
    :group 'hl-todo)
  (defface +hl-todo-accent-face
    '((t (:inherit (font-lock-type-face hl-todo))))
    "Frame-adaptive face for accent `hl-todo' keywords."
    :group 'hl-todo)

  (setq hl-todo-require-punctuation t
        hl-todo-highlight-punctuation ":")
  ;; Use face symbols rather than single-theme hex strings so `hl-todo' and
  ;; `magit-todos' adapt per-frame across GUI (light) and TTY (dark).
  (setopt hl-todo-keyword-faces
          '(("TODO"       . +hl-todo-error-face)
            ("FIXME"      . +hl-todo-error-face)
            ("FAIL"       . +hl-todo-error-face)
            ("BUG"        . +hl-todo-error-face)
            ("DEFECT"     . +hl-todo-error-face)
            ("ISSUE"      . +hl-todo-error-face)
            ("XXX+"       . +hl-todo-error-face)
            ("HOLD"       . +hl-todo-warning-face)
            ("DONT"       . +hl-todo-warning-face)
            ("NOTE"       . +hl-todo-warning-face)
            ("KLUDGE"     . +hl-todo-warning-face)
            ("HACK"       . +hl-todo-warning-face)
            ("TEMP"       . +hl-todo-warning-face)
            ("WORKAROUND" . +hl-todo-warning-face)
            ("TRICK"      . +hl-todo-warning-face)
            ("PROG"       . +hl-todo-success-face)
            ("OKAY"       . +hl-todo-success-face)
            ("DONE"       . +hl-todo-success-face)
            ("REVIEW"     . +hl-todo-success-face)
            ("DEPRECATED" . +hl-todo-success-face)
            ("NEXT"       . +hl-todo-accent-face)
            ("THEM"       . +hl-todo-accent-face))))

;; [pulse] Highlight line after jumps
(use-package pulse
  :ensure nil
  :custom-face
  (pulse-highlight-start-face ((t (:inherit region :background unspecified))))
  (pulse-highlight-face ((t (:inherit region :background unspecified :extend t))))
  :hook (((xref-after-jump imenu-after-jump) . +recenter-and-pulse)
         ((bookmark-after-jump magit-diff-visit-file next-error) . +recenter-and-pulse-line))
  :bind (("M-SPC" . +pulse-line))
  :init
  (setq pulse-delay 0.2
        pulse-iterations 1)

  (defun +pulse-line ()
    "Pulse the current line."
    (interactive)
    (pulse-momentary-highlight-one-line (point)))

  (defun +recenter-and-pulse (&rest _)
    "Recenter and pulse the region or the current line."
    (recenter)
    (require 'xref)
    (xref-pulse-momentarily))
  (dolist (target '(pop-to-mark-command pop-global-mark))
    (advice-add target :after #'+recenter-and-pulse))

  (defun +recenter-and-pulse-line (&rest _)
    "Recenter and pulse the current line."
    (recenter)
    (+pulse-line))
  (advice-add 'compile-goto-error :after #'+recenter-and-pulse-line)

  ;; Pulse only in current window
  (defun +pulse-window-local-a (fn &rest args)
    (let ((window (selected-window)))
      (prog1 (apply fn args)
        (when (overlayp pulse-momentary-overlay)
          (overlay-put pulse-momentary-overlay 'window window)))))
  (advice-add 'pulse-momentary-highlight-region :around #'+pulse-window-local-a))

(provide 'init-emacs-highlight)
