;;; -*- lexical-binding: t -*-
;;; Mainly for speeding up startup time

;; Defer GC during startup, then restore sane runtime defaults later.
(setq gc-cons-threshold most-positive-fixnum
      gc-cons-percentage 1.0)
;; Restore when idle, so the first GC doesn't delay the first frame.
(add-hook 'emacs-startup-hook
          (lambda ()
            (run-with-idle-timer
             1 nil (lambda ()
                     (setq gc-cons-threshold (* 32 1024 1024)
                           gc-cons-percentage 0.2))))
          100)

;; Keep early startup quiet unless we're debugging init.
(setq jka-compr-verbose init-file-debug
      native-comp-async-report-warnings-errors init-file-debug
      native-comp-warning-on-missing-source init-file-debug
      native-comp-async-on-battery-power nil
      warning-suppress-types '((defvaralias) (lexical-binding))
      warning-inhibit-types '((files missing-lexbind-cookie)))

;; Larger process output buffer (mainly for LSP).
(setq read-process-output-max (* 4 1024 1024))

;; Batch jobs should pick up source files newer than their byte-code.
(setq load-prefer-newer noninteractive)

;; Case-insensitive pass over `auto-mode-alist' is time wasted.
(setq auto-mode-case-fold nil)

;; Avoid processing command-line option tables irrelevant to this frame type.
(unless (memq initial-window-system '(x pgtk))
  (setq command-line-x-option-alist nil))

;; `setopt' can load custom dependencies early for type checks. Keep it from
;; doing so during init; remove the advice on startup so interactive `setopt'
;; behaves normally afterwards.
(when (fboundp 'setopt--set)
  (define-advice setopt--set (:around (fn &rest args) inhibit-load-symbol -90)
    (let ((custom-load-recursion t))
      (apply fn args)))
  (add-hook 'emacs-startup-hook
            (lambda ()
              (advice-remove 'setopt--set 'setopt--set@inhibit-load-symbol))
            100))

;; `file-name-handler-alist' is consulted on each call to `require', `load', or
;; various file/io functions.  Clear it while starting (including daemon),
;; restore afterwards.
(unless (or noninteractive init-file-debug)
  (let ((old-value (default-toplevel-value 'file-name-handler-alist)))
    (put 'file-name-handler-alist 'initial-value (copy-sequence old-value))
    (set-default-toplevel-value 'file-name-handler-alist nil)
    (define-advice command-line-1 (:around (fn args-left) restore-file-name-handlers)
      (let ((file-name-handler-alist
             (if args-left (copy-sequence old-value) file-name-handler-alist)))
        (funcall fn args-left)))
    (add-hook 'emacs-startup-hook
              (lambda ()
                "Recover file name handlers and remove startup advice."
                (set-default-toplevel-value
                 'file-name-handler-alist
                 (delete-dups
                  (append (default-toplevel-value 'file-name-handler-alist)
                          old-value)))
                (advice-remove 'command-line-1 'command-line-1@restore-file-name-handlers))
              101)))

;; Skip VC backend detection until init-emacs-vcs has decided which backends to
;; keep; probing every backend on each file is wasted work during startup.
(setq vc-handled-backends nil)

;; Trim `load-suffixes' and `load-file-rep-suffixes' during startup (keeping
;; dynamic module suffixes), then restore their original values on startup hook.
(let ((orig-load-suffixes (copy-sequence load-suffixes))
      (orig-load-file-rep-suffixes (copy-sequence load-file-rep-suffixes)))
  (setq load-suffixes (delete-dups (delq nil (list ".elc" ".el" module-file-suffix)))
        load-file-rep-suffixes '(""))

  (defun +restore-load-suffixes-h ()
    "Restore original `load-suffixes' and `load-file-rep-suffixes' after startup."
    (setq load-suffixes orig-load-suffixes
          load-file-rep-suffixes orig-load-file-rep-suffixes)))

(add-hook 'emacs-startup-hook #'+restore-load-suffixes-h 100)

;; Inhibit implicit frame resizing (font changes must not resize the frame).
(setq frame-inhibit-implied-resize 'force)

;; Disable these before the first frame is drawn, so users do not have to
;; toggle the modes twice.  init-modeline enables the tab bar later to avoid
;; clipping the PGTK echo area.
(push '(tab-bar-lines . 0) default-frame-alist)
(push '(menu-bar-lines . 0) default-frame-alist)
(push '(tool-bar-lines . 0) default-frame-alist)
(push '(vertical-scroll-bars) default-frame-alist)
(push '(internal-border-width . 0) default-frame-alist)
(when (featurep 'ns)
  (push '(ns-transparent-titlebar . t) default-frame-alist))
(setq menu-bar-mode nil
      tool-bar-mode nil
      scroll-bar-mode nil
      tab-bar-mode nil)

;; Avoid toolbar setup work during startup. It is unnecessary while the toolbar
;; is disabled, and removing the override after init lets `tool-bar-mode'
;; reconstruct the toolbar if enabled interactively later.
(when (fboundp 'tool-bar-setup)
  (advice-add #'tool-bar-setup :override #'ignore)
  (add-hook 'after-init-hook
            (lambda () (advice-remove #'tool-bar-setup #'ignore))))

;; Name the frame so it can be picked by name (select-frame-by-name, window
;; manager switchers, and per-frame buffer grouping).
(add-hook 'after-init-hook (lambda () (set-frame-name "home")))

;; Inhibit startup screen & echo-area startup message.
(setq inhibit-startup-screen t
      inhibit-startup-buffer-menu t
      inhibit-x-resources t
      inhibit-default-init t
      initial-scratch-message nil
      initial-major-mode 'fundamental-mode)
(advice-add #'display-startup-echo-area-message :override #'ignore)

;; Suppress flashing at startup (keep redisplay/messages active under daemon,
;; batch mode, or --debug-init, and restore before other window-setup hooks).
(unless (or (daemonp) noninteractive init-file-debug)
  (setq-default inhibit-redisplay t
                inhibit-message t)
  (add-hook 'window-setup-hook
            (lambda ()
              (setq-default inhibit-redisplay nil
                            inhibit-message nil)
              (redraw-frame))
            -90))

;; Inhibit package.el initialization: straight owns the packages.
(setq package-enable-at-startup nil)
