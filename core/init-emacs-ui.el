;; -*- lexical-binding: t; -*-

;; Optimization
(setq
 ;; Inhibits fontification while receiving input, which should help a little with scrolling performance.
 redisplay-skip-fontification-on-input t

 ;; [Selected-window]
 cursor-in-non-selected-windows nil

 ;; Font compacting can be terribly expensive, but may increase memory use
 inhibit-compacting-font-caches t)


;; [Cursor] disable blinking
(blink-cursor-mode -1)

;; [Line & column numbers] relative line numbers, plus column number in mode-line
(+setopt! display-line-numbers-type 'relative)
(global-display-line-numbers-mode 1)
(column-number-mode 1)

;; Reading/chat UIs and prose writing buffers (Org/Markdown) get no line numbers.
;; An explicit (display-line-numbers-mode -1) in a major mode's hook makes the
;; globalized mode skip that buffer for good (Emacs >= 24.1), so this reads as
;; "never on" rather than "on, then off".
(defun +line-numbers-off-h ()
  "Turn off display-line-numbers-mode in the current buffer."
  (display-line-numbers-mode -1))

(add-hook! (telega-chat-mode-hook telega-root-mode-hook telega-image-mode-hook
                                  telega-webpage-mode-hook elfeed-search-mode-hook elfeed-show-mode-hook
                                  elfeed-tree-mode-hook mu4e-main-mode-hook mu4e-headers-mode-hook
                                  mu4e-view-mode-hook mu4e-compose-mode-hook mu4e-raw-view-mode-hook
                                  ghostel-mode-hook org-mode-hook markdown-ts-mode-hook
                                  markdown-mode-hook)
  #'+line-numbers-off-h)

;; [Fringes] Indicate eob lines (`indicate-buffer-boundaries' defaults to nil)
(setq indicate-empty-lines t)

;; Better fringe symbol
(let ((dots [#b00110000
             #b00110000
             #b00000000
             #b00110000
             #b00110000
             #b00000000
             #b00110000
             #b00110000]))
  (define-fringe-bitmap 'right-curly-arrow dots)
  (define-fringe-bitmap 'left-curly-arrow dots))
(define-fringe-bitmap 'right-arrow
  [#b00000000
   #b00000000
   #b00001110
   #b00001110
   #b00001110
   #b00000000
   #b00000000
   #b00000000])
(define-fringe-bitmap 'left-arrow
  [#b00000000
   #b00000000
   #b00000000
   #b01110000
   #b01110000
   #b01110000
   #b00000000
   #b00000000])

;; Allow [resize] by pixels.
(setq frame-resize-pixelwise t
      window-resize-pixelwise t)

;; Suppress GUI features for consistency
(setq use-file-dialog nil
      use-dialog-box nil)


;; Disable menu/tool/scroll bars in daemon/client frames (no-op if already off)
(add-hook! after-make-frame-functions
  (defun +disable-frame-chrome (&optional frame)
    "Keep daemon/client frames from restoring menu/tool/scroll bars."
    (let ((frame (or frame (selected-frame))))
      (when (frame-live-p frame)
        (unless (eql (frame-parameter frame 'menu-bar-lines) 0)
          (set-frame-parameter frame 'menu-bar-lines 0))
        (when (display-graphic-p frame)
          (unless (eql (frame-parameter frame 'tool-bar-lines) 0)
            (set-frame-parameter frame 'tool-bar-lines 0))
          (when (frame-parameter frame 'vertical-scroll-bars)
            (set-frame-parameter frame 'vertical-scroll-bars nil)))))))

;; [Minibuffer]
;; Allow minibuffer commands while in the minibuffer.
(setq enable-recursive-minibuffers t
      echo-keystrokes 0.02)
(use-package mb-depth
  :init
  (defun +mb-depth-enable-once ()
    (remove-hook 'minibuffer-setup-hook #'+mb-depth-enable-once)
    (unless (bound-and-true-p minibuffer-depth-indicate-mode)
      (minibuffer-depth-indicate-mode 1)))
  (add-hook 'minibuffer-setup-hook #'+mb-depth-enable-once -90)
  (run-with-idle-timer 1.0 nil #'+mb-depth-enable-once))
;; Keep the cursor out of the read-only portions of the minibuffer.
;; `+setopt!' triggers `minibuffer-prompt-properties--setter', which installs
;; `cursor-intangible-mode' on `minibuffer-setup-hook' without loading `cus-edit'.
(+setopt! minibuffer-prompt-properties '(read-only t
                                         cursor-intangible t
                                         face minibuffer-prompt))
;; Allow emacs to query passphrase through minibuffer
(setq epg-pinentry-mode 'loopback)

;; CJK uses LXGW WenKai. It is proportional, so it is not the same width as PragmataPro.
(defconst +default-font "PragmataPro 14")
(defconst +org-font "PragmataPro Liga 14")

(defvar +default-fontset-configured-p nil
  "Non-nil after symbol and emoji entries have been added to the default fontset.")

(defun +set-face-family-like-default (face)
  "Make FACE use the family of `default' without fixing its size or style."
  (set-face-attribute face nil
                      :family (face-attribute 'default :family nil 'default)
                      :height 'unspecified
                      :weight 'unspecified
                      :slant 'unspecified))

(defvar +org-font-available 'unchecked
  "Cached result of checking whether `+org-font' is installed.")

(add-hook! org-mode-hook
  (defun +org-set-buffer-font ()
    "Set this Org buffer's face to `+org-font' when available."
    (when (display-graphic-p)
      (when (eq +org-font-available 'unchecked)
        (setq +org-font-available
              (not (null (find-font (font-spec :family "PragmataPro Liga"))))))
      (when +org-font-available
        (let ((face 'org-mode-font-face))
          (unless (facep face)
            (make-face face)
            (set-face-attribute face nil :font +org-font))
          (buffer-face-set face))))))

(add-hook! server-after-make-frame-hook :unless-daemonp-call-immediately
  (defun +setup-fonts ()
    "Setup global GUI fonts once, falling back cleanly when preferred fonts are absent."
    (when (and (display-graphic-p) (not +default-fontset-configured-p))
      (when-let* ((font (seq-find (lambda (name)
                                    (find-font (font-spec :name name)))
                                  (list +default-font "SF Mono 14" "Menlo 14"))))
        (set-face-attribute 'default nil :font font :weight 'normal))
      (dolist (face '(fixed-pitch fixed-pitch-serif variable-pitch))
        (+set-face-family-like-default face))

      (when (find-font (font-spec :family "LXGW WenKai"))
        (dolist (charset '(han kana hangul cjk-misc bopomofo))
          (set-fontset-font t charset (font-spec :family "LXGW WenKai"))))

      (setq use-default-font-for-symbols nil)
      (let (chosen)
        (dolist (family '("PragmataPro" "Apple Symbols"))
          (when (and (not chosen)
                     (find-font (font-spec :family family)))
            (set-fontset-font t 'symbol (font-spec :family family) nil 'prepend)
            (setq chosen t))))
      (when (find-font (font-spec :family "Apple Color Emoji"))
        (let ((spec (font-spec :family "Apple Color Emoji")))
          ;; Also cover EYE and CARD INDEX DIVIDERS, which macOS otherwise
          ;; draws as text. Do not use the `unicode' charset: that overrides
          ;; the Latin font.
          (dolist (target '(emoji #x1F441 #x1F5C2))
            (set-fontset-font t target spec))))
      (setq +default-fontset-configured-p t))))

;; Smooth Scroll (less "jumpy" than defaults)
(+setopt! mouse-wheel-scroll-amount '(2 ((shift) . hscroll)))
(setq mouse-wheel-scroll-amount-horizontal 1
      mouse-wheel-progressive-speed nil)

;; Load theme
;; Don't prompt to confirm theme safety. This avoids problems with
;; first-time startup on Emacs > 26.3.
(setq custom-safe-themes t)

;; [window-divider] Display window divider
(setq window-divider-default-places t
      window-divider-default-bottom-width 0
      window-divider-default-right-width 1)
(add-hook! window-setup-hook #'window-divider-mode)

;; [ligature] ligature support for Emacs
(use-package ligature
  :straight t
  ;; Org hides emphasis delimiters with text properties.  Font ligatures can
  ;; still shape those invisible delimiters together with visible content
  ;; (for example, the final `*=' in `=path/**='), leaking part of the hidden
  ;; delimiter into the rendered glyph.  Keep ligatures out of Org buffers, and
  ;; skip TTY frames where font ligatures cannot render.
  :preface
  (defun +ligature-mode-maybe ()
    "Enable `ligature-mode' only on graphical frames."
    (when (display-graphic-p)
      (ligature-mode 1)))
  :hook (prog-mode . +ligature-mode-maybe)
  :config
  ;; Enable MonoLisaCode ligatures in programming modes
  (ligature-set-ligatures '(prog-mode)
                          '(;; Arrows
                            "<-" "<--" "<---" "<<-" "<-<" "->" "->>" "-->"
                            "--->" ">->" "<->" "<-->" "<--->" "<---->"
                            "<=" "<==" "<===" "<<=" "<=<" "=>" "=>>" "==>"
                            "===>" ">=>" "<=>" "<==>" "<===>" "<====>" ">>="
                            "<~" "<~~" "<~~~" "<<~" "<~<" "~>" "~>>" "~~>"
                            "~~~>" ">~>" "<~>" "<~~>" "<~~~>" "<~~~~>"
                            ;; Tags and triangles
                            "<!--" "<!---" "</" "/>" "</>" "<>" "<|" "<||"
                            "<|||" "<|>" "|>" "||>" "|||>"
                            ;; Equality, chaining, and centered operators
                            "==" "===" "!=" "!==" "!===" ">=" "<<" "<<<" ">>" ">>>"
                            ":=" ":-" ":+" "<*" "<*>" "*>" "+:" "-:" "=:"
                            "<***>" "<:" ":>" "*-" "-*" "*=" "=*" "*+" "+*"
                            "<:>" ">*" "*<" "::=" ":<" ">:" "~=" "~-" "-~"
                            ;; Comments, punctuation, and connected runs
                            "/*" "*/" "::" ":::" "!!" "!!." ".." "..." ".?"
                            "?:" "?." "??" ";;" "||" "|||" "//" "///" "\\\\"
                            "+++" "++++" "---" "----" "___" "____" "###" "####"
                            "~~~" "~~~~")))

(setq frame-title-format
      '((:eval (or buffer-file-truename "%b"))))

(provide 'init-emacs-ui)
