;;; -*- lexical-binding: t; -*-

(defun +liberime-prepend-env-path (name path)
  (when (file-directory-p path)
    (let ((value (getenv name)))
      (unless (member path (and value (split-string value path-separator t)))
        (setenv name
                (if (and value (not (string= value "")))
                    (concat path path-separator value)
                  path))))))

(defun +liberime-home-path ()
  "Return the active Home Manager package directory, if any."
  (let ((path (expand-file-name
               "~/.local/state/home-manager/gcroots/current-home/home-path")))
    (and (file-directory-p path) path)))

(defun +liberime-candidate-prefixes ()
  "Return candidate librime prefixes ordered from lowest to highest priority.
Homebrew prefixes come first and Nix/Home Manager prefixes come last so
prepending them gives Nix/Home Manager priority over Homebrew."
  (delq nil
        (list "/usr/local"
              "/usr/local/opt/librime"
              "/opt/homebrew"
              "/opt/homebrew/opt/librime"
              (expand-file-name "~/.nix-profile")
              (+liberime-home-path))))

(defun +liberime-prefix-has-librime-p (prefix)
  "Return non-nil if PREFIX contains `rime_api.h' or `rime.pc'."
  (or (file-exists-p (expand-file-name "include/rime_api.h" prefix))
      (file-exists-p (expand-file-name "lib/pkgconfig/rime.pc" prefix))))

(defun +liberime-setup-build-env ()
  "Expose librime headers, libraries, and `rime.pc' to the liberime build.
`liberime' is pure C (`rime_api.h') and locates librime via `pkg-config rime'.
Checks both Homebrew and Nix/Home Manager prefixes, giving Nix priority."
  (dolist (prefix (+liberime-candidate-prefixes))
    (when (+liberime-prefix-has-librime-p prefix)
      (+liberime-prepend-env-path "CPATH" (expand-file-name "include" prefix))
      (+liberime-prepend-env-path "LIBRARY_PATH" (expand-file-name "lib" prefix))
      (+liberime-prepend-env-path "PKG_CONFIG_PATH"
                                  (expand-file-name "lib/pkgconfig" prefix)))))

(defun +liberime-core-built-p ()
  "Return non-nil if a compiled `liberime-core' dynamic module already exists.
Searches the native `elpa/' layout written by `package-vc' and, while it
still exists, the legacy straight build/repo trees."
  (when module-file-suffix
    (let* ((module (concat "liberime-core" module-file-suffix))
           (legacy (bound-and-true-p straight-base-dir)))
      (or (file-expand-wildcards
           (expand-file-name (concat "liberime*/src/" module) package-user-dir))
          (file-expand-wildcards
           (expand-file-name (concat "liberime*/" module) package-user-dir))
          (and legacy
               (seq-some (lambda (rel)
                           (file-exists-p (expand-file-name rel legacy)))
                         (list (concat "straight/build/liberime/src/" module)
                               (concat "straight/build/liberime/" module)
                               (concat "straight/repos/liberime/src/" module))))))))

(defun +liberime-available-p ()
  "Return non-nil if `liberime' can be loaded or compiled on this machine."
  (and module-file-suffix
       (or (+liberime-core-built-p)
           (seq-some (lambda (prefix)
                       (file-exists-p (expand-file-name "include/rime_api.h" prefix)))
                     (+liberime-candidate-prefixes))
           (and (executable-find "pkg-config")
                (eql 0 (call-process "pkg-config" nil nil nil "--exists" "rime"))))))

(defvar +liberime-available nil
  "Cached result of `(+liberime-available-p)' after setting up build env.")

(+liberime-setup-build-env)
(setq +liberime-available (+liberime-available-p))

