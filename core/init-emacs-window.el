;;; -*- lexical-binding: t -*-

(defadvice! +window-rotate-stacked-after-maximize-a (&rest _)
  :after #'toggle-frame-maximized
  (let* ((frame (selected-frame))
         (wins (window-list frame 'no-minibuf)))
    (when (and (eq (frame-parameter frame 'fullscreen) 'maximized)
               (= (length wins) 2)
               (window-combined-p (car wins) nil))
      (with-selected-frame frame
        (window-layout-rotate-anticlockwise (frame-root-window frame))))))

;; [ace-window] Add number for each window
(use-package ace-window
  :straight t
  :custom-face
  (aw-leading-char-face ((t (:inherit font-lock-keyword-face :bold t :height 3.0))))
  (aw-minibuffer-leading-char-face ((t (:inherit font-lock-keyword-face :bold t :height 1.0))))
  :preface
  (defun +aw--select-window (number)
    "Select the window labeled NUMBER."
    (require 'ace-window)
    (aw-update)
    (let* ((aw-ignore-on nil)
           (aw-ignore-current nil)
           (ignore-window-parameters t)
           (win (seq-find (lambda (win)
                            (equal (window-parameter win 'ace-window-path)
                                   (number-to-string number)))
                          (aw-window-list))))
      (cond
       ((eq win (selected-window)) nil)
       (win (aw-switch-to-window win))
       (t (message "No specified window: %d" number)))))
  :init
  (dotimes (n 9)
    (let ((num (1+ n)))
      (bind-key (format "C-%d" num)
                (lambda ()
                  (interactive)
                  (+aw--select-window num)))))
  :config
  (setq aw-scope 'global
        aw-background nil
        aw-ignore-current t))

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

;; [popper] Enforce rules for popup windows like *Help*
(use-package popper
  :straight t
  :bind (:map popper-mode-map
              ("C-M-<tab>"   . popper-cycle)
              ("M-`" . popper-toggle-type))
  :hook (emacs-startup . popper-mode)
  :init
  (defvar +popper-reference-buffers-no-select '("\\*Warnings\\*")
    "Popup buffers that should be displayed without being selected.")
  (setq popper-reference-buffers
        `("\\*Messages\\*"
          "Output\\*$" "\\*Pp Eval Output\\*$"
          "\\*Compile-Log\\*"
          "\\*Completions\\*"
          "\\*Async Shell Command\\*"
          "\\*Apropos\\*"
          "\\*Backtrace\\*"
          "\\*Calendar\\*"
          "\\*Finder\\*"
          ;; `ibuffer' displays the buffer before enabling `ibuffer-mode',
          ;; so the first display has to match by name.
          "^\\*Ibuffer\\*$"
          "\\*Kill Ring\\*"

          bookmark-bmenu-mode
          comint-mode
          compilation-mode
          ibuffer-mode
          help-mode
          tabulated-list-mode
          Buffer-menu-mode
          flymake-diagnostics-buffer-mode

          "^\\*Process List\\*" process-menu-mode

          ;; `+eshell-toggle' displays this buffer before `eshell-mode'
          ;; is active, so the first display has to match by name.
          "^Eshell-popup: .*$" eshell-mode
          "^\\*shell.*\\*.*$"  shell-mode
          "^\\*terminal.*\\*.*$" term-mode
          "^\\*eldoc.*\\*.*$"

          "\\*[Wo]*Man.*\\*$"
          "\\*ert\\*$"
          "\\*gud-debug\\*$"
          "\\*vc-.*\\*$"
          "^\\*macro expansion\\**"
          reb-mode

          "\\*Agenda Commands\\*" "\\*Org Select\\*" "\\*Capture\\*" "^CAPTURE-.*\\.org*"
          "\\*Graphviz Preview: .*\\*"

          (lambda (buf)
            (and (boundp 'gptel-mode)
                 (buffer-local-value 'gptel-mode buf)))
          ghostel-mode

          (lambda (buffer)
            (with-current-buffer buffer
              (and (derived-mode-p 'compilation-mode)
                   (not (derived-mode-p 'grep-mode)))))
          ,@+popper-reference-buffers-no-select))
  :config
  ;; mode-line indicator
  (setq popper-mode-line
        '(:eval `(:propertize " POP |"
                              face (:inherit +mode-line-meta-face
                                             :inverse-video ,(mode-line-window-selected-p)))))

  ;; Enable indicator in minibuffer
  (popper-echo-mode 1)

  ;; HACK: close popper in the selected frame with `C-g'
  (defadvice! +popper-close-window-hack (&rest _)
    :before #'keyboard-quit
    (when (and (called-interactively-p 'interactive)
               (not (region-active-p))
               popper-open-popup-alist)
      (when-let* ((entry (seq-find
                          (lambda (pair)
                            (and (window-live-p (car pair))
                                 (eq (window-frame (car pair)) (selected-frame))))
                          popper-open-popup-alist))
                  (window (car entry)))
        (unless (one-window-p t)
          (ignore-errors (delete-window window))))))

  ;; Display popups below, selecting them unless in `+popper-reference-buffers-no-select'.
  (defun +popper-smart-popup (buffer &optional alist)
    (let ((window (or (display-buffer-reuse-window buffer alist)
                      (display-buffer-in-direction
                       buffer
                       (append alist '((direction . below)
                                       (window-height . 0.5)))))))
      (when (and (window-live-p window)
                 (not (buffer-match-p `(or ,@+popper-reference-buffers-no-select) buffer)))
        (select-window window))
      window))
  (setq popper-display-function #'+popper-smart-popup))

;; [zoom] Managing the window sizes automatically
(use-package zoom
  :straight t
  :init
  (add-hook! vundo-mode-hook
    (defun +zoom-fix-window-size-h ()
      (setq-local window-size-fixed t)))

  (add-hook! ediff-mode-hook
    (defun +zoom-fix-window-height-h ()
      (setq-local window-size-fixed 'height)))
  :hook (window-setup . zoom-mode)
  :config
  (setq zoom-minibuffer-preserve-layout nil
        zoom-ignored-major-modes '(ediff-mode vundo-mode minibuffer-mode)))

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
                 (memq (bound-and-true-p popper-popup-status) '(popup user-popup)))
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
