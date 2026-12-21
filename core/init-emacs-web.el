;;; -*- lexical-binding: t -*-

(defvar +elfeed-local-dir (no-littering-expand-var-file-name "rss/")
  "Directory for local Atom feeds under no-littering `var/rss/'.")

(defvar +elfeed-hn-atom
  (expand-file-name "hackernews.atom" +elfeed-local-dir)
  "Path of the HN Atom file written by scripts/hn-elfeed.py.")

(defun +elfeed-file-feed (filename &rest tags)
  "Build an Elfeed feed entry for local FILENAME under
`+elfeed-local-dir' with TAGS."
  (cons (concat "file://" (expand-file-name filename +elfeed-local-dir)) tags))
(defun +elfeed-hn-feed (&rest tags)
  "Build the Hacker News file:// feed entry with TAGS (default hackernews)."
  (cons (concat "file://" +elfeed-hn-atom) (or tags '(hackernews))))

(defun +elfeed-feed-url (feed)
  "Return the URL string of FEED (string or (url . tags) entry)."
  (if (stringp feed) feed (car feed)))

(defvar +elfeed-ithome-url "https://rsshub.rssforever.com/ithome/it"
  "IT之家「IT 资讯」分类源（RSSHub）。官网总 RSS 混入智车之家通稿。")

;; V2EX hard ads: scoped to v2ex.com in `+elfeed-tag-promo-entry'.
(defvar +elfeed-ad-title-regexp
  (rx (or "中转" "机场" "[招聘]" "[接活]" "[广告]" "免费领"))
  "Title regexp for V2EX-style hard ads.")

;; IT之家 product PR: brand × shelf signal, minus industry-news exclusions.
(defvar +elfeed-pr-brand-regexp
  (rx (or "vivo" "OPPO" "iQOO" "真我" "红米" "REDMI" "小米" "荣耀"
          "华为" "一加" "realme" "魅族" "三星"
          "比亚迪" "长城" "魏牌" "奇瑞" "红旗" "吉利" "长安" "一汽"
          "理想" "问界" "小鹏" "蔚来" "极氪" "阿维塔" "零跑"
          "丰田" "本田" "大众" "奔驰" "宝马" "奥迪" "捷豹" "路虎"
          "启境" "深蓝" "方程豹" "腾势" "智己" "飞凡" "iCAR"))
  "Consumer brands used to detect IT之家 product-PR titles.")

(defvar +elfeed-pr-signal-regexp
  (rx (or "规格曝光" "开启预售" "限时权益价" "到手价" "万元起" "元起"
          "预售价" "首发亮相" "高定车色" "车色" "车展"
          "开售" "预售" "上市"))
  "Shelf/launch phrasing that, with a brand, marks a title as PR.")

(defvar +elfeed-pr-exclude-regexp
  (rx (or "专利" "开源" "罢工" "灰度" "推送" "论文" "研究"))
  "If present, the title is treated as industry news rather than PR.")

(defun +elfeed-ad-title-p (title)
  "Return non-nil if TITLE looks like a V2EX hard ad."
  (and (stringp title)
       (let ((case-fold-search t))
         (string-match-p +elfeed-ad-title-regexp title))))

(defun +elfeed-pr-title-p (title)
  "Return non-nil if TITLE looks like an IT之家 product-PR item."
  (and (stringp title)
       (let ((case-fold-search t))
         (and (string-match-p +elfeed-pr-brand-regexp title)
              (string-match-p +elfeed-pr-signal-regexp title)
              (not (string-match-p +elfeed-pr-exclude-regexp title))))))

(defun +elfeed-show-window ()
  "Return a live window already showing an Elfeed entry, or nil."
  (cl-find-if (lambda (window)
                (with-current-buffer (window-buffer window)
                  (derived-mode-p 'elfeed-show-mode)))
              (window-list nil 'no-minibuf)))

(defun +elfeed-display-entry (buffer)
  "Show BUFFER to the right of the search list.

Reuse an existing entry window so `n' and `SPC' replace the article
instead of deleting that window and splitting again. Point stays in
the entry window."
  (let* ((search (get-buffer-window (elfeed-search-buffer)))
         (existing (+elfeed-show-window))
         (window (if (window-live-p existing)
                     (progn
                       (set-window-buffer existing buffer)
                       existing)
                   (display-buffer-in-direction
                    buffer
                    `((direction . right)
                      (window . ,(or search (selected-window))))))))
    (when (window-live-p window)
      (select-window window))
    window))

(defvar +elfeed-hn-llm nil
  "Force-enable HN Magpie summarization when non-nil even on background updates.

Interactive `elfeed-update' (search `g') always runs HN generation.
`elfeed-update-background' never does, unless this variable is non-nil.
Shell gate remains ELFEED_HN_LLM (see scripts/update-elfeed-feeds).")

;; [elfeed] Read rss within Emacs
(use-package elfeed
  :init
  ;; Local generators rewrite Atom files, then the original update fetches
  ;; file:// + remote feeds.  All local atoms live under var/rss/ (no-littering).
  ;; Interactive update always enables HN; background never calls Magpie unattended.
  ;; Two :around hooks (not one shared) so RUN-HN is reliable — nadvice's
  ;; FN argument is a wrapper object, not eq to #'elfeed-update.
  (defun +elfeed--update-after-local-feeds (fn args run-hn)
    "Refresh local feeds asynchronously, then apply FN to ARGS.
When RUN-HN is non-nil (or `+elfeed-hn-llm'), export ELFEED_HN_LLM=1.
Without scripts/update-elfeed-feeds on disk (it is not tracked in
this repo), fall straight through to the remote feed update instead
of spawning a process that can only fail."
    (let ((command (expand-file-name "scripts/update-elfeed-feeds"
                                     user-emacs-directory)))
      (cond
       ((process-live-p (get-process "elfeed-local-feeds"))
        (message "Local feed update is already running; updating remote feeds only")
        (apply fn args))
       ((not (file-executable-p command))
        (message "Elfeed: %s is missing; updating remote feeds only" command)
        (apply fn args))
       (t
      (let ((process-environment (copy-sequence process-environment)))
        (when (or run-hn +elfeed-hn-llm)
          (setenv "ELFEED_HN_LLM" "1"))
        (make-process :name "elfeed-local-feeds"
                      :buffer (get-buffer-create "*elfeed-local-feeds*")
                      :command (list command)
                      :noquery t
                      :sentinel
                      (lambda (process _event)
                        (unless (process-live-p process)
                          (unless (zerop (process-exit-status process))
                            (message "Local feed update failed; see *elfeed-local-feeds*"))
                          (apply fn args)))))))))

  (defun +elfeed-update-after-local-feeds-a (fn &rest args)
    "Like `+elfeed--update-after-local-feeds' with HN generation enabled."
    (+elfeed--update-after-local-feeds fn args t))
  (advice-add 'elfeed-update :around #'+elfeed-update-after-local-feeds-a)

  (defun +elfeed-update-background-after-local-feeds-a (fn &rest args)
    "Like `+elfeed--update-after-local-feeds' without HN (unless forced)."
    (+elfeed--update-after-local-feeds fn args nil))
  (advice-add 'elfeed-update-background :around #'+elfeed-update-background-after-local-feeds-a)

  (defun +elfeed-update-with-hn-llm ()
    "Alias of `elfeed-update' (interactive path always runs HN generation)."
    (interactive)
    (elfeed-update))

  ;; Background refresh: first run ~1 min after init, then every 2 hours.
  ;; Skips HN Magpie summarization — remote/file feeds + optional Reddit only.
  (run-at-time "1 min" (* 60 60 2) #'elfeed-update-background)
  :bind (:map elfeed-search-mode-map
              ;; Elfeed 3.4 and 4.2: g redraws, G fetches.
              ;; `elfeed-search-update--force' is an obsolete alias of
              ;; `revert-buffer' since 4.0.0.  `elfeed-search-fetch'
              ;; calls `elfeed-update', so the local-feed advice still runs.
              ("g" . revert-buffer)
              ("G" . elfeed-search-fetch)
              :map elfeed-show-mode-map
              ("M-v" . scroll-down-command)
              ("j" . scroll-up-line)
              ("k" . scroll-down-line))
  :config
  ;; elfeed-db-directory / elfeed-enclosure-default-dir: leave to no-littering
  ;; (var/elfeed/db/, var/elfeed/enclosures/).  Do not override to config root.
  (make-directory +elfeed-local-dir t)
  (setq elfeed-feeds (list
                      ;; HN atom: var/rss/hackernews.atom (scripts/hn-elfeed.py)
                      (+elfeed-hn-feed 'hackernews)
                      ;; emacs
                      '("https://karthinks.com/index.xml" karthinks)
                      '("https://emacsredux.com/atom.xml" redux)
                      '("https://egh0bww1.com/rss.xml" includeyy)
                      '("https://www.rahuljuliato.com/rss.xml" rahul)
                      ;; programming
                      '("https://matklad.github.io/feed.xml" matklad)
                      '("https://rust-analyzer.github.io/feed.xml" rust-analyzer)
                      '("https://blog.rust-lang.org/feed.xml" rust)
                      ;; news
                      '("https://sspai.com/feed" sspai)
                      '("https://nikonrumors.com/feed/" nikon-rumors)
                      '("https://rss.utgd.net/feed" untaged)
                      '("https://plink.anyfeeder.com/people-daily" people-daily news)
                      ;; tech (IT之家: RSSHub 分类源，不用官网总 RSS)
                      (list +elfeed-ithome-url 'ithome)
                      '("https://feeds.feedburner.com/ruanyifeng" RYF)
                      ;; 知乎日报（RSSHub，知乎官方 rss 已挂）
                      '("https://rsshub.rssforever.com/zhihu/daily" zhihu daily)
                      ;; v2ex
                      '("https://www.v2ex.com/feed/tab/all.xml" v2ex)
                      '("https://www.v2ex.com/feed/tab/tech.xml" v2ex tech)
                      ;; youtube
                      '("https://www.youtube.com/feeds/videos.xml?channel_id=UCz0ONCn6eRcDJGsUzupc3TA" ytb-links)
                      '("https://www.youtube.com/feeds/videos.xml?channel_id=UCVTifvD7WFz1Z-AnEzUoUUA" ytb-fansuki)
                      '("https://www.youtube.com/feeds/videos.xml?channel_id=UCiQo406SKypmtAQXIHdZ6mA" ytb-birchpunk)
                      '("https://www.youtube.com/feeds/videos.xml?channel_id=UCue63vweCtx5j6jylVZsd7w" ytb-hummingbird)
                      '("https://www.youtube.com/feeds/videos.xml?channel_id=UCRewJ9oGONpRm_kaYU6UPGQ" ytb-kolar)
                      '("https://www.youtube.com/feeds/videos.xml?channel_id=UCMZZNUTkXjuWlYyB_RwxNKA" ytb-wsf-xmm))
        ;; Right-hand entry window stays up. `n' / `SPC' replace its buffer
        ;; and keep point there. Deleting the window makes the next article
        ;; split again, and the direction then follows `split-window-sensibly'.
        elfeed-show-entry-switch #'+elfeed-display-entry
        elfeed-show-entry-delete #'ignore
        elfeed-search-title-max-width 100
        elfeed-search-title-min-width 30
        elfeed-search-trailing-width 25
        elfeed-show-truncate-long-urls t
        elfeed-show-unique-buffers t
        ;; Hide V2EX hard ads (`ad') and IT之家 product PR (`pr').
        elfeed-search-filter "@6months +unread -ad -pr")
  (setq-default elfeed-search-filter "@6months +unread -ad -pr")

  (defun +elfeed-entry-feed-url (entry)
    "Return the feed URL of ENTRY, or nil."
    (let ((feed (elfeed-entry-feed entry)))
      (and feed (elfeed-feed-url feed))))

  (defun +elfeed-tag-promo-entry (entry)
    "Tag ENTRY as `ad' (V2EX hard ad) or `pr' (IT之家 product PR)."
    (let* ((title (elfeed-entry-title entry))
           (url (or (+elfeed-entry-feed-url entry) "")))
      (cond
       ((and (string-match-p "v2ex\\.com" url)
             (+elfeed-ad-title-p title))
        (elfeed-tag entry 'ad))
       ((and (string-match-p "ithome" url)
             (+elfeed-pr-title-p title))
        (elfeed-tag entry 'pr)))))

  (defun +elfeed-dedup-ithome-entry (entry)
    "Drop `unread' when ENTRY is an RSSHub IT之家 copy of an older link."
    (let ((url (or (+elfeed-entry-feed-url entry) ""))
          (link (elfeed-entry-link entry)))
      (when (and link
                 (hash-table-p elfeed-db-entries)
                 (string-match-p "rsshub\\..*/ithome" url))
        (catch 'found
          (maphash
           (lambda (_id other)
             (when (and (not (eq other entry))
                        (stringp (elfeed-entry-link other))
                        (string= (elfeed-entry-link other) link))
               (elfeed-untag entry 'unread)
               (throw 'found t)))
           elfeed-db-entries)))))

  (defun +elfeed-backfill-promo-tags ()
    "Apply promo tags to every existing entry and save the database."
    (interactive)
    (let ((n-ad 0)
          (n-pr 0))
      (with-elfeed-db-visit (entry _feed)
        (let ((had-ad (elfeed-tagged-p 'ad entry))
              (had-pr (elfeed-tagged-p 'pr entry)))
          (+elfeed-tag-promo-entry entry)
          (unless had-ad
            (when (elfeed-tagged-p 'ad entry)
              (setq n-ad (1+ n-ad))))
          (unless had-pr
            (when (elfeed-tagged-p 'pr entry)
              (setq n-pr (1+ n-pr))))))
      (elfeed-db-save)
      (when (fboundp 'elfeed-search-update)
        (elfeed-search-update :force))
      (message "Elfeed promo backfill: %d ad, %d pr" n-ad n-pr)
      (list :ad n-ad :pr n-pr)))

  (add-hook 'elfeed-new-entry-hook #'+elfeed-tag-promo-entry)
  (add-hook 'elfeed-new-entry-hook #'+elfeed-dedup-ithome-entry)

  (make-directory elfeed-enclosure-default-dir t))

(use-package telega
  ;; Removed `:require-incrementally': loading telega eagerly on idle spawns
  ;; two synchronous `ffmpeg' subshells (~230ms main-thread stall) even when
  ;; Telegram is never opened.  Still loads on demand via `C-c t' / `M-x telega'.
  :preface
  (defun +telega-install-tdlib ()
    "Fetch and install telega's expected TDLib commit under ~/.local."
    (interactive)
    (unless (eq system-type 'darwin)
      (user-error "+telega-install-tdlib currently only supports macOS"))
    (require 'telega)
    (require 'compile)
    (let ((script (expand-file-name "scripts/install-telega-tdlib" user-emacs-directory))
          (version (telega-dockrefile-tdlib-version))
          (prefix (expand-file-name "~/.local")))
      (unless (file-executable-p script)
        (user-error "TDLib install script is not executable: %s" script))
      (compilation-start
       (mapconcat #'shell-quote-argument (list script version prefix) " ")
       'compilation-mode
       (lambda (_) "*telega-install-tdlib*"))))

  (defun +telega-toggle-archive ()
    "Toggle telega root buffer between the main and archive filters."
    (interactive)
    (let* ((archive-p (equal (telega-filter-active) '(archive)))
           (filter (if archive-p (list telega-filter-default) '(archive))))
      (telega-filters-push filter)
      (message "telega filter: %s" (if archive-p telega-filter-default 'archive))))

  (defun +telega-alert--strip-text-properties (args)
    "Strip text properties from the notification spec in ARGS.
`alert' embeds the title and body in a notifier string, where Emacs
text properties are invalid."
    (let ((notify-spec (copy-sequence (car args))))
      (dolist (key '(:title :body))
        (let ((text (plist-get notify-spec key)))
          (when (stringp text)
            (setq notify-spec
                  (plist-put notify-spec key
                             (substring-no-properties text))))))
      (list notify-spec)))

  (defun +telega-save-file-to-clipboard (msg)
    "Save the file attached to MSG onto the system clipboard."
    (interactive (list (telega-msg-for-interactive)))
    (let ((file (telega-msg--content-file msg)))
      (unless file
        (user-error "No file associated with message"))
      (telega-file--download file
        :priority 32
        :update-callback
        (lambda (dfile)
          (telega-msg-redisplay msg)
          (when (telega-file--downloaded-p dfile)
            (let* ((fpath (telega-file--path dfile))
                   (command
                    (list "osascript" "-e"
                          (format "set the clipboard to POSIX file %S" fpath))))
              (make-process
               :name "telega-clipboard"
               :buffer nil
               :command command)))))))

  (defun +telega-msg-save-to-cloud-copyleft (msg)
    "Send the file attached to MSG to Saved Messages."
    (interactive (list (telega-msg-for-interactive)))
    (let ((file (telega-msg--content-file msg)))
      (unless file
        (user-error "No file associated with message"))
      (telega-file--download file
        :priority 32
        :update-callback
        (lambda (dfile)
          (telega-msg-redisplay msg)
          (when (telega-file--downloaded-p dfile)
            (let* ((fpath (telega-file--path dfile))
                   (ifile (telega-chatbuf--gen-input-file fpath 'Document)))
              (telega--sendMessage
               (telega-chat-me t)
               (list :@type "inputMessageDocument"
                     :document ifile
                     :caption (telega-fmt-text "#copyleft")))
              (message "Saved to cloud: %s" (file-name-nondirectory fpath))))))))

  (defun +telega-redraw-for-theme (&rest _)
    "Redraw telega buffers so palette colors follow the enabled theme."
    (when (and (boundp 'telega-root-buffer-name)
               (get-buffer telega-root-buffer-name))
      (telega-root-view--redisplay)
      (dolist (chatbuf (telega-chat-buffers))
        (with-current-buffer chatbuf
          (when telega-chatbuf--ewoc
            (with-telega-buffer-modify
             (telega-save-cursor
               (telega-chatbuf--footer-update)
               (ewoc-refresh telega-chatbuf--ewoc))))))))

  :init
  ;; Read while the other image options take their defaults.
  (setq telega-use-images nil)
  ;; `telega-prefix-map' is autoloaded by `telega-autoloads.el', so bind C-c t
  ;; eagerly instead of waiting for incremental loading to finish.
  (keymap-global-set "C-c t" telega-prefix-map)
  :custom-face
  (telega-msg-heading ((t (:inherit hl-line :background unspecified))))
  (telega-msg-inline-reply ((t (:inherit (hl-line font-lock-function-name-face)))))
  (telega-msg-inline-forward ((t (:inherit (hl-line font-lock-type-face)))))
  (telega-msg-self-title ((t (:bold t :italic t))))
  :bind (:map telega-chat-button-map
              ("h" . nil)
              :map telega-root-mode-map
              ("A" . +telega-toggle-archive)
              :map telega-prefix-map
              ("p" . telega-chatbuf-filter-search)
              ("d" . telega-chat-remove-member)
              ("m" . telega-describe-chat-members)
              :map telega-msg-button-map
              ("C" . +telega-save-file-to-clipboard)
              ("s" . +telega-msg-save-to-cloud-copyleft))
  :hook ((telega-chat-mode . corfu-mode)
         (telega-chat-mode . +telega-completions-setup-capf))
  :config
  (setq telega-chat-show-avatars nil
        telega-user-show-avatars nil
        telega-root-show-avatars nil
        telega-completions-username-show-avatars nil
        telega-active-locations-show-avatars nil
        telega-avatar-text-function (lambda (&rest _) "")

        telega-translate-to-language-by-default "zh"
        telega-chat-input-markups '("markdown2" "org")
        telega-server-libs-prefix (expand-file-name "~/.local")

        ;; root page
        telega-chat-button-width '(0.2 10 25)
        telega-brackets '(((chat (return t)) "" "")
                          ((user (return t)) "" ""))
        telega-chat-button-format-plist (list :with-title 'full-name
                                              :with-username-p nil
                                              :with-title-faces-p nil
                                              :with-unread-trail-p t
                                              :with-members-trail-p nil
                                              :with-bot-verification-p nil
                                              :with-status-icons-trail-p t)

        ;; emoji
        telega-symbol-pin "%"
        telega-symbol-folder ""
        telega-symbol-photo ""
        ;; Avoid Telega's explicit `compose-chars' strings.
        telega-topic-brackets '("⟦" "⟧")
        telega-symbol-forward "→"
        telega-symbol-story-reply "↩"

        ;; Pure ASCII in mode-line / buffer-name so height stays locked to PragmataPro 14.
        telega-symbol-member "m"
        telega-symbol-direct-messages "DM:"
        telega-symbol-reaction "r"
        telega-symbol-flames "TTL"
        telega-symbol-video-chat-active (propertize "VC" 'face 'success)
        telega-symbol-video-chat-passive (propertize "VC" 'face 'telega-shadow)
        telega-symbol-lock "L:"
        telega-symbol-alarm "A:"
        telega-symbol-verified "V"
        telega-symbol-premium (propertize "P" 'face 'telega-blue)

        ;; filters
        telega-filters-custom nil
        telega-filter-custom-show-folders nil

        ;; images.  `telega-use-images' is set in :init, before these
        ;; options take their defaults.
        telega-emoji-use-images nil
        telega-symbols-emojify
        (cl-reduce (lambda (emojify key)
                     (assq-delete-all key emojify))
                   '(checkmark heavy-checkmark button-close)
                   :initial-value (copy-sequence
                                   (default-value 'telega-symbols-emojify)))

        telega-date-format-alist '((today . "%H:%M") (this-week . "%m/%d") (old . "%m/%d") (date . "%y/%m/%d")
                                   (time . "%H:%M") (date-time . "%y/%m/%d. %H:%M") (date-long . "%y/%m/%d")
                                   (date-break-bar . "%m/%d"))
        telega-chat-group-messages-timespan 600
        telega-completions-capf-functions '(telega-capf-username
                                            telega-capf-hashtag
                                            telega-capf-markdown-precode
                                            telega-capf-botcmd))

  (defun +telega-capf-in-input (capf)
    "Call CAPF only while point is in Telega's writable input area."
    (when (and (markerp telega-chatbuf--input-marker)
               (>= (point) telega-chatbuf--input-marker)
               (not (get-text-property (point) 'read-only)))
      (funcall capf)))

  (defun +telega-completions-setup-capf ()
    "Set up Telega CAPFs without completing read-only message text."
    (telega-completions-setup-capf)
    (setq-local completion-at-point-functions
                (mapcar (lambda (capf)
                          (apply-partially #'+telega-capf-in-input capf))
                        telega-completions-capf-functions)))

  (defun +telega-enable-local-proxy-h ()
    "Add and enable the local SOCKS5 proxy before Telega authorizes."
    (telega--addProxy '(:server "127.0.0.1" :port 6153 :type (:@type "proxyTypeSocks5"))
      :enable-p t
      :comment "Local SOCKS5 proxy"))
  (add-hook 'telega-before-auth-hook #'+telega-enable-local-proxy-h)

  ;; HACK: Show full name only in chatbuf
  (defun +telega-message-header-username-only-a
    (orig msg &optional msg-chat msg-sender addon-inserter)
    (let* ((msg (copy-sequence msg))
           (orig-ins (symbol-function 'telega-ins--msg-sender)))
      (setq msg (plist-put msg :author_signature nil))
      (setq msg (plist-put msg :sender_tag nil))
      (setq msg (plist-put msg :sender_boost_count 0))
      (cl-letf (((symbol-function 'telega-ins--msg-sender)
                 (lambda (sender &rest _args)
                   (funcall orig-ins sender
                            :with-title 'full-name
                            :with-username-p nil
                            :with-badges-p nil)))
                ((symbol-function 'telega-chat-admin-get)
                 (lambda (&rest _) nil)))
        (funcall orig msg msg-chat msg-sender addon-inserter))))
  (advice-add 'telega-ins--message-header :around #'+telega-message-header-username-only-a)

  ;; HACK: show stickers
  (defun +telega-enable-image-for-stickers (orig-fn &rest args)
    (let ((telega-use-images t))
      (apply orig-fn args)))
  (dolist (target '(telega-sticker--create-image
                    telega-describe-stickerset
                    telega-ins--sticker-list
                    telega-ins--sticker-image
                    telega-ins--inline-sticker
                    telega-chatbuf-sticker-insert))
    (advice-add target :around #'+telega-enable-image-for-stickers))

  ;; HACK: disable sponsored msg; an upstream rename/refactor makes them silently
  ;;   reappear, so re-check a chat buffer after upgrading telega.
  (defun +telega-hide-sponsored-messages-a (&rest _)
    nil)
  (advice-add 'telega-chatbuf-footer-ins-sponsored-messages
              :override #'+telega-hide-sponsored-messages-a)

  ;; HACK: TUI 无图像能力时用 macOS Quick Look (`qlmanage -p') 预览图片
  ;; `image-mode' 在 `display-images-p' 为 nil 时直接报
  ;; "Display does not support images"；同时混合 GUI server + `emacsclient -t'
  ;; 下异步下载回调可能落在 GUI 帧，故在 `telega-photo--open' 发起时先记录
  ;; 是否来自 TTY，回调时统一走 Quick Look 浮窗（非 macOS 回退 `open'）。
  ;; 上游：#300、#491（TTY 无图像支持时的占位符/报错）。
  (defvar +telega-quicklook--process nil
    "Currently running macOS Quick Look preview process for Telega.")

  (defvar +telega-tty-open-file-ids (make-hash-table :test 'eql)
    "File IDs whose photo open was initiated from a TTY frame.")

  (defun +telega-quicklook-file (file)
    "Preview FILE via macOS Quick Look (`qlmanage -p') raised to the front.
Falls back to `+macos-open-and-raise' / `open' when `qlmanage' is unavailable."
    (let ((path (expand-file-name file)))
      (if (and (eq system-type 'darwin) (executable-find "qlmanage"))
          (progn
            (when (process-live-p +telega-quicklook--process)
              (delete-process +telega-quicklook--process))
            (let* ((proc (make-process :name "telega-quicklook"
                                       :buffer nil
                                       :connection-type 'pipe
                                       :command (list "qlmanage" "-p" path)
                                       :noquery t))
                   (pid (process-id proc)))
              (setq +telega-quicklook--process proc)
              (when (fboundp '+macos-raise-pid)
                (+macos-raise-pid pid))))
        (if (fboundp '+macos-open-and-raise)
            (+macos-open-and-raise path)
          (call-process "open" nil 0 nil path)))))

  (defun +telega-photo--open-record-tty-a (photo &optional _for-msg)
    (when-let* ((hr (telega-photo--highres photo))
                (hr-file (telega-file--renew hr :photo))
                (file-id (plist-get hr-file :id)))
      (if (display-images-p)
          (remhash file-id +telega-tty-open-file-ids)
        (puthash file-id t +telega-tty-open-file-ids))))
  (advice-add 'telega-photo--open :before #'+telega-photo--open-record-tty-a)

  (defun +telega-doc--open-record-tty-a (msg &optional _document)
    (when-let* ((msg-id (plist-get msg :id)))
      (if (display-images-p)
          (remhash msg-id +telega-tty-open-file-ids)
        (puthash msg-id t +telega-tty-open-file-ids))))
  (advice-add 'telega-msg-open-document :before #'+telega-doc--open-record-tty-a)

  (defvar +telega--open-from-tty nil
    "Dynamically bound non-nil when `telega-open-file' was triggered from TTY.")

  (defun +telega-open-file-tty-a (orig filename &optional msg)
    (let* ((msg-id (and msg (plist-get msg :id)))
           (from-tty (and msg-id (gethash msg-id +telega-tty-open-file-ids))))
      (when from-tty
        (remhash msg-id +telega-tty-open-file-ids))
      (let ((+telega--open-from-tty (or from-tty (not (display-graphic-p)))))
        (funcall orig filename msg))))
  (advice-add 'telega-open-file :around #'+telega-open-file-tty-a)

  (defun +telega-image-view-file-tty-a (orig tl-file &optional for-msg)
    (let* ((file-id (plist-get tl-file :id))
           (from-tty (and file-id (gethash file-id +telega-tty-open-file-ids))))
      (when from-tty
        (remhash file-id +telega-tty-open-file-ids))
      (if (and (display-images-p) (not from-tty))
          (funcall orig tl-file for-msg)
        (+telega-quicklook-file (telega-file--path tl-file)))))
  (advice-add 'telega-image-view-file :around #'+telega-image-view-file-tty-a)

  (defun +telega-disable-sponsored-messages-h ()
    (telega--toggleHasSponsoredMessagesEnabled nil))
  (add-hook 'telega-ready-hook #'+telega-disable-sponsored-messages-h)

  ;; HACK: remove filter line in main filter
  (defun +telega-hide-default-filter-footer-a (orig-fn &rest args)
    (if (and (telega-filter-default-p)
             (not telega--sort-criteria)
             (not telega--sort-inverted))
        ""
      (apply orig-fn args)))
  (advice-add 'telega-filters--footer :around #'+telega-hide-default-filter-footer-a)

  ;; Lucius-style chat chrome.  His Matrix bridge, notification keyword
  ;; filter, and nerd-icons symbols are not copied: the bridge data is
  ;; personal, and nerd-icons is not part of this telega install.
  ;; TUI 下 `org-open-file' 对普通图片会回落到 Emacs 内的 `find-file'，
  ;; 再进 `image-mode' 同样报错；图片文档走 Quick Look，视频与其余文件交由
  ;; `+macos-open-and-raise' 打开并置顶（mp4 → IINA、pdf → Acrobat 等）。
  (defun +telega-open-file (file)
    "Open FILE; preview images via Quick Look on TTY and raise OS apps to front."
    (let* ((image-p (string-match-p
                     "\\.\\(?:png\\|jpe?g\\|gif\\|webp\\|heic\\|bmp\\|tiff?\\|svg\\)\\'"
                     file))
           (tty-p (or +telega--open-from-tty (not (display-graphic-p)))))
      (cond
       ((and tty-p image-p)
        (+telega-quicklook-file file))
       ((and (eq system-type 'darwin) (fboundp '+macos-open-and-raise))
        (+macos-open-and-raise file))
       ((display-graphic-p)
        (org-open-file file))
       (t
        (call-process "open" nil 0 nil file)))))
  ;; `telega-autoplay-mode'/`telega-notifications-mode' 是 global minor
  ;; mode：只 `setq' 变量不会安装 hook（上游 telega-modes.el /
  ;; telega-notifications.el），TUI 下也不需要，故不再设置。
  (setq telega-open-file-function #'+telega-open-file
        telega-open-message-as-file '(video video-note animation)
        telega-sticker-size '(6 . 24)
        telega-symbol-mark (propertize " " 'face 'telega-button-highlight)
        telega-msg-save-dir "~/Downloads"
        telega-root-default-view-function 'telega-view-folders
        telega-chat-folders-insexp (lambda () nil)
        telega-symbol-rich-text-table-border '(?─ ?\s ?\s)
        telega-builtin-palettes-alist
        '((light
           ((:outline "#b4637a") (:foreground "#b4637a") (:background "#d1c7c7"))
           ((:outline "#ea9d34") (:foreground "#ea9d34") (:background "#d1ccc7"))
           ((:outline "#907aa9") (:foreground "#907aa9") (:background "#cdc7d1"))
           ((:outline "#568D68") (:foreground "#568D68") (:background "#c7d1c7"))
           ((:outline "#286983") (:foreground "#286983") (:background "#cacfcf"))
           ((:outline "#56949f") (:foreground "#56949f") (:background "#c6cbd1"))
           ((:outline "#d7827e") (:foreground "#d7827e") (:background "#d1c7cb")))
          (dark
           ;; Backgrounds are quantized to #303030 (palette 236): the
           ;; original dark tints (#2e1e2e etc.) approximate to saturated
           ;; blue/green/red indexes in 256-colour terminals.  The hue
           ;; stays on the outline/foreground; the block background is neutral.
           ((:outline "#eb6f92") (:foreground "#eb6f92") (:background "#303030"))
           ((:outline "#f6c177") (:foreground "#f6c177") (:background "#303030"))
           ((:outline "#b294bb") (:foreground "#b294bb") (:background "#303030"))
           ((:outline "#95b1ac") (:foreground "#95b1ac") (:background "#303030"))
           ((:outline "#81a2be") (:foreground "#81a2be") (:background "#303030"))
           ((:outline "#9ccfd8") (:foreground "#9ccfd8") (:background "#303030"))
           ((:outline "#ebbcba") (:foreground "#ebbcba") (:background "#303030"))))
        telega-box-button-styles
        (let ((styles (copy-tree telega-box-button-styles)))
          (dolist (tag '(owner-sender-tag admin-sender-tag))
            (plist-put (alist-get tag styles) :passive-face 'telega-shadow))
          styles))
  ;; Mixed GUI-server + `emacsclient -t' fix: `telega-ins--move-to-column'
  ;; emits GUI pixel specs `(space :align-to (PIXEL))' whenever TDLib updates
  ;; `*Telega Root*' while a GUI frame is selected, blowing up alignment by
  ;; `frame-char-width' (7x) on TTY frames.  Use integer column specs whenever
  ;; any TTY frame exists, and keep 4 columns of right-margin slack on root.
  (defun +telega-ins--move-to-column-column-spec-a (column)
    (let ((align-to (if (and (display-graphic-p)
                             (not (cl-some (lambda (f) (not (display-graphic-p f)))
                                           (frame-list))))
                        (list (telega-chars-xwidth column))
                      column)))
      (telega-ins--with-props `(display (space :align-to ,align-to))
        (telega-ins " "))))
  (advice-add 'telega-ins--move-to-column :override #'+telega-ins--move-to-column-column-spec-a)
  (setq telega-root-auto-fill-margin-columns 4)

  ;; 主题全局只有一个（GUI/TTY 各自默认，见 init-emacs-theme），不用 enable-theme-functions 自动重绘：
  ;; 该 hook 每次启用/预览主题都要重刷 Telega root 与全部 chat buffer，耗时数秒。
  ;; 在 GUI 与 TUI 帧之间切看已渲染好的 Telega buffer 或手动换主题后，可按需执行
  ;; `M-x +telega-redraw-for-theme' 按当前帧明暗重绘内联调色板文本属性。
  (add-hook 'telega-msg-ignore-predicates
            (telega-match-gen-predicate 'msg '(sender is-blocked)))
  (require 'telega-mnz)
  (global-telega-mnz-mode 1)
  (when (eq system-type 'darwin)
    (require 'telega-alert)
    (advice-add 'telega-alert--notify :filter-args
                #'+telega-alert--strip-text-properties)
    (telega-alert-mode 1))
  )

(use-package telega-dired-dwim
  :ensure nil
  :after telega
  :demand t)

;; [chirp] twitter client
;; Upstream 0.1.0 moved every library from lisp/ to the repository root, so
;; the default :files picks them up and no :files is needed.  It also renamed
;; `chirp-home' to `chirp' and removed `chirp-tweet-separator' and
;; `chirp-tweet-separator-indent' (entries are now separated by blank lines;
;; `chirp-show-entry-separators' controls optional rules in graphical frames).
(use-package chirp
  :vc (:url "https://github.com/LuciusChen/chirp" :rev :newest)
  :commands (chirp
             chirp-following
             chirp-bookmarks
             chirp-likes
             chirp-me
             chirp-list
             chirp-search
             chirp-thread
             chirp-profile
             chirp-profile-followers
             chirp-profile-following-users)
  :init
  (setq chirp-cache-directory (no-littering-expand-var-file-name "chirp/")
        chirp-compose-temporary-directory
        (no-littering-expand-var-file-name "chirp/compose/"))
  (make-directory chirp-cache-directory t)
  (make-directory chirp-compose-temporary-directory t)
  :config
  (setq chirp-show-avatars nil
        chirp-show-tweet-media nil))

;; [browse-url] Pass a URL to browser
(use-package browse-url
  :ensure nil
  :bind (("C-, o" . browse-url-at-point)
         ("C-, e" . browse-url-emacs))
  :config
  (when (eq system-type 'darwin)
    (defun +browse-url-macosx-raise-a (url &optional _new-window)
      (+macos-open-and-raise (browse-url-encode-url url) t))
    (advice-add 'browse-url-default-macosx-browser :override #'+browse-url-macosx-raise-a)))

;; [eww] Builtin browser
(use-package eww
  :ensure nil
  :config
  (setq shr-max-image-proportion 0.5))

(use-package xwidget
  :ensure nil
  :config
  (setq xwidget-webkit-buffer-name-format "*XWidget: %T*"))

(provide 'init-emacs-web)