;; `liberime' is also on MELPA, whose archive spec has no `:make'; register
;; our full spec first so package-vc runs the module build.
(when +liberime-available
  (+package-vc-register
   '(liberime :url "https://github.com/emacs-rime/liberime" :make "all")))

;; [sis] automatically switch input source

(defcustom +enable-sis nil
  "Non-nil to enable `sis' input-source switching helpers.
They switch between Chinese and English automatically, tighten spaces around
inline English and recolor the cursor.  Nil keeps just `rimel', which is
enough for plain Rime input; set this to t to get the `sis' helpers back."
  :type 'boolean
  :group 'i18n)

(when +enable-sis
  (use-package sis
    :hook (;; When add space after chinese char, automatically switch to english mode
           (liberime-after-start . sis-global-inline-mode)
           ;; Enable the context-mode for all buffers
           (liberime-after-start . sis-global-context-mode)
           ;; Colored cursor
           (liberime-after-start . sis-global-cursor-color-mode))
    :config
    (when +liberime-available
      ;; Use rimel as default
      (sis-ism-lazyman-config nil "rimel" 'native)
      (sis-get)) ; HACK: set sis--ism
    (defun +ime-hide-input-method-title ()
      "Do not show the Rime title at the left of the native mode line.
      `activate-input-method' fills `current-input-method-title' before this
      hook runs.  An empty title leaves input active and hides the mark."
      (setq current-input-method-title ""))
    (add-hook 'input-method-activate-hook #'+ime-hide-input-method-title)
    ;; Cache cursor state per frame via frame parameter `+sis-cursor-state' so
    ;; switching between GUI and Herdr TTY frames via `emacs-call' does not bust
    ;; a single global cache and emit redundant OSC 12 escapes.
    (defun +sis-refresh-cursor-color (&optional force)
      (when sis-global-cursor-color-mode
        (let* ((frame (selected-frame))
               (buf (window-buffer (selected-window))))
          (when (or (minibufferp buf)
                    (not (string-prefix-p " " (buffer-name buf))))
            (with-current-buffer buf
              (let ((state (cons buf current-input-method)))
                (when (or force
                          (not (equal state (frame-parameter frame '+sis-cursor-state))))
                  (set-frame-parameter frame '+sis-cursor-state state)
                  (sis--get)
                  (sis--update-cursor-color))))))))
    (add-hook 'buffer-list-update-hook #'+sis-refresh-cursor-color)

    (defun +sis--frame-cursor-color (frame)
      "Return the active theme's base cursor color for FRAME.
      Reads `cursor' face `:background' rather than `(face-background \\='cursor)'
      so `set-cursor-color' calls during input-source switches cannot overwrite it."
      (let ((color (face-attribute 'cursor :background frame)))
        (if (and (stringp color)
                 (not (string-prefix-p "unspecified" color)))
            color
          (if (eq (frame-parameter frame 'background-mode) 'dark)
              "#ffffff" "#000000"))))

    ;; Resolve cursor colors per selected frame so mixed GUI (light) + TTY (dark)
    ;; GUI (light) and TTY (dark) frames never paint an invisible cursor.
    ;; Skip in batch (`noninteractive') so `send-string-to-terminal' does not emit
    ;; raw OSC 12 escapes onto stdout.
    (defun +sis-frame-cursor-colors-a (fn &rest args)
      (unless noninteractive
        (let* ((frame (selected-frame))
               (buf (window-buffer (selected-window)))
               (other-color (face-foreground 'error frame t))
               (sis-default-cursor-color (+sis--frame-cursor-color frame))
               (sis-other-cursor-color
                (if (and (stringp other-color)
                         (not (string-prefix-p "unspecified" other-color)))
                    other-color
                  sis-other-cursor-color)))
          (set-frame-parameter frame '+sis-cursor-state
                               (cons buf (buffer-local-value 'current-input-method buf)))
          (apply fn args))))
    (advice-add 'sis--update-cursor-color :around #'+sis-frame-cursor-colors-a)

    ;; Theme change affects every live frame; a new emacsclient frame only needs
    ;; its own cursor initialized (avoiding cross-frame GUI cursor churn & TTY OSC 12 bursts).
    (defun +sis-set-cursor-color (&rest _)
      (dolist (frame (frame-list))
        (when (frame-live-p frame)
          (with-selected-frame frame
            (+sis-refresh-cursor-color t)))))
    (add-hook 'enable-theme-functions #'+sis-set-cursor-color)
    (unless (daemonp)
      (funcall #'+sis-set-cursor-color))

    ;; Walk `(frame-list)' without `force' so existing frames hit their per-frame
    ;; `+sis-cursor-state' cache (zero OSC 12 churn) while a newly attached TTY
    ;; frame initializes even if `selected-frame' still points to GUI.
    (defun +sis-set-cursor-color-for-frame (&rest _)
      (dolist (frame (frame-list))
        (when (frame-live-p frame)
          (with-selected-frame frame
            (+sis-refresh-cursor-color)))))
    (add-hook 'server-after-make-frame-hook #'+sis-set-cursor-color-for-frame)

    ;; Recover the terminal cursor color when leaving Emacs (TUI only, skip batch).
    (add-hook 'kill-emacs-hook
              (lambda (&rest _)
                (unless noninteractive
                  (sis--reset-tty-cursor-color))))

    ;; Inline-mode
    (defconst +sis-chinese-puncs "，。？！；：、（）【】「」『』“”‘’《》〈〉")
    (defconst +sis-chinese-punc-chars (string-to-list +sis-chinese-puncs))

    (defvar-local +sis-inline-pending-space-pos nil
      "Position after the space to remove before the next Chinese punctuation.")

    (defun +sis-inline-clear-space ()
      (setq-local +sis-inline-pending-space-pos nil)
      (remove-hook 'pre-command-hook #'+sis-inline-check-next-command t)
      (remove-hook 'post-self-insert-hook #'+sis-inline-remove-redundant-space t))

    (defun +sis-inline-record-space (fn &rest args)
      (let ((english-tail-p (and (eq sis--inline-lang 'english)
                                 (overlayp sis--inline-overlay)
                                 (= (point) (overlay-end sis--inline-overlay)))))
        (prog1 (apply fn args)
          (+sis-inline-clear-space)
          (when (and sis-inline-mode english-tail-p
                     (eq this-command 'self-insert-command)
                     (eq (char-before) ?\s))
            (setq-local +sis-inline-pending-space-pos (point))
            (add-hook 'pre-command-hook #'+sis-inline-check-next-command nil t)
            (add-hook 'post-self-insert-hook #'+sis-inline-remove-redundant-space nil t)))))
    (advice-add 'sis--inline-deactivate :around #'+sis-inline-record-space)

    (defun +sis-inline-check-next-command ()
      (unless (and sis-inline-mode
                   (eq this-command 'self-insert-command)
                   (eql (point) +sis-inline-pending-space-pos))
        (+sis-inline-clear-space)))

    (defun +sis-inline-remove-redundant-space ()
      (when-let* ((pos +sis-inline-pending-space-pos))
        ;; A composing input method may not have inserted anything yet.
        (unless (= (point) pos)
          (+sis-inline-clear-space)
          (when (and (> (point) pos)
                     (eq (char-before pos) ?\s)
                     (memq (char-after pos) +sis-chinese-punc-chars))
            (delete-region (1- pos) pos)))))

    ;; Chinese punc adjustment for inline mode
    (defun +sis-remove-head-space-after-cc-punc (_)
      (when (or (memq (char-before) +sis-chinese-punc-chars)
                (bolp))
        (delete-char 1)))
    (setq sis-inline-tighten-head-rule #'+sis-remove-head-space-after-cc-punc)

    ;; Leave exactly one space at the end of an inline English span.
    ;; `+sis-remove-tail-space-before-cc-punc' deletes that space whenever
    ;; the span ends, so pressing RET after English drops it.
    (setq sis-inline-tighten-tail-rule 'one)))

;; `y-or-n-p' and `read-char-choice' use `read-key' in this config.
;; Read their literal keys without changing the buffer's input-method state.
(defun +ime-read-key-without-input-method (fn &rest args)
  (let ((input-method-function nil))
    ;; Restore the buffer before unwinding the buffer-local binding.
    (save-current-buffer
      (apply fn args))))
(advice-add 'read-key :around #'+ime-read-key-without-input-method)

(if +liberime-available
    (use-package liberime
      :vc (:url "https://github.com/emacs-rime/liberime" :make "all")
      :init
      (setq liberime-shared-data-dir (expand-file-name "rime/" user-emacs-directory)
            liberime-user-data-dir liberime-shared-data-dir)
      ;; Prevent async native-comp subprocesses (e.g. compiling rimel.el,
      ;; which requires liberime at top level) from starting librime and
      ;; racing on ~/.config/emacs/rime/*.userdb/LOCK.
      (when (boundp 'native-comp-async-env-modifier-form)
        (setq native-comp-async-env-modifier-form
              (if native-comp-async-env-modifier-form
                  `(progn ,native-comp-async-env-modifier-form
                          (setq liberime-load-on-require nil))
                '(setq liberime-load-on-require nil))))
      ;; Warm Rime after a longer idle pause (20s) instead of at startup;
      ;; pressing `toggle-input-method' earlier autoloads `rimel' ->
      ;; `liberime' immediately and triggers `liberime-after-start-hook'.
      (unless noninteractive
        (run-with-idle-timer
         20 nil
         (lambda ()
           (unless (featurep 'liberime)
             (require 'liberime)
             (require 'rimel)))))
      (defun +rime-sync (&optional no-squirrel)
        "Sync Emacs Rime userdb safely and trigger Squirrel sync on macOS.
`liberime-sync' starts librime's maintenance thread asynchronously without
joining it, so poll until the session reconnects before returning.  When
NO-SQUIRREL is nil on macOS, also run `Squirrel --sync' afterwards so
Squirrel merges the newly exported .userdb.txt."
        (interactive "P")
        (require 'liberime)
        (let ((prev-schema (or (alist-get 'schema_id (ignore-errors (liberime-get-status)))
                               liberime-current-schema)))
          (liberime-sync)
          (let ((deadline (+ (float-time) 5.0))
                (ready nil))
            (while (and (not ready) (< (float-time) deadline))
              (sleep-for 0.05)
              (setq ready (ignore-errors (and (liberime-get-status) t))))
            (unless ready
              (user-error "Rime sync timed out waiting for librime session")))
          (when (and (stringp prev-schema) (not (string-empty-p prev-schema)))
            (ignore-errors (liberime-select-schema prev-schema)))
          (let ((squirrel "/Library/Input Methods/Squirrel.app/Contents/MacOS/Squirrel"))
            (if (and (not no-squirrel)
                     (eq system-type 'darwin)
                     (file-executable-p squirrel))
                (progn
                  (start-process "squirrel-sync" nil squirrel "--sync")
                  (message "Rime sync done (Emacs synced; triggered Squirrel --sync)"))
              (message "Rime sync done (Emacs synced)"))))))
  (message "init-emacs-ime: librime not found; skipping liberime, liberime-regexp, and rimel"))

(when +liberime-available
  (use-package liberime-regexp
    :vc (:url "https://github.com/roife/liberime-regexp" :rev :newest)
    :hook ((liberime-after-start . liberime-regexp-enable)
           (liberime-after-start . liberime-regexp-segment-mode))
    :config
    (setq liberime-regexp-candidate-limit 40)))

(when +liberime-available
  ;; `rimel-autoloads.el' calls `(char-displayable-p 12563)' (U+3113 ㄓ) at
  ;; autoload activation time just to pick the input-method title string
  ;; (which `+ime-hide-input-method-title' hides anyway).  On macOS GUI,
  ;; querying a Bopomofo glyph before font setup triggers a ~265ms CoreText
  ;; system font scan.  Short-circuit `char-displayable-p' while registering
  ;; `rimel' so `register-input-method' falls back to "中" instantaneously.
  (let ((orig-cdp (symbol-function 'char-displayable-p)))
    (unwind-protect
        (progn
          (fset 'char-displayable-p #'ignore)
          (use-package rimel
            :init
            (setq default-input-method "rimel"
                  rimel-show-candidate 'posframe
                  rimel-inline-preedit t
                  rimel-candidate-show-preedit nil
                  rimel-posframe-style 'horizontal
                  rimel-posframe-properties nil
                  rimel-candidate-label-format "%d "
                  rimel-page-indicator-format "%d%s"
                  rimel-disable-predicates '(rimel-predicate-prog-in-code-p
                                             rimel-predicate-after-alphabet-char-p
                                             rimel-predicate-current-uppercase-letter-p
                                             rimel-predicate-org-in-src-block-p
                                             rimel-predicate-org-latex-mode-p
                                             rimel-predicate-tex-math-or-command-p))
            :config
            ;; Apply faces here rather than in `:custom-face' (which expands eagerly at
            ;; top level before theme/font init).
            (set-face-attribute 'rimel-candidate-label-face nil
                                :inherit 'font-lock-comment-face :height 0.85)
            (set-face-attribute 'rimel-page-indicator-face nil
                                :inherit 'font-lock-comment-face :height 0.85)
            (set-face-attribute 'rimel-highlight-face nil
                                :inherit 'hl-line)
            ;; TTY: candidates in the echo area; posframe would draw a tty child
            ;; frame over buffer text and can flicker on redraw (TUI analysis P3-4).
            ;; `rimel-show-candidate' is a global defcustom read at show time, so
            ;; bind it per selected frame instead of fixing it once at init: a
            ;; daemon would otherwise decide from its own startup frame.
            (defun +rimel-show-candidate-for-frame (fn &rest args)
              "Call FN with `rimel-show-candidate' fitted to the selected frame."
              (let ((rimel-show-candidate
                     (if (display-graphic-p)
                         rimel-show-candidate
                       'prompt)))
                (apply fn args)))
            (dolist (target '(rimel--show-candidates rimel--hide-candidates))
              (unless (advice-member-p #'+rimel-show-candidate-for-frame target)
                (advice-add target :around #'+rimel-show-candidate-for-frame)))
            ;; Align composing keybindings with Squirrel / default.custom.yaml:
            ;; deletion (S-<delete>, C-<delete> alongside built-in C-k), syllable
            ;; navigation (S-<tab>/<backtab>, M-<left>/<right> -> Alt), and S-<return>.
            (dolist (binding '(("S-<delete>" . "S-<delete>")
                               ("C-<delete>" . "C-<delete>")
                               ("S-<tab>"    . "S-<tab>")
                               ("<backtab>"  . "S-<tab>")
                               ("M-<left>"   . "A-<left>")
                               ("M-<right>"  . "A-<right>")
                               ("S-<return>" . "S-<return>")))
              (unless (assoc (car binding) rimel-keymap)
                (setq rimel-keymap (append rimel-keymap (list binding)))))))
      (fset 'char-displayable-p orig-cdp))))

(provide 'init-emacs-ime)
