;;; -*- lexical-binding: t -*-

(use-package gptel
  :straight t
  :commands (gptel gptel-send gptel-mode gptel-menu gptel-rewrite)
  :init
  (setq gptel-model 'auto/deepseek-flash
        gptel-default-mode 'org-mode)
  ;; Pi reads Magpie's menu-bar picker from WebKit local storage.
  ;; `auto' is not that choice: it is WorkBuddy's own model id and
  ;; always resolves there.  Defined in :init so agent-shell can read
  ;; it without loading gptel.  gptel does not follow the picker.
  ;; WebKit rebuilds the container hash whenever it recreates the app's
  ;; website data, so locate the store by wildcard instead of hardcoding a
  ;; hash; (FILE . MTIME) is reused for 30 seconds so repeated model lookups
  ;; neither crawl WebKit's tree nor fork `sqlite3'.
  (defconst +gptel-magpie-store-pattern
    (expand-file-name
     (concat "Library/WebKit/com.yetone.magpie/WebsiteData/Default/"
             "*/*/LocalStorage/localstorage.sqlite3")
     "~"))

  (defvar +gptel-magpie-store-cache-ttl 30
    "Seconds to keep the resolved Magpie store path, mtime and model id.")

  (defvar +gptel-magpie-model--cache nil
    "List (FILE MTIME CACHED-AT MODEL) cached by `+gptel-magpie-model'.")

  (defun +gptel-magpie-store ()
    "Return the newest Magpie store as (FILE . MTIME), or nil.
Wildcards tolerate WebKit rebuilding the container hash; the model cache
calls this only when it is empty or expired."
    (let ((newest
           (car (sort (file-expand-wildcards +gptel-magpie-store-pattern t)
                      (lambda (a b)
                        (time-less-p
                         (file-attribute-modification-time (file-attributes b))
                         (file-attribute-modification-time (file-attributes a))))))))
      (when newest
        (cons newest
              (file-attribute-modification-time (file-attributes newest))))))

  (defun +gptel-magpie--read-model (store)
    "Read the model id from the sqlite STORE, or nil when unreadable."
    (when (and store
               (file-exists-p store)
               (executable-find "sqlite3"))
      (with-temp-buffer
        (when (eql 0 (call-process
                      "sqlite3" nil (list (current-buffer) nil) nil
                      "-readonly" store
                      "select hex(value) from ItemTable where key='magpie.model'"))
          (let* ((hex (string-trim (buffer-string)))
                 (len (length hex)))
            (when (and (> len 0)
                       (zerop (% len 4))
                       (string-match-p "\\`[0-9A-Fa-f]+\\'" hex))
              (let ((bytes nil)
                    (i 0))
                (while (< i len)
                  (push (string-to-number (substring hex i (+ i 2)) 16) bytes)
                  (setq i (+ i 2)))
                (string-trim
                 (decode-coding-string
                  (apply #'unibyte-string (nreverse bytes))
                  'utf-16-le)))))))))

  (defun +gptel-magpie-model ()
    "Return the model currently chosen in Magpie's gateway picker.
WebKit stores the value as a UTF-16LE blob.  The result is cached with the
store's path and mtime for `+gptel-magpie-store-cache-ttl' seconds: within
the TTL neither the filesystem lookup nor `sqlite3' runs, and after it only
a changed (file . mtime) triggers another read.  Fall back to `gptel-model'
when the store cannot be read."
    (let* ((cache +gptel-magpie-model--cache)
           (now (float-time))
           (fresh (and cache
                       (<= (- now (nth 2 cache))
                           +gptel-magpie-store-cache-ttl))))
      (if fresh
          ;; Within the TTL: reuse both the path and the model id.
          (or (nth 3 cache) gptel-model)
        (let ((store (+gptel-magpie-store)))
          (cond
           ((null store)
            gptel-model)
           ;; Same file and mtime: keep the model, only refresh the clock.
           ((and cache
                 (equal (car store) (nth 0 cache))
                 (equal (cdr store) (nth 1 cache)))
            (setf (nth 2 cache) now)
            (or (nth 3 cache) gptel-model))
           ;; New or rewritten store: read it once and refresh the cache.
           (t
            (let ((model (+gptel-magpie--read-model (car store))))
              (setq +gptel-magpie-model--cache
                    (list (car store) (cdr store) now model))
              (or model gptel-model))))))))

  :config
  ;; A host other than api.openai.com uses /v1/chat/completions.
  ;; Streaming is ignored unless the backend sets :stream, and a model
  ;; missing from :models is dropped.  gptel-backend is buffer-local.
  (setq-default gptel-backend
                (gptel-make-openai "Magpie"
                  :host "127.0.0.1:3425"
                  :protocol "http"
                  :stream t
                  :key (lambda () "magpie")
                  :models '(auto/deepseek-flash)))
  (add-hook 'gptel-post-stream-hook #'gptel-auto-scroll)
  (add-hook 'gptel-post-response-functions #'gptel-end-of-response))

(use-package gptel-magit
  :straight (gptel-magit :type git :host github :repo "roife/gptel-magit")
  :hook ((magit-mode . gptel-magit-install))
  :config
  (setq gptel-magit-body-length 72
        gptel-magit-commit-prompt (cdr (assoc "Conventional Commits" gptel-magit-commit-styles-alist))))

;; [+gptel-quick] Standalone quick queries built directly on `gptel-request'
(defvar gptel-max-tokens)
(defvar embark-general-map)
(defvar embark-region-map)
(declare-function gptel-request "gptel")

(defvar +gptel-quick-word-count 50
  "Approximate word count used to derive `gptel-max-tokens' for quick queries.")

(defun +gptel-quick--buffer-name (action)
  "Return the result buffer name for ACTION."
  (format "*gptel-quick: %s*" action))

(defun +gptel-quick--setup-result-buffer (action source)
  "Return the result buffer for ACTION, documenting SOURCE.
Reuse the buffer across rounds, clearing stale contents and setting
up the header line, major mode and word wrapping."
  (let ((buffer (get-buffer-create (+gptel-quick--buffer-name action))))
    (with-current-buffer buffer
      (erase-buffer)
      (if (fboundp 'markdown-ts-mode)
          (markdown-ts-mode)
        (text-mode))
      (visual-line-mode 1)
      (setq header-line-format
            (format "gptel-quick %s · from %s" action source)))
    buffer))

(defun +gptel-quick--insert-chunk (buffer chunk)
  "Append CHUNK at the end of the result BUFFER."
  (with-current-buffer buffer
    (goto-char (point-max))
    (insert chunk)))

(defun +gptel-quick--show-buffer (buffer)
  "Display the result BUFFER, keeping focus.
Reuse an existing window when one already shows BUFFER; otherwise let
`split-window-sensibly' pick the direction from the window size
(`split-window-preferred-direction' defaults to `longest' in Emacs 31:
landscape frames split left-right, portrait frames top-bottom)."
  ;; NOTE: `display-buffer-below-selected' would force a top-bottom
  ;; split on every frame, including wide ones.
  (display-buffer buffer
                  '((display-buffer-reuse-window
                     display-buffer-pop-up-window))))

(defun +gptel-quick--display-buffer-callback (response info)
  "gptel-request callback rendering RESPONSE into the result buffer.
INFO is gptel's request info; its :context is (ACTION SOURCE-BUFFER-NAME)
as passed by `+gptel-quick--request'.  Append RESPONSE when it is a
streaming chunk, display the buffer once the stream ends (RESPONSE is t),
and report quietly on failure."
  (let* ((context (plist-get info :context))
         (action (or (nth 0 context) 'quick))
         (source (or (nth 1 context) "?"))
         (buffer (or (get-buffer (+gptel-quick--buffer-name action))
                     (+gptel-quick--setup-result-buffer action source))))
    (pcase response
      ((pred stringp)
       (+gptel-quick--insert-chunk buffer response)
       ;; NOTE: curl's non-streaming path calls the callback once with
       ;; the whole response and never sends the `t' completion signal
       ;; (see `gptel-curl--sentinel'), so show here when INFO says the
       ;; request did not stream.
       (unless (plist-get info :stream)
         (+gptel-quick--show-buffer buffer)
         (message "gptel-quick: %s response is in %s"
                  action (buffer-name buffer))))
      ('t
       (+gptel-quick--show-buffer buffer)
       (message "gptel-quick: %s response is in %s" action (buffer-name buffer)))
      ((pred null)
       (message "gptel-quick failed: %s"
                (or (plist-get info :error) (plist-get info :status) "unknown")))
      ;; NOTE: reasoning and tool chunks arrive as cons cells
      ;; (streaming deepseek models send `reasoning' chunks).  Only
      ;; nil means failure, so these are silently skipped.
      (_ nil))))

(defun +gptel-quick--request (query-text system-message &optional limit-response action word-count)
  "Send QUERY-TEXT to `gptel-request' with SYSTEM-MESSAGE into ACTION's buffer.
When LIMIT-RESPONSE is non-nil, cap `gptel-max-tokens' from QUERY-TEXT
length and WORD-COUNT (defaulting to `+gptel-quick-word-count')."
  (when (or (null query-text) (string-empty-p query-text))
    (user-error "Nothing to send to gptel"))
  (unless (featurep 'gptel)
    (require 'gptel))
  (let* ((action (or action 'quick))
         (count (or word-count +gptel-quick-word-count))
         (gptel-max-tokens
          (when limit-response
            (floor (+ (sqrt (length query-text))
                      (* 2.5 count))))))
    (+gptel-quick--setup-result-buffer action (buffer-name))
    (gptel-request query-text
      :system system-message
      ;; NOTE: `gptel-request' defaults :stream to nil, and a
      ;; non-streaming run never sends the `t' completion
      ;; signal that displays the buffer.  gptel still gates
      ;; this on `gptel-stream', `gptel-use-curl' and the
      ;; backend's own :stream flag.
      :stream t
      :context (list action (buffer-name))
      :callback #'+gptel-quick--display-buffer-callback)))

(defun +gptel-quick (query-text &optional count)
  "Briefly explain QUERY-TEXT (active region or sexp at point) in a result buffer.
Optional prefix argument COUNT overrides `+gptel-quick-word-count'."
  (interactive
   (list (if (use-region-p)
             (buffer-substring-no-properties (region-beginning) (region-end))
           (thing-at-point 'sexp t))
         current-prefix-arg))
  (let ((count (if count (prefix-numeric-value count) +gptel-quick-word-count)))
    (+gptel-quick--request
     query-text
     (format "Explain in %d words or fewer." count)
     t 'quick count)))

(defun +gptel-quick-region-or-buffer (system-message &optional limit-response thing action)
  "Run a quick `gptel-request' on the active region, THING, or the buffer.
Send SYSTEM-MESSAGE as the system prompt.  When LIMIT-RESPONSE is non-nil,
apply the word-count-derived token limit.  Stream results into ACTION's
reusable result buffer."
  (let ((query-text
         (cond
          ((use-region-p)
           (buffer-substring-no-properties (region-beginning) (region-end)))
          (thing
           (or (thing-at-point thing t)
               (user-error "No %s at point" thing)))
          (t
           (buffer-substring-no-properties (point-min) (point-max))))))
    (when (string-empty-p query-text)
      (user-error "Buffer is empty"))
    (+gptel-quick--request query-text system-message limit-response action)))

(defmacro +gptel-quick-define-command (name doc prompt &optional limit thing action)
  "Define NAME as a quick gptel action over the region or buffer."
  `(defun ,name ()
     ,doc (interactive)
     (+gptel-quick-region-or-buffer ,prompt ,limit ,thing ,action)))

(+gptel-quick-define-command +gptel-quick-explain
                             "Explain the active region, or the whole buffer, in Chinese."
                             "Explain in clear Chinese, preserving necessary context and details." t nil 'explain)

(+gptel-quick-define-command +gptel-quick-translate-to-chinese
                             "Translate the active region, or the whole buffer, to Chinese."
                             "Translate into fluent Chinese." nil nil 'translate)

(+gptel-quick-define-command +gptel-quick-summarize
                             "Summarize the active region, or the whole buffer, in Chinese."
                             "Summarize in Chinese while preserving details and key information." t nil 'summarize)

(+gptel-quick-define-command +gptel-quick-dict
                             "Explain the word at point in dictionary style."
                             "Given a word, explain it in the style of a concise English dictionary entry,
and add accurate Chinese translations for each sense. Preserve the compact dictionary
format in plain text rather than giving a long explanatory article or markdown document.
No need for chinese in sentences.

Use this format:
*word* syllable division | pronunciation | part of speech (inflections)

1. English definition **中文**
     *Example sentence.*
 | Sub-sense or extended meaning **中文**
     *Example sentence.*
• ...
2. English definition **中文**
     *Example sentence.*"
                             nil 'word 'dict)

(keymap-global-set "C-c g e" #'+gptel-quick-explain)
(keymap-global-set "C-c g t" #'+gptel-quick-translate-to-chinese)
(keymap-global-set "C-c g s" #'+gptel-quick-summarize)
(keymap-global-set "C-c g d" #'+gptel-quick-dict)

(with-eval-after-load 'embark
  (keymap-set embark-general-map "?" #'+gptel-quick)
  (keymap-set embark-region-map "E" #'+gptel-quick-explain)
  (keymap-set embark-region-map "T" #'+gptel-quick-translate-to-chinese)
  (keymap-set embark-region-map "S" #'+gptel-quick-summarize)
  (keymap-set embark-region-map "D" #'+gptel-quick-dict))

(use-package agent-shell
  :straight t
  :bind (("C-c g a" . agent-shell)
         ("C-c g p" . agent-shell-prompt-compose)
         ("C-c g w" . agent-shell-send-dwim)
         :map agent-shell-mode-map
         ;; Leave M-<return> on `agent-shell-submit-override`, which steers a
         ;; busy turn.  A plain newline stays on shell-maker's S-<return>.
         ("C-c C-h" . agent-shell-help-menu)
         ("C-c C-q" . agent-shell-prompt-queue)
         ("C-c C-e" . agent-shell-prompt-steer))
  :custom-face
  (agent-shell-section-heading ((t (:inherit font-lock-function-name-face :height 0.9))))
  (agent-shell-section-annotation ((t (:inherit shadow :height 0.8))))
  :preface
  (defun +agent-shell-dot-subdir (subdir)
    "Return the centralized Agent Shell data directory for SUBDIR."
    (let* ((cwd (directory-file-name (agent-shell-cwd)))
           (name (file-name-nondirectory cwd))
           (slug (replace-regexp-in-string
                  "[^[:alnum:]._-]+" "-" (if (string-empty-p name) "root" name)))
           (project-key
            (format "%s-%s" slug (substring (secure-hash 'sha1 cwd) 0 10))))
      (expand-file-name
       (file-name-concat project-key ".agent-shell" subdir)
       (locate-user-emacs-file "var/agent-shell/"))))
  :init
  (defun +agent-shell-pi-model-id (model)
    "Prefix MODEL with magpie/ unless it already names that provider.
Pi treats the text before the first slash as the provider, so
`workbuddy/auto' must be sent as `magpie/workbuddy/auto'."
    (let ((name (if (symbolp model) (symbol-name model) model)))
      (if (string-prefix-p "magpie/" name)
          name
        (concat "magpie/" name))))

  (defun +agent-shell-pi-magpie-model-id ()
    "Return Magpie's current picker model for a new Pi session."
    (+agent-shell-pi-model-id (+gptel-magpie-model)))

  (defun +agent-shell-pi-make-agent-config ()
    "Pi config that follows Magpie's gateway picker."
    (let ((config (agent-shell-pi-make-agent-config)))
      (setf (alist-get :default-model-id config)
            #'+agent-shell-pi-magpie-model-id)
      config))

  (setq agent-shell-agent-configs '(+agent-shell-pi-make-agent-config)
        agent-shell-preferred-agent-config 'pi
        agent-shell-context-sources nil
        agent-shell-mcp-servers nil
        agent-shell-session-restore-verbosity 'full
        agent-shell-show-welcome-message nil
        agent-shell-chat-mode-enabled nil
        agent-shell-header-style 'text
        agent-shell-activity-group-expand-by-default 'latest
        agent-shell-markdown-table-zebra-stripe nil
        agent-shell-dot-subdir-function #'+agent-shell-dot-subdir
        agent-shell-show-context-usage-indicator 'detailed
        agent-shell-file-display-action '((display-buffer-reuse-window display-buffer-pop-up-window)))
  :config
  (defun +agent-shell-header-option (option shell-buffer)
    "Render OPTION with a menu that updates SHELL-BUFFER's session."
    (let* ((id (map-elt option :id))
           (current (map-elt option :current-value))
           (name (map-elt option :name))
           (label (agent-shell--config-option-value-name option current))
           (menu (make-sparse-keymap name))
           (map (make-sparse-keymap)))
      (dolist (choice (reverse (agent-shell--config-option-value-choices option)))
        (let ((value (map-elt (cdr choice) :value)))
          (define-key menu (vector (intern (format "value-%s" value)))
                      `(menu-item ,(car choice)
                                  (lambda () (interactive)
                                    (agent-shell-set-config-option-value
                                     :shell-buffer ,shell-buffer :id ,id :value ,value))
                                  :button (:toggle . ,(equal value current))))))
      (define-key map [header-line down-mouse-1] #'ignore)
      (define-key map [header-line mouse-1] menu)
      (propertize (if (equal id "fast-mode") (concat "Fast " label) label)
                  'face (pcase current
                          ("on" 'success)
                          ("off" 'shadow)
                          ("plan" 'warning)
                          (_ 'font-lock-constant-face))
                  'help-echo (format "%s: %s" name label)
                  'mouse-face 'mode-line-highlight
                  'local-map map)))

  (defun +agent-shell-extend-header-model (original state &rest args)
    "Append clickable collaboration and Fast mode options to the header."
    (let* ((model (apply original state args))
           (parts
            (cons (map-elt model :context-indicator)
                  (cl-loop for option in (agent-shell--config-options state)
                           when (member (map-elt option :id) '("collaboration_mode" "fast-mode"))
                           collect (+agent-shell-header-option option (current-buffer))))))
      (setf (map-elt model :context-indicator)
            (when-let* ((parts (delq nil parts)))
              (string-join parts " · ")))
      model))
  (advice-add 'agent-shell--make-header-model :around #'+agent-shell-extend-header-model)

  (advice-add #'agent-shell--update-bootstrapping-fragment :override #'ignore))

(use-package agent-shell-fork-tree
  :straight (:type git :host github :repo "roife/agent-shell-fork-tree")
  :hook (agent-shell-mode . agent-shell-fork-tree-mode)
  :custom
  (agent-shell-fork-tree-auto-rebuild nil)
  :bind (("C-c g f" . agent-shell-fork-tree)))

(use-package agent-shell-btw
  :straight (:type git :host github :repo "roife/agent-shell-btw")
  :bind (("C-c g b" . agent-shell-btw))
  :init
  (with-eval-after-load 'agent-shell
    (keymap-set agent-shell-mode-map "C-c b" #'agent-shell-btw))
  (with-eval-after-load 'agent-shell-viewport
    (keymap-set agent-shell-viewport-edit-mode-map "C-c b" #'agent-shell-btw)
    (keymap-set agent-shell-viewport-view-mode-map "C-c b" #'agent-shell-btw)))

(use-package agent-shell-links
  :straight (:type git :host github :repo "ultronozm/agent-shell-links.el")
  :commands (agent-shell-links-bookmark-enable
             agent-shell-links-org-follow
             agent-shell-links-org-store)
  :hook (agent-shell-mode . agent-shell-links-bookmark-enable)
  :init
  (with-eval-after-load 'ol
    (org-link-set-parameters
     "agent-shell"
     :follow #'agent-shell-links-org-follow
     :store #'agent-shell-links-org-store)))

(use-package agent-shell-tramp
  :straight (:type git :host github :repo "junyi-hou/agent-shell-tramp")
  :after agent-shell
  :demand t
  :init
  (setq agent-shell-tramp-transcript-directory
        (expand-file-name
         (locate-user-emacs-file "var/agent-shell/remote-transcripts/")))
  :config
  (agent-shell-tramp-mode 1))

(use-package agent-shell-attention
  :straight t
  :commands agent-shell-attention-mode
  :hook (agent-shell-mode . +agent-shell-attention-enable)
  :bind (("C-c g j" . agent-shell-attention-jump)
         ("C-c g l" . agent-shell-attention-dashboard))
  :preface
  (defun +agent-shell-attention-enable ()
    "Enable global Agent Shell attention tracking on first use."
    (unless (bound-and-true-p agent-shell-attention-mode)
      (agent-shell-attention-mode 1)))
  :init
  (setq agent-shell-attention-render-function 'agent-shell-attention-render-active
        agent-shell-attention-show-zeros nil
        agent-shell-attention-notify-function nil))

(use-package agent-recall
  :straight (:type git :host github :repo "mrx-xo/agent-recall")
  :hook (agent-shell-mode . agent-recall-track-sessions)
  :bind (("C-c g h" . agent-recall-browse)
         ("C-c g u" . agent-recall-resume))
  :init
  (setq agent-recall-search-paths
        (list user-emacs-directory
              (expand-file-name "src" "~")
              (expand-file-name "~/.config")
              (expand-file-name "var/agent-shell" user-emacs-directory))
        agent-recall-max-depth 3
        agent-recall-search-function 'consult-ripgrep
        agent-recall-browse-sort 'modified-desc
        agent-recall-resume-continue-transcript t))

(use-package agent-recall-consult
  :bind ("C-c g /" . agent-recall-consult-search)
  :init
  (setq agent-recall-consult-resumable-only nil))

(use-package agent-review
  :straight (:type git :host github :repo "nineluj/agent-review")
  :commands agent-review
  :bind ("C-c g r" . +agent-review-grok)
  :preface
  (defun +agent-review-grok ()
    "Review staged and unstaged Git changes with Grok Build."
    (interactive)
    (require 'agent-review)
    (require 'agent-shell-xai)
    (agent-review (agent-shell-xai-make-grok-config))))

(when (eq system-type 'darwin)
  (use-package whispr
    :straight nil
    ;; :load-path 只接受字符串或字符串列表；写 "~/..." 即可，由 Emacs load 展开。
    :load-path "~/repo/longzhen-project/emacs-whispr/code-root/emacs-whispr/lisp"
    :commands (whispr-dictate
               whispr-meeting
               whispr-meeting-offline
               whispr-meeting-online
               whispr-stop
               whispr-pause-or-resume
               whispr-transcribe-file
               whispr-history
               whispr-search
               whispr-export
               whispr-doctor
               whispr-meeting-rename-speaker)
    :init
    ;; V3：FireRedASR-2 高精度定稿 + 480ms 流式预览；停录 60 秒自动断连回收核心内存。
    ;; V4：会议双场景默认 auto（跟随系统内录开关）、远场增强默认 auto（线下自动开启）。
    (setq whispr-engine "firered"
          whispr-meeting-engine "firered"
          whispr-language "zh"
          whispr-meeting-default-scene 'auto
          whispr-farfield-agc 'auto
          ;; 设为 nil 可关闭流式预览，约省 540 MB 内存。
          whispr-streaming-preview t
          whispr-idle-disconnect-seconds 60
          whispr-live-refine t
          whispr-llm-base-url "http://127.0.0.1:3425/v1"
          whispr-llm-api-format 'openai-chat
          whispr-llm-model "group/deepseek-flash"
          whispr-llm-api-key "magpie")))

(provide 'init-emacs-ai)
