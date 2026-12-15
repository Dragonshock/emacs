;;; -*- lexical-binding: t -*-

(use-package no-littering
  :straight t
  :demand t
  :config
  ;; The existing configuration enables backups and auto-save.  This moves
  ;; them under `var/' as well.
  (no-littering-theme-backups))

(setq-default
 ;; Files
 ;; [lockfile]
 create-lockfiles nil
 ;; [backup]
 vc-make-backup-files t
 version-control t
 backup-by-copying t
 delete-old-versions t
 kept-new-versions 6
 ;; [auto-save]
 auto-save-include-big-deletions t ; Don't auto-disable auto-save after deleting big chunks.

 ;; Disable [bidirectional text] scanning for a modest performance
 ;; Will improve long line display performance
 bidi-inhibit-bpa t
 bidi-paragraph-direction 'left-to-right
 bidi-display-reordering nil

 ;; smaller threshold to improve long line performance
 long-line-threshold 1000
 large-hscroll-threshold 1000
 syntax-wholeline-max 1000

 ;; [Wrapping] words at whitespace, but do not wrap by default
 ;; Wrap words at whitespace, rather than in the middle of a word.
 word-wrap t
 ;; don't do any wrapping by default since it's expensive
 truncate-lines t
 truncate-partial-width-windows nil

 ;; Always follow link when visiting a [symbolic link]
 find-file-visit-truename t
 vc-follow-symlinks t

 ;; Case insensitive completion
 read-buffer-completion-ignore-case t
 read-file-name-completion-ignore-case t

 ;; disable [bell] completely
 ring-bell-function 'ignore

 ;; Disable copy region blink
 copy-region-blink-delay 0
 delete-pair-blink-delay 0

 ;; set [fill column] indicator to 80
 fill-column 80

 ;; [tab]
 ;; Make `tabify' only affect indentation
 tabify-regexp "^\t* [ \t]+"
 ;; Indent with 4 space by default
 indent-tabs-mode nil
 tab-width 4

 ;; Sentence end
 sentence-end "\\([。！？]\\|……\\|[.?!][]\"')}]*\\($\\|[ \t]\\)\\)[ \t\n]*"
 sentence-end-double-space nil

 ;; Use y-or-n to replace yes-or-no
 use-short-answers t
 ;; Inhibit switching out from `y-or-n-p' and `read-char-choice'
 y-or-n-p-use-read-key t
 read-char-choice-use-read-key t

 ;; Don't ping things that look like domain names.
 ffap-machine-p-known 'reject

 ;; Disable the "same file" warning, just redirect to the existing buffer
 find-file-suppress-same-file-warnings t

 ;; POSIX standard [newline]
 require-final-newline t

 ;; Don't prompt for confirmation when creating a new file or buffer
 confirm-nonexistent-file-or-buffer nil

 ;; Show path/name if names are same
 uniquify-buffer-name-style 'forward

 ;; Fix alignment problem
 truncate-string-ellipsis "›"

 ;; Shell command
 shell-command-prompt-show-cwd t

 ;; What-cursor-position
 what-cursor-show-names t

 ;; List only applicable commands
 read-extended-command-predicate #'command-completion-default-include-p
 )

;; Better wrapping for CJK (`word-wrap-by-category' is a C-level DEFVAR whose
;; `:set' handler requires `kinsoku').  Defer to the first file/buffer hook so
;; `kinsoku.eln' is not mapped eagerly during init.el.
(defun +enable-word-wrap-by-category-h ()
  "Enable `word-wrap-by-category' (loading `kinsoku') once on first use."
  (remove-hook 'text-mode-hook #'+enable-word-wrap-by-category-h)
  (remove-hook 'prog-mode-hook #'+enable-word-wrap-by-category-h)
  (remove-hook 'find-file-hook #'+enable-word-wrap-by-category-h)
  (+setopt! word-wrap-by-category t))
(add-hook 'text-mode-hook #'+enable-word-wrap-by-category-h)
(add-hook 'prog-mode-hook #'+enable-word-wrap-by-category-h)
(add-hook 'find-file-hook #'+enable-word-wrap-by-category-h)

;; Enable [disabled cmds]
;; Enable the disabled narrow commands
(put 'narrow-to-defun  'disabled nil)
(put 'narrow-to-page   'disabled nil)
(put 'narrow-to-region 'disabled nil)

;; Enable the disabled dired commands
(put 'dired-find-alternate-file 'disabled nil)

;; Enable the disabled `list-timers', `list-threads' commands
(put 'list-timers 'disabled nil)
(put 'list-threads 'disabled nil)

