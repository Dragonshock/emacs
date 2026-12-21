;;; -*- lexical-binding: t -*-

;; [mode-line] Minimal content
;; Keep only what changes and is worth a glance: modified flag, buffer name,
;; line/column, VC branch, major mode, position percentage, plus appt reminders
;; (via `global-mode-string', which is now appt-only since battery is gone).
;; Dropped: input-method indicator, TRAMP "-", frame id, scroll status
;; (All/Top/Bot), project name, every minor-mode lighter, and the battery.
(setq-default mode-line-format
              '("%e"
                mode-line-front-space
                mode-line-modified
                " "
                mode-line-buffer-identification
                "  "
                mode-line-position
                (vc-mode vc-mode)
                "  "
                mode-name
                global-mode-string
                mode-line-end-spaces))

;; The default `mode-line-position' prints the scroll status before line:column.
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

  (defvar +tab-bar-telega-indicator-cache nil)
  (defvar +tab-bar-org-agenda-indicator-cache nil)

  (setopt tab-bar-format '((lambda () +tab-bar-org-agenda-indicator-cache)
                             (lambda () +tab-bar-telega-indicator-cache)
                             tab-bar-format-tabs))

  (with-eval-after-load 'agent-shell-attention
    (add-to-list 'tab-bar-format 'agent-shell-attention-tab-bar-format))

  (with-eval-after-load 'appt
    (defun +tab-bar-org-agenda-indicator-update (&rest _)
      (let* ((count (length appt-time-msg-list))
             (notification (and appt-mode-string (cadar appt-time-msg-list)))
             (preview (and notification
                           (truncate-string-to-width notification 24 nil nil "…")))
             (text (propertize (format " %d%s " count
                                       (if preview (concat " " preview) ""))
                               'face 'font-lock-keyword-face))
             (new `((tab-bar-org-agenda menu-item ,text
                                        (lambda ()
                                          (interactive)
                                          (org-agenda-list nil nil 'day))))))
        (unless (equal-including-properties new +tab-bar-org-agenda-indicator-cache)
          (setq +tab-bar-org-agenda-indicator-cache new)
          (force-mode-line-update t))))
    (dolist (target '(appt-check org-agenda-to-appt))
      (advice-add target :after #'+tab-bar-org-agenda-indicator-update))
    (+tab-bar-org-agenda-indicator-update))

  (with-eval-after-load 'telega
    (defun +tab-bar-telega-indicator-update (&rest _)
      "Update the cached Telega status in the tab bar."
      ;; 只读 `unread_unmuted_count'，不再为每个未读事件遍历全部 chat
      ;; 并跑两次 `telega-filter-chats'（上游 telega-core.el 的
      ;; `telega-chats-list' 是 hash-table-values，O(N) 分配）。
      ;; `online-p' 可能为符号 `unknown'（`frame-focus-state' 返回值），
      ;; 而 `:inverse-video' 只接受 t/nil，故先强制成布尔。
      ;; `telega-kill-hook' 触发时 server 已断开，此时把缓存清为 nil 以移除残留角标。
      (let ((new (when (and (featurep 'telega)
                            (telega-server-live-p))
                   (let* ((online-p (funcall telega-online-status-function))
                          (count (or (plist-get telega--unread-chat-count :unread_unmuted_count) 0))
                          (text (propertize (concat " T" (unless (zerop count) (number-to-string count)) " ")
                                            'face `(:inherit font-lock-keyword-face :inverse-video ,(and online-p t)))))
                     `((tab-bar-telega menu-item ,text telega
                                       :help "Open Telega"))))))
        ;; `equal' ignores text properties, and the online indicator
        ;; lives only in the face (:inverse-video); compare properties
        ;; too or online flips get skipped.  Keep the lambda in the
        ;; cache as a data list: a closure would make `equal' degrade
        ;; to `eq' and the guard would silently always refresh.
        (unless (equal-including-properties new +tab-bar-telega-indicator-cache)
          (setq +tab-bar-telega-indicator-cache new)
          (force-mode-line-update t))))
    (dolist (target '(telega--on-updateUnreadChatCount
                      telega--on-updateChatUnreadMentionCount
                      telega--on-updateChatUnreadReactionCount))
      (advice-add target :after #'+tab-bar-telega-indicator-update))

    (dolist (hook '(telega-ready-hook
                     telega-chats-fetched-hook
                     telega-kill-hook
                     telega-online-status-hook))
      (add-hook hook #'+tab-bar-telega-indicator-update)))

  ;; WORKAROUND: fresh tab-bar for daemon/client frames (scoped to selected frame)
  (defun +refresh-tab-bar (&rest _)
    (tab-bar--update-tab-bar-lines (list (selected-frame)))
    (force-mode-line-update))
  (dolist (hook '(server-after-make-frame-hook window-setup-hook))
    (add-hook hook #'+refresh-tab-bar))
  (funcall #'+refresh-tab-bar))

(provide 'init-emacs-modeline)
