;;; -*- lexical-binding: t -*-

;; Keep the built-in `mode-line-format'; only override the position segment.
;; Default `mode-line-position' prints the scroll status before line:column.
;; Rewrite it as "(line,col)  pct" only.
(setq-default mode-line-position
              '((line-number-mode "(%l")
                (column-number-mode ",%c")
                (line-number-mode ")")
                "  "
                (-3 "%p")))

(setq-default header-line-format nil)

;; [tab-bar] Tab bar
(use-package tab-bar
  :ensure nil
  :hook (after-init . tab-bar-mode)
  :bind* (("M-t" . tab-new)
          ("M-q" . tab-close)
          ("M-<tab>" . tab-next)
          ("M-S-<tab>" . tab-previous)
          ("M-<backtab>" . tab-previous))
  :config
  (setq tab-bar-separator ""
        tab-bar-new-tab-choice "*scratch*"
        tab-bar-tab-name-truncated-max 20
        tab-bar-auto-width nil)
  (setopt tab-bar-close-button-show nil
            tab-bar-tab-hints t
            tab-bar-show 1
            tab-bar-select-tab-modifiers '(meta))

  ;; truncate for [tab name] and add count
  (setq tab-bar-tab-name-format-functions
        '(tab-bar-tab-name-format-hints
          tab-bar-tab-name-format-truncated
          (lambda (name &rest _) (concat " " name " "))
          tab-bar-tab-name-format-face))

  (setopt tab-bar-format '(tab-bar-format-tabs))

  (with-eval-after-load 'agent-shell-attention
    (add-to-list 'tab-bar-format 'agent-shell-attention-tab-bar-format))

  ;; WORKAROUND: fresh tab-bar for daemon/client frames (scoped to selected frame)
  (defun +refresh-tab-bar (&rest _)
    (tab-bar--update-tab-bar-lines (list (selected-frame)))
    (force-mode-line-update))
  (dolist (hook '(server-after-make-frame-hook window-setup-hook))
    (add-hook hook #'+refresh-tab-bar))
  (funcall #'+refresh-tab-bar))

(provide 'init-emacs-modeline)