;; Quick editing in `describe-variable'
(with-eval-after-load 'help-fns
  (put 'help-fns-edit-variable 'disabled nil))

;; [autosave]
;; TRICK: If a file has autosaved data, `after-find-file' will pause for 1 second to
;; tell about it, which is very annoying. Just disable it.
(defadvice! +disable-autosave-notification-a (fn &rest args)
  :around #'after-find-file
  (cl-letf (((symbol-function #'sit-for) #'ignore))
    (apply fn args)))

;; Encoding & locale
(set-locale-environment "en_US.UTF-8")
(prefer-coding-system 'utf-8-unix)
;; NOTE: `default-input-method' is owned by the `init-emacs-ime' module ("rimel");
;; core no longer touches it (handoff on 2026-11-21).
(setq system-time-locale "C")

(add-hook! tty-setup-hook
  (defun +setup-tty-coding-system (&optional frame)
    "Use UTF-8 for keyboard input and terminal output in TTY frames."
    (let ((frame (or frame (selected-frame))))
      (unless (display-graphic-p frame)
        (set-keyboard-coding-system 'utf-8-unix frame)
        (set-terminal-coding-system 'utf-8-unix frame t)))))

;; History
;;; [save-place-mode] save place lastly visited
(use-package saveplace
  :init
  (defun +saveplace-enable-once (&rest _)
    ;; Run on `find-file-hook' at depth -100 (before `save-place-find-file-hook')
    ;; so the very first opened file restores its cursor position; skip while
    ;; `emacs-call' suppresses `vc-handled-backends'.
    (when (or vc-handled-backends (null buffer-file-name))
      (remove-hook 'find-file-hook #'+saveplace-enable-once)
      (unless (bound-and-true-p save-place-mode)
        (save-place-mode 1))))
  (add-hook 'find-file-hook #'+saveplace-enable-once -100)
  (run-with-idle-timer 1.5 nil
                       (lambda ()
                         (unless (bound-and-true-p save-place-mode)
                           (save-place-mode 1))))
  :config
  ;; The :set function arms the timer, but only while the mode is on.
  ;; `setq' stores the number and never calls it.
  (add-hook 'save-place-mode-hook
            (defun +save-place-set-autosave-interval-h ()
              (when save-place-mode
                (+setopt! save-place-autosave-interval 1000))))

  ;; Avoid autoloading TRAMP when normalizing saved remote paths, while keeping
  ;; other file name handlers active.
  (defadvice! +save-place-inhibit-tramp-autoload-a (fn &rest args)
    :around #'save-place--normalize-alist
    (let ((file-name-handler-alist
           (cl-remove-if
            (lambda (handler)
              (eq (cdr handler) 'tramp-autoload-file-name-handler))
            file-name-handler-alist)))
      (apply fn args)))

  ;; Recenter the view after the jump.
  (add-hook 'save-place-after-find-file-hook
            (defun +save-place-recenter-h ()
              (when buffer-file-name
                (ignore-errors (recenter))))))

;;; [recentf] recently visited files
(use-package recentf
  :bind (("C-x C-r" . recentf-open-files))
  :init
  (defun +recentf-enable-once (&rest _)
    (remove-hook 'find-file-hook #'+recentf-enable-once)
    (advice-remove #'consult-buffer #'+recentf-enable-once)
    (unless (bound-and-true-p recentf-mode)
      (recentf-mode 1)))
  (add-hook 'find-file-hook #'+recentf-enable-once -90)
  (advice-add #'consult-buffer :before #'+recentf-enable-once)
  (run-with-idle-timer 1.0 nil #'+recentf-enable-once)
  :config
  ;; Set `recentf-auto-cleanup' before `recentf-mode' executes its body so
  ;; startup cleanup is actually skipped; `recentf-autosave-interval' needs
  ;; `+setopt!' after the mode activates to arm its timer.
  (setq recentf-auto-cleanup 'never)
  (add-hook 'recentf-mode-hook
            (defun +recentf-set-autosave-options-h ()
              (when recentf-mode
                (+setopt! recentf-autosave-interval 1000))))
  (setq recentf-max-saved-items 200
        recentf-exclude (list "/\\.cache/" "/\\.cask/" "/url/" "COMMIT_EDITMSG\\'" "/bookmarks\\'"
                              "/\\.?ido\\.last\\'" "\\.revive\\'" "/G?TAGS\\'" "/\\.elfeed/"
                              "^/\\(?:private/\\)?tmp/" "^/\\(?:private/\\)?var/folders/.+$" "^/ssh:"
                              (lambda (file) (file-in-directory-p file package-user-dir))
                              (recentf-expand-file-name (expand-file-name "straight/" user-emacs-directory))
                              (recentf-expand-file-name no-littering-var-directory)
                              (recentf-expand-file-name no-littering-etc-directory)
                              (expand-file-name recentf-save-file))
        recentf-keep nil)

  (add-to-list 'recentf-filename-handlers #'abbreviate-file-name)

  ;; HACK: Text properties inflate the size of recentf's files, and there is
  ;; no purpose in persisting them (Must be first in the list!)
  (add-to-list 'recentf-filename-handlers #'substring-no-properties)

  ;; Add dired directories to recentf file list.
  (add-hook! dired-mode-hook
    (defun +dired--add-to-recentf-h ()
      (recentf-add-file default-directory))))

;;; [savehist] Save variables to file
(use-package savehist
  :init
  (defun +savehist-enable-once (&rest _)
    (remove-hook 'minibuffer-setup-hook #'+savehist-enable-once)
    (unless (bound-and-true-p savehist-mode)
      (savehist-mode 1)))
  (add-hook 'minibuffer-setup-hook #'+savehist-enable-once -90)
  (run-with-idle-timer 1.0 nil #'+savehist-enable-once)
  :config
  (setq savehist-additional-variables '(kill-ring
                                        search-ring
                                        regexp-search-ring))
  ;; `savehist-mode' first installs the default 300s timer.  :set replaces it;
  ;; `setq' does not.
  (add-hook 'savehist-mode-hook
            (defun +savehist-set-autosave-interval-h ()
              (when savehist-mode
                (+setopt! savehist-autosave-interval 1000))))

  (defadvice! +savehist-clean-values-a (save &rest args)
    :around #'savehist-save
    (let ((kill-ring (mapcar #'substring-no-properties kill-ring))
          (search-ring (mapcar #'substring-no-properties search-ring))
          (regexp-search-ring (mapcar #'substring-no-properties regexp-search-ring)))
      (apply save args))))

;; [so-long] Workaround for long one-line file
(use-package so-long
  :init
  (defun +so-long-enable-once (&rest _)
    (when (or vc-handled-backends (null buffer-file-name))
      (advice-remove #'after-find-file #'+so-long-enable-once)
      (unless (bound-and-true-p global-so-long-mode)
        (global-so-long-mode 1))))
  (advice-add #'after-find-file :before #'+so-long-enable-once)
  (run-with-idle-timer 1.5 nil
                       (lambda ()
                         (unless (bound-and-true-p global-so-long-mode)
                           (global-so-long-mode 1))))
  :config
  (dolist (mode '(conf-mode text-mode))
    (add-to-list 'so-long-target-modes mode))

  (dolist (mode '(font-lock-mode
                  eldoc-mode
                  flymake-mode
                  delete-trailing-whitespace-mode
                  auto-composition-mode
                  diff-hl-mode
                  display-fill-column-indicator-mode
                  hl-line-mode
                  indent-bars-mode
                  flyspell-mode
                  ligature-mode
                  prettify-symbols-mode
                  rainbow-delimiters-mode
                  symbol-overlay-mode
                  whitespace-mode))
    (add-to-list 'so-long-minor-modes mode))

  (dolist (override '((bidi-display-reordering . nil)
                      (font-lock-maximum-decoration . 1)
                      (save-place-alist . nil)))
    (add-to-list 'so-long-variable-overrides override)))

;; [large-file] Skip line numbers, hl-line and font-lock in huge files.
;; 2 MiB: real source files stay below it; logs and dumps rarely need
;; these three decorations, which cost the most per buffer.
(defcustom +large-file-threshold (* 2 1024 1024)
  "Size in characters above which `+large-file-guard' trims a buffer."
  :type 'integer
  :group 'files)

(defun +large-file-guard ()
  "Disable costly decorations above `+large-file-threshold'."
  (when (> (buffer-size) +large-file-threshold)
    (dolist (mode '(display-line-numbers-mode hl-line-mode font-lock-mode))
      (when (and (boundp mode) (symbol-value mode))
        (funcall mode -1)))
    (when (fboundp 'global-hl-line-unhighlight)
      (global-hl-line-unhighlight))
    (message "Large file (%.1f MiB): line numbers, hl-line, font-lock off"
             (/ (buffer-size) 1048576.0))))

(defun +large-file-suppress-global-hl-line (fn &rest args)
  "Skip `global-hl-line-highlight' above `+large-file-threshold'."
  (unless (> (buffer-size) +large-file-threshold)
    (apply fn args)))

(unless (advice-member-p #'+large-file-suppress-global-hl-line
                         'global-hl-line-highlight)
  (advice-add 'global-hl-line-highlight
              :around #'+large-file-suppress-global-hl-line))

(add-hook 'find-file-hook #'+large-file-guard)

;; [glyphless-display] Suppress zero-width format/variation characters on TTY.
;; `glyphless-char-display-control' is built-in; do NOT hook `glyphless-display-mode'
;; (a buffer-local mode that forces acronym boxes like "VS16"/"ZWJ").
(+setopt! glyphless-char-display-control
        '((format-control . zero-width)
          (variation-selectors . zero-width)
          (no-font . hex-code)))

;; WORKAROUND (GNU Emacs 31.1 src/term.c `append_composite_glyph' bug +
;; Emacs vs. Ghostty/Herdr VS16 emoji-presentation width mismatch):
;; On TTY frames, `append_composite_glyph' inserts only 1 glyph slot (no
;; `padding_p' slot) for width-2 COMPOSITE_GLYPHs, undercounting `row->used'
;; and `cmplus' by 1 col per glyph and causing am+xenl line-wrap/row-shift
;; cascades on `:extend t' lines; composition also bypasses
;; `glyphless-char-display-control' so raw U+FE0F reaches the terminal and
;; widens char-width=1 bases (☁️/➡️/✔️) to 2 cols.
;; `compose-gstring-for-terminal' is invoked only on TTY frames (never GUI),
;; and width-1 Latin combining marks (e.g. e + U+0301) remain composed.
;; RE-CHECK ON EMACS UPGRADE (> 31.1): remove once both (A) `src/term.c'
;; `append_composite_glyph' emits `padding_p' slots for `pixel_width > 1' AND
;; (B) Emacs and Ghostty/Herdr agree on VS16/ZWJ widths (e.g. Mode 2027).
(with-eval-after-load 'composite
  (defun +tty-skip-wide-or-emoji-compositions-a (orig gstring direction)
    "Skip TTY compositions containing width>1 glyphs or emoji modifiers."
    (let ((len (lgstring-glyph-len gstring))
          (i 0)
          (skip nil))
      (while (and (< i len) (not skip))
        (when-let* ((g (lgstring-glyph gstring i)))
          (let ((ch (lglyph-char g))
                (w (lglyph-width g)))
            (when (or (> w 1)
                      (and (>= ch #xFE00) (<= ch #xFE0F))
                      (memq ch '(#x200D #x20E3))
                      (and (>= ch #x1F3FB) (<= ch #x1F3FF)))
              (setq skip t))))
        (setq i (1+ i)))
      (unless skip
        (funcall orig gstring direction))))
  (unless (advice-member-p #'+tty-skip-wide-or-emoji-compositions-a
                           'compose-gstring-for-terminal)
    (advice-add 'compose-gstring-for-terminal :around
                #'+tty-skip-wide-or-emoji-compositions-a)))

;; [Scrolling]
(setq
 ;; Performant and rapid scrolling
 fast-but-imprecise-scrolling t

 ;; Keep 5 lines when scrolling
 scroll-step 6
 scroll-margin 6
 scroll-up-aggressively 0.25
 scroll-down-aggressively 0.25
 ;; Reduce cursor lag by a tiny bit by not auto-adjusting `window-vscroll' for tall lines.
 auto-window-vscroll nil

 ;; [hscroll]
 hscroll-step 0.3
 hscroll-margin 6)

(defvar +scrolling-lines 10)
(defun +scroll-other-window () (interactive) (scroll-other-window +scrolling-lines))
(defun +scroll-other-window-down () (interactive) (scroll-other-window-down +scrolling-lines))
(defun +scroll-window ()
  (interactive)
  (let ((cmd (command-remapping 'scroll-up-command)))
    (if cmd
        (let ((current-prefix-arg +scrolling-lines))
          (call-interactively cmd))
      (scroll-up +scrolling-lines))))
(defun +scroll-window-down ()
  (interactive)
  (let ((cmd (command-remapping 'scroll-down-command)))
    (if cmd
        (let ((current-prefix-arg +scrolling-lines))
          (call-interactively cmd))
      (scroll-down +scrolling-lines))))
(bind-keys*
 ("C-M-v" . +scroll-other-window)
 ("M-<down>" . +scroll-other-window)

 ("C-M-S-v" . +scroll-other-window-down)
 ("M-<up>" . +scroll-other-window-down)

 ("C-v" . +scroll-window)
 ("M-v" . +scroll-window-down))

;; [tramp] Edit file remotely
;; Built-in (2.8.2.31.1); pinned via `straight-built-in-pseudo-packages' in
;; `init-emacs-straight' (do not add `:straight (:type built-in)' here, which
;; would bypass the pseudo-package fast path and inherit from gnu-elpa-mirror).
(use-package tramp
  :config
  (setq tramp-default-method "rpc"
        tramp-backup-directory-alist backup-directory-alist
        remote-file-name-inhibit-cache 60))


(use-package tramp-rpc
  :straight (:type git
                   :host github
                   :repo "ArthurHeymans/emacs-tramp-rpc")
  :after tramp
  :init
  (setq tramp-rpc-deploy-local-cache-directory
        (no-littering-expand-var-file-name "tramp-rpc/"))
  (make-directory tramp-rpc-deploy-local-cache-directory t)
  :config
  (setq tramp-rpc-deploy-auto-deploy t
        tramp-rpc-deploy-git-build-policy 'release))

;; [minibuffer]
(use-package minibuffer
  :init
  (defun +minibuffer-eldef-enable-once ()
    (remove-hook 'minibuffer-setup-hook #'+minibuffer-eldef-enable-once)
    (unless (bound-and-true-p minibuffer-electric-default-mode)
      (minibuffer-electric-default-mode 1)))
  (add-hook 'minibuffer-setup-hook #'+minibuffer-eldef-enable-once -90)
  (run-with-idle-timer 1.0 nil #'+minibuffer-eldef-enable-once)
  :config
  (setq minibuffer-default-prompt-format " [%s]" ; shorten " (default %s)" => " [%s]"
        ;; One frame one minibuffer.
        minibuffer-follows-selected-frame nil))

;; [comint] Command interpreter
(use-package comint
  :config
  (setq comint-prompt-read-only t
        comint-buffer-maximum-size 2048

        ;; No paging, `eshell' and `shell' will honoring.
        comint-pager "cat"

        ;; better history search
        comint-history-isearch 'dwim))

;; [environment variables]
(use-package exec-path-from-shell
  :straight t
  :init
  (defconst +exec-path-cache-file
    (no-littering-expand-var-file-name "exec-path-cache.el")
    "Cached shell environment alist for fast GUI/daemon startup.")

  (defun +exec-path--dedup-path (path)
    "Return colon-separated PATH with duplicate entries removed, preserving order."
    (let ((seen (make-hash-table :test #'equal))
          result)
      (dolist (dir (split-string (or path "") path-separator t))
        (let ((norm (directory-file-name dir)))
          (unless (gethash norm seen)
            (puthash norm t seen)
            (push norm result))))
      (mapconcat #'identity (nreverse result) path-separator)))

  (defun +exec-path--sanitize-alist (alist)
    "Return ALIST with any `PATH' entry deduplicated."
    (mapcar (lambda (pair)
              (if (and (string= (car pair) "PATH") (stringp (cdr pair)))
                  (cons "PATH" (+exec-path--dedup-path (cdr pair)))
                pair))
            alist))

  (defun +exec-path--append-fallbacks ()
    "Append Homebrew fallback dirs to `exec-path' and `PATH' without overriding Nix."
    ;; AFTER `exec-path-from-shell-initialize', because it replaces PATH wholesale
    ;; (and with `exec-path-from-shell-arguments' nil the login files never load,
    ;; so Homebrew is missing).  gpg and pinentry live in Homebrew, and without
    ;; gpg `epg-configuration' fails with "no usable configuration" — which
    ;; silently breaks every authinfo.gpg lookup (mu4e's mail credentials).
    ;; Appended, not prepended: Nix keeps priority, Homebrew is only a fallback.
    ;; Normalize trailing slashes (from `parse-colon-path') so fallback dirs are
    ;; never duplicated on repeated startups.
    ;; Guarded so non-Homebrew machines are unaffected.
    (let* ((deduped (+exec-path--dedup-path (getenv "PATH")))
           (path-dirs (split-string deduped path-separator t))
           (exec-norms (delq nil (mapcar (lambda (d)
                                           (and (stringp d)
                                                (directory-file-name d)))
                                         exec-path))))
      (dolist (dir '("/opt/homebrew/bin" "/opt/homebrew/sbin" "/usr/local/bin"))
        (let ((norm (directory-file-name dir)))
          (when (file-directory-p norm)
            (unless (member norm exec-norms)
              (add-to-list 'exec-path norm t)
              (push norm exec-norms))
            (unless (member norm path-dirs)
              (setq path-dirs (append path-dirs (list norm)))))))
      (setenv "PATH" (mapconcat #'identity path-dirs path-separator))))

  (defun +exec-path--apply-alist (alist)
    "Apply cached (VAR . VAL) ALIST to Emacs's environment and `exec-path'."
    (dolist (pair alist)
      (when (stringp (cdr pair))
        (if (string= (car pair) "PATH")
            (let* ((deduped (+exec-path--dedup-path (cdr pair)))
                   (dirs (split-string deduped path-separator t)))
              (setenv "PATH" deduped)
              (setq exec-path (append dirs (list exec-directory))))
          (setenv (car pair) (cdr pair)))))
    (+exec-path--append-fallbacks))

  (defun +exec-path--write-cache (alist)
    "Persist shell environment ALIST to `+exec-path-cache-file'."
    (make-directory (file-name-directory +exec-path-cache-file) t)
    (with-temp-file +exec-path-cache-file
      (let ((print-length nil)
            (print-level nil))
        (prin1 (+exec-path--sanitize-alist alist) (current-buffer)))))

  (defun +exec-path--read-cache ()
    "Return cached environment alist, or nil if absent/unreadable."
    (when (file-readable-p +exec-path-cache-file)
      (ignore-errors
        (with-temp-buffer
          (insert-file-contents +exec-path-cache-file)
          (read (current-buffer))))))

  (defun +exec-path-refresh-cache ()
    "Asynchronously refresh `+exec-path-cache-file' from the configured shell."
    (interactive)
    (unless (process-live-p (get-process "exec-path-refresh"))
      (let* ((shell exec-path-from-shell-shell-name)
             (vars exec-path-from-shell-variables)
             (sh-script
              (concat
               "exec /bin/sh -c '"
               "for v in \"$@\"; do "
               "eval \"val=\\${$v-__EPFS_UNSET__}\"; "
               "if [ \"$val\" != \"__EPFS_UNSET__\" ]; then "
               "/usr/bin/printf \"%s\\037%s\\000\" \"$v\" \"$val\"; "
               "fi; done' sh "
               (mapconcat #'shell-quote-argument vars " ")))
             (buf (generate-new-buffer " *exec-path-refresh*")))
        (make-process
         :name "exec-path-refresh"
         :buffer buf
         :command (list shell "-c" sh-script)
         :coding 'utf-8-unix
         :connection-type 'pipe
         :noquery t
         :sentinel
         (lambda (proc _event)
           (when (eq (process-status proc) 'exit)
             (unwind-protect
                 (when (zerop (process-exit-status proc))
                   (let ((raw (with-current-buffer (process-buffer proc)
                                (buffer-string)))
                         (alist nil))
                     (dolist (entry (split-string raw "\0" t))
                       (let ((sep (string-search "\x1f" entry)))
                         (when sep
                           (push (cons (substring entry 0 sep)
                                       (substring entry (1+ sep)))
                                 alist))))
                     (setq alist (+exec-path--sanitize-alist (nreverse alist)))
                     (when (and alist (not (equal alist (+exec-path--read-cache))))
                       (+exec-path--write-cache alist)
                       (+exec-path--apply-alist alist))))
               (when (buffer-live-p (process-buffer proc))
                 (kill-buffer (process-buffer proc))))))))))

  (when (or (display-graphic-p) (daemonp))
    (setq exec-path-from-shell-shell-name
          (or (executable-find "fish")
              (seq-find #'file-executable-p
                        (list (format "/etc/profiles/per-user/%s/bin/fish" (user-login-name))
                              (expand-file-name "~/.nix-profile/bin/fish")
                              "/run/current-system/sw/bin/fish"
                              "/opt/homebrew/bin/fish"
                              "/usr/local/bin/fish"))
              (getenv "SHELL")
              shell-file-name)
          exec-path-from-shell-arguments nil
          exec-path-from-shell-variables
          '("PATH" "MANPATH" "PKG_CONFIG_PATH"
            "NIX_SSL_CERT_FILE" "NIX_PATH"
            "JAVA_HOME" "JAVA21_HOME" "JAVA26_HOME" "JDTLS_JAVA_HOME"))
    (if-let* ((cached (+exec-path--read-cache)))
        (progn
          (+exec-path--apply-alist cached)
          (run-with-idle-timer 3.0 nil #'+exec-path-refresh-cache))
      ;; First launch (no cache yet): run synchronously and persist cache.
      (exec-path-from-shell-initialize)
      (+exec-path--write-cache
       (delq nil (mapcar (lambda (v)
                           (when-let* ((val (getenv v)))
                             (cons v val)))
                         exec-path-from-shell-variables)))
      (+exec-path--append-fallbacks)))
  (unless (or noninteractive (display-graphic-p) (daemonp))
    (+exec-path--append-fallbacks)))

;; [posframe]
(use-package posframe :straight t)

;; [project] Project manager
(use-package project
  :straight (:type built-in)
  :bind (:map project-prefix-map
              ("m" . magit-status))
  :config
  (setq project-switch-commands '((project-find-file "File")
                                  (project-find-regexp "Regexp")
                                  (project-switch-to-buffer "Buffer")
                                  (project-dired "Dired")
                                  (project-eshell "Eshell")
                                  (project-search "Search")
                                  (magit-status "Magit"))))

;; [eshell] Emacs command shell
(use-package esh-mode
  :defines eshell-prompt-function
  :functions eshell/alias
  :hook ((eshell-mode . compilation-shell-minor-mode))
  :bind (("C-`" . +eshell-toggle)
         ("C-·" . +eshell-toggle)
         :map eshell-mode-map
         ("M-s" . consult-history))
  :config
  (setq
   ;; banner
   eshell-banner-message ""

   ;; scrolling
   eshell-scroll-to-bottom-on-input 'all
   eshell-scroll-to-bottom-on-output 'all

   ;; exit
   eshell-kill-processes-on-exit t
   eshell-hist-ignoredups t

   eshell-input-filter #'eshell-input-filter-initial-space

   ;; em-glob
   eshell-glob-case-insensitive t
   eshell-error-if-no-glob t

   ;; prefer eshell functions
   eshell-prefer-lisp-functions t

   ;; Visual commands require a proper terminal. Eshell can't handle that
   eshell-visual-commands '("top" "htop" "telnet")
   eshell-visual-subcommands '(("git" "help" "lg" "log" "diff" "show"))

   ;; Completion like bash
   eshell-cmpl-ignore-case t
   eshell-cmpl-cycle-completions nil

   ;; Aliases are defined below in Lisp.
   eshell-aliases-file nil)

  (defun +eshell-toggle (&optional arg)
    "Toggle a persistent Eshell popup window for the current project.
Or, without a project, for the current directory.
If the popup is visible but unselected, select it.
If the popup is focused, kill it.
If no project is found, create a temporary Eshell instance in the current directory."
    (interactive "P")
    (require 'eshell)
    (let* ((project (project-current))
           (dir-name (directory-file-name default-directory))
           (root (if project (project-root project) default-directory))
           (root-name (file-name-nondirectory (directory-file-name root)))
           (remote (and arg (file-remote-p root)))
           (remote-suffix (when remote
                            (format "@%s" (string-trim remote "/" ":"))))
           (popup-buffer-name (format "%s-popup: %s%s"
                                      (if arg "Ghostel" "Eshell")
                                      root-name
                                      (or remote-suffix "")))
           (win (get-buffer-window popup-buffer-name)))

      ;; If an argument is provided, toggle Ghostel instead of Eshell.
      ;; If the popup window exists, either focus or close it.
      (if win
          (if (eq (selected-window) win)
              (ignore-errors (delete-window win)) ;; Close window if already focused
            (select-window win)) ;; Focus the popup window if it exists but not selected
        ;; If no popup window, create one.  `display-comint-buffer-action'
        ;; was removed in Emacs 31.  `eshell' passes `(category . comint)'
        ;; and asks for the same window; an alist entry is consulted first.
        ;; Append it so Popper's earlier rule still owns `Eshell-popup'.
        (let ((display-buffer-alist
               (append display-buffer-alist
                       '(((category . comint)
                          (display-buffer-at-bottom)
                          (inhibit-same-window . nil))))))
          (if arg
              (if project
                  (ghostel-project)
                (let ((ghostel-buffer-name popup-buffer-name))
                  (ghostel)))
            ;; Open an eshell
            (let ((eshell-buffer-name popup-buffer-name))
              (with-current-buffer (eshell)
                (unless (string= dir-name (directory-file-name default-directory))
                  (eshell/cd dir-name)
                  (eshell-send-input))
                ;; Add a hook to close the window when Eshell exits
                (add-hook! eshell-exit-hook :local
                  (ignore-errors
                    (delete-window (get-buffer-window popup-buffer-name)))))))))))

  (add-hook! eshell-first-time-mode-hook
    (defun +eshell/define-alias ()
      "Define alias for eshell"
      (pcase-dolist (`(,name . ,command)
                     '((eshell-f . find-file)
                       (eshell-fo . find-file-other-window)
                       (eshell-d . dired)
                       (eshell-q . eshell/exit)
                       (eshell-vim . find-file)
                       (eshell-vi . find-file)))
        (defalias name command))
      (pcase-dolist (`(,name . ,definition)
                     '(("l" . "ls -lah $*")
                       ("ll" . "ls -laG $*")
                       ("rg" . "rg --color=always $*")
                       ("gst" . "git status $*")
                       ("ga" . "git add $*")
                       ("gc" . "git commit $*")
                       ("gp" . "git push $*")
                       ("gb" . "git branch $*")
                       ("gch" . "git checkout $*")
                       ("gcb" . "git checkout -b $*")))
        (eshell/alias name definition))))

  ;;; A bunch of eshell functions
  ;; [emacs, e, ec, ecc]
  (defun eshell/emacs (&rest args)
    "Open a file (ARGS) in Emacs."
    (if (null args)
        ;; If I just ran "emacs"
        (bury-buffer)
      ;; We have to expand the file names or else naming a directory in an
      ;; argument causes later arguments to be looked for in that directory,
      ;; not the starting directory
      (mapc #'find-file (mapcar #'expand-file-name (flatten-tree (reverse args))))))
  (defalias 'eshell/e #'eshell/emacs)
  (defalias 'eshell/ec #'eshell/emacs)

  ;; [ebc]
  (defun eshell/ebc (&rest args)
    "Compile a file (ARGS) in Emacs. Use `compile' to do background make."
    (if (eshell-interactive-output-p)
        (let ((compilation-process-setup-function
               (list 'lambda nil
                     (list 'setq 'process-environment
                           (list 'quote (eshell-copy-environment))))))
          (compile (eshell-flatten-and-stringify args))
          (pop-to-buffer next-error-last-buffer))
      (throw 'eshell-replace-command
             (let ((l (eshell-stringify-list (flatten-tree args))))
               (eshell-parse-command (car l) (cdr l))))))
  (put 'eshell/ebc 'eshell-no-numeric-conversions t)

  ;; [less, more]
  (defun eshell/less (&rest args)
    "Invoke `view-file' on a file (ARGS).
\"less +42 foo\" will go to line 42 in the buffer for foo."
    (while args
      (if (string-match "\\`\\+\\([0-9]+\\)\\'" (car args))
          (let* ((line (string-to-number (match-string 1 (pop args))))
                 (file (pop args)))
            (+eshell-view-file file)
            (goto-char (point-min))
            (forward-line (max 0 (1- line))))
        (+eshell-view-file (pop args)))))
  (defalias 'eshell/more #'eshell/less)

  ;; [bat]
  (defun eshell/bat (file)
    "cat FILE with syntax highlight."
    (with-temp-buffer
      (insert-file-contents file)
      (let ((buffer-file-name file))
        (delay-mode-hooks (set-auto-mode) (font-lock-ensure)))
      (buffer-string)))

  ;; [bd]
  (defun eshell/bd ()
    "cd to parent directory with completions."
    (let ((dir (directory-file-name (expand-file-name default-directory)))
          dirs)
      (while (let ((parent (file-name-directory dir)))
               (and parent (not (string= (directory-file-name parent) dir))))
        (setq dir (directory-file-name (file-name-directory dir)))
        (push (file-name-as-directory dir) dirs))
      (when dirs
        (let ((target (completing-read "Directory: " (nreverse dirs) nil t)))
          (eshell/cd target)))))


  ;; view file
  (defun +eshell-view-file (file)
    "View FILE.  A version of `view-file' which properly rets the eshell prompt."
    (interactive "fView file: ")
    (unless (file-exists-p file) (error "%s does not exist" file))
    (let ((buffer (find-file-noselect file)))
      (if (eq (get (buffer-local-value 'major-mode buffer) 'mode-class)
              'special)
          (progn
            (switch-to-buffer buffer)
            (message "Not using View mode because the major mode is special"))
        (let ((undo-window (list (window-buffer) (window-start)
                                 (+ (window-point)
                                    (length (funcall eshell-prompt-function))))))
          (switch-to-buffer buffer)
          (view-mode-enter (cons (selected-window) (cons nil undo-window))
                           'kill-buffer)))))

  ;; Sync buffer name
  (add-hook! (eshell-directory-change-hook eshell-mode-hook)
    (defun +eshell-sync-dir-buffer-name ()
      "Change eshell buffer name by directory change."
      (when (and (equal major-mode 'eshell-mode)
                 ;; avoid renaming buffer name like Eshell-popup: ...
                 (not (string-match-p "^Eshell-popup: " (buffer-name))))
        (rename-buffer (concat "Esh: " (abbreviate-file-name default-directory)) t)))))

;; [esh-syntax-highlighting] Fish-like syntax highlighting
(use-package eshell-syntax-highlighting
  :straight t
  :after eshell
  :hook (eshell-mode . eshell-syntax-highlighting-mode))

;; [eshell-z] `cd' to frequent directory in `eshell'
(use-package eshell-z
  :straight t
  :preface
  (defun +eshell-z-load-h ()
    "Load `eshell-z' so Eshell tracks visited directories."
    (require 'eshell-z))
  :hook (eshell-mode . +eshell-z-load-h))

(use-package esh-autosuggest-corfu
  :straight (:host github :repo "roife/esh-autosuggest-corfu")
  :hook (eshell-mode . esh-autosuggest-corfu-mode))

;; [esh-tldr] Browse local tldr pages
(use-package esh-tldr
  :straight (:host github :repo "roife/esh-tldr")
  ;; `consult-esh-tldr' was removed; pages complete via `completing-read'.
  :commands (esh-tldr esh-tldr-dwim)
  :bind ("C-h t" . esh-tldr-dwim)
  :config
  (setq esh-tldr-use-tempel t))

(use-package ghostel
  :straight t
  :preface
  (defun +ghostel-send-C-k-and-kill ()
    "Send `C-k' to ghostel.
Like normal Emacs `C-k'.  Kill to end of line and put content in kill-ring."
    (interactive)
    (kill-ring-save (point) (line-end-position))
    (ghostel-send-key "k" "ctrl"))

  :bind (("C-x m" . ghostel)
         :map ghostel-semi-char-mode-map
         ("C-g"  . keyboard-quit)
         ("C-k"  . +ghostel-send-C-k-and-kill)
         ;; I'm used to go up/down the shell history with M-n/p from eshell
         ;; Simulate this behavior in ghostel by sending C-p and C-n
         ("M-p" . (lambda () (interactive) (ghostel-send-key "p" "ctrl")))
         ("M-n" . (lambda () (interactive) (ghostel-send-key "n" "ctrl"))))
  :init
  (setq ghostel-module-directory
        (no-littering-expand-var-file-name "ghostel/")
        ghostel-module-auto-install 'download
        ghostel-enable-osc52 t
        ghostel-max-scrollback (* 50 1024 1024))
  (make-directory ghostel-module-directory t)
  :config
  (add-to-list 'ghostel-eval-cmds '("magit-status-setup-buffer" magit-status-setup-buffer)))

(use-package ghostel-project
  :after project
  :bind (:map project-prefix-map
              ("t" . ghostel-project)
              ("T" . ghostel-project-list-buffers))
  :init
  (add-to-list 'project-switch-commands '(ghostel-project "Ghostel") t)
  (add-to-list 'project-switch-commands '(ghostel-project-list-buffers "Ghostel buffers") t)
  (add-to-list 'project-kill-buffer-conditions '(derived-mode . ghostel-mode))
  :config
  (defadvice! +ghostel-project-popup-buffer-name (_orig root)
    :around #'ghostel--project-buffer-name
    "Name `ghostel-project' buffers as Popper popup buffers for ROOT."
    (let* ((project-name (file-name-nondirectory
                          (directory-file-name root)))
           (remote (file-remote-p root))
           (remote-suffix (when remote
                            (format "@%s" (string-trim remote "/" ":")))))
      (format "Ghostel-popup: %s%s" project-name (or remote-suffix "")))))

(use-package ghostel-eshell
  :hook (eshell-load . ghostel-eshell-visual-command-mode))

;; warp/truncation indicator in tty
(set-display-table-slot standard-display-table
                        'wrap
                        (make-glyph-code ?↩ 'shadow))

(set-display-table-slot standard-display-table
                        'truncation
                        (make-glyph-code ?… 'shadow))

;; [xterm]
(use-package term/xterm
  :init
  (setq xterm-extra-capabilities '(modifyOtherKeys setSelection)
        ;; herdr 不转发 OSC 10/11 与 XTVERSION (\e[>0q) 查询回包。
        ;; Emacs 31.1 在 `xterm-mouse-mode-called' 为 nil 时会硬编码 0.1s 超时
        ;; 同步发 \e[>0q，导致每次 Herdr 呼叫 `emacsclient -t' 卡顿 100ms；
        ;; 本配置不启用 TTY 鼠标模式，设为 t 直接跳过 XTVERSION 查询。
        ;; RE-CHECK ON EMACS UPGRADE (> 31.1): 确认 `xterm-mouse-mode-called'
        ;; 是否仍仅用于跳过 XTVERSION，而未门控其它新特性。
        xterm-mouse-mode-called t
        xterm-query-timeout 0.2))

;; [tmr] Set timers
(use-package tmr
  :straight t
  :bind ("C-c T" . tmr-prefix-map)
  :config
  (+setopt! tmr-notification-urgency 'normal)
  (setq tmr-description-list 'tmr-description-history))

;; [server] The terminal is only a VIEW: `emacsclient -t' attaches to
;; this one long-lived instance instead of re-running init per terminal.
;; No daemon: prot's reasons (crashed before; clearer lifecycle).
(setq server-client-instructions nil)
;; [server] Raise the listen backlog: `:server t' means QLEN defaults to 5,
;; so a burst of emacsclient connections can be refused while Emacs is busy.
;; Only the server socket is rewritten; other network servers are untouched.
;; Installed via `with-eval-after-load' so it covers both deferred startup
;; and `--daemon' (where `startup.el' loads `server' after `init.el').
;; Bind `native-comp-enable-subr-trampolines' nil when installing the advice
;; so advising the C primitive does not eagerly load `comp' (~28ms); note this
;; turns `make-network-process' into a closure (`subr-primitive-p' -> nil),
;; while `server-start' still hits it via `(apply #'make-network-process ...)'.
(defun +server-large-backlog-a (fn &rest args)
  (if (and (eq (plist-get args :server) t)
           (boundp 'server-name)
           (equal (plist-get args :name) server-name))
      (apply fn (plist-put (copy-sequence args) :server 128))
    (apply fn args)))
(with-eval-after-load 'server
  (let ((native-comp-enable-subr-trampolines nil))
    (advice-add #'make-network-process :around #'+server-large-backlog-a)))
;; Defer loading `server.eln' until shortly after startup finishes so it does
;; not block first frame paint; daemon mode starts its own server.
(defun +server-start-deferred ()
  "Start the Emacs server if none is running and we are not a daemon."
  (unless (daemonp)
    (require 'server)
    (unless (server-running-p)
      (server-start))))
(unless (daemonp)
  (run-with-idle-timer 0.1 nil #'+server-start-deferred))

(provide 'init-emacs-core)
