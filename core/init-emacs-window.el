;;; -*- lexical-binding: t -*-

(defun +window-rotate-stacked-after-maximize-a (&rest _)
  (let* ((frame (selected-frame))
         (wins (window-list frame 'no-minibuf)))
    (when (and (eq (frame-parameter frame 'fullscreen) 'maximized)
               (= (length wins) 2)
               (window-combined-p (car wins) nil))
      (with-selected-frame frame
        (window-layout-rotate-anticlockwise (frame-root-window frame))))))
(advice-add 'toggle-frame-maximized :after #'+window-rotate-stacked-after-maximize-a)

;; [winner] Restore old window configurations
(use-package winner
  :commands (winner-undo winner-redo)
  :init
  (setq winner-dont-bind-my-keys t)
  (run-with-idle-timer 0.5 nil
                       (lambda ()
                         (unless (bound-and-true-p winner-mode)
                           (winner-mode 1))))
  :config
  (setq winner-boring-buffers
        '("*Completions*" "*Compile-Log*" "*inferior-lisp*" "*Fuzzy Completions*"
          "*Apropos*" "*Help*" "*cvs*" "*Buffer List*" "*Ibuffer*"
          "*esh command on file*")))

;; [display-buffer] Ephemeral windows open below, at half height.
(defconst +display-buffer-below-popup
  '((display-buffer-reuse-window display-buffer-in-direction)
    (direction . below)
    (window-height . 0.5)
    (window-parameters (+popup-window . t)))
  "Display action for ephemeral buffers: reuse a window, else split below.")

(defconst +display-buffer-popup-conditions
  '(or (major-mode . help-mode)
       (major-mode . compilation-mode)
       (major-mode . ibuffer-mode)
       (major-mode . flymake-diagnostics-buffer-mode)
       "\\`\\*Messages\\*\\'"
       "\\`\\*Compile-Log\\*\\'"
       "\\`\\*Completions\\*\\'"
       "\\`\\*Async Shell Command\\*\\'"
       "\\`\\*Apropos\\*\\'"
       "\\`\\*Backtrace\\*\\'"
       "\\`\\*Calendar\\*\\'"
       "\\`\\*Ibuffer\\*\\'"
       "\\`\\*Process List\\*\\'"
       "\\`\\*eldoc"
       "\\`Eshell-popup: "
       "\\`Ghostel-popup: ")
  "Buffers displayed as focus-stealing bottom popups.")

;; Popups take focus when they appear, matching the previous popup behavior.
(add-to-list 'display-buffer-alist
             (cons +display-buffer-popup-conditions
                   (append +display-buffer-below-popup
                           '((body-function . select-window)))))

;; `*Warnings*' is a background notification: same placement, no focus.
(add-to-list 'display-buffer-alist
             (cons "\\`\\*Warnings\\*\\'" +display-buffer-below-popup))

(use-package ibuffer
  :straight (:type built-in)
  :bind (("C-x C-b" . ibuffer)
         :map ibuffer-mode-map
         ("RET" . +ibuffer-visit-buffer))
  :hook (ibuffer-mode . +ibuffer-mode-setup-h)
  :init
  (setq ibuffer-human-readable-size t
        ibuffer-show-empty-filter-groups nil
        ibuffer-use-other-window t)
  :config
  (defun +ibuffer-mode-setup-h ()
    "Set up automatic refresh and compact lines in Ibuffer."
    (ibuffer-auto-mode 1)
    (setq-local truncate-lines t))

  (defun +ibuffer-visit-buffer ()
    "Visit the buffer at point, closing a popup Ibuffer window first."
    (interactive)
    (if (and (or (window-parameter nil 'window-side)
                 (window-parameter nil '+popup-window))
             (not (one-window-p t)))
        (let ((buffer (ibuffer-current-buffer t))
              (window (selected-window)))
          (delete-window window)
          (pop-to-buffer-same-window buffer))
      (ibuffer-visit-buffer))))

;; [ibuffer-project] Group buffers by project root or directory.
(use-package ibuffer-project
  :straight t
  :hook (ibuffer . +ibuffer-project-setup-h)
  :preface
  (defconst +ibuffer-special-filter-groups
    '(("Agenda"
       (derived-mode . org-agenda-mode))
      ("Telega"
       (or (mode . telega-chat-mode)
           (mode . telega-root-mode)
           (mode . telega-image-mode)
           (mode . telega-webpage-mode)
           (name . "^\\*Telegram")))
      ("Elfeed"
       (or (mode . elfeed-search-mode)
           (mode . elfeed-show-mode)))
      ("Eww"
       (or (mode . eww-mode)
           (mode . eww-bookmark-mode)
           (mode . eww-history-mode)
           (mode . eww-buffers-mode)
           (mode . eww-search-annotations-mode)))
      ("Xwidget"
       (mode . xwidget-webkit-mode))
      ("Help"
       (or (derived-mode . help-mode)
           (mode . apropos-mode)
           (mode . Info-mode)))
      ("Scratch"
       (name . "\\`\\*scratch\\*")))
    "Filter groups shown before project and temporary buffers.")

  (defun +ibuffer-project-filter-groups ()
    "Return special, project, and temporary Ibuffer filter groups."
    (let ((temporary-filter '(starred-name . "")))
      (append
       +ibuffer-special-filter-groups
       (mapcar
        (lambda (group)
          (list (car group)
                `(and ,(cadr group) (not ,temporary-filter))))
        (ibuffer-project-generate-filter-groups))
       `(("Temporary buffers" ,temporary-filter)))))

  (defun +ibuffer-project-setup-h ()
    "Refresh project groups and sort buffers by project-relative name."
    (setq ibuffer-filter-groups (+ibuffer-project-filter-groups)
          ibuffer-sorting-mode 'project-file-relative
          ibuffer-sorting-reversep nil
          ibuffer-last-sorting-mode 'project-file-relative)
    ;; `ibuffer-hook' runs after Ibuffer's initial update, so redisplay once
    ;; after rebuilding the dynamic project groups.
    (ibuffer-update nil t))

  :config
  (setq ibuffer-formats
        '((mark modified read-only locked " "
                (name 25 25 :left :elide) " "
                (size 9 -1 :right) " "
                (mode 16 16 :left :elide) " "
                project-file-relative)
          (mark " "
                (name 25 -1) " "
                project-file-relative))))

(provide 'init-emacs-window)
