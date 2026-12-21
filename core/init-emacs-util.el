;;; -*- lexical-binding: t -*-

(defun +unfill-region (start end)
  "Replace newline chars in region from START to END by single spaces.
This command does the inverse of `fill-region'."
  (interactive "r")
  (let ((fill-column most-positive-fixnum))
    (fill-region start end)))

(defun +enable-conservative-scrolling ()
  "Use conservative scrolling in the current buffer."
  (setq-local scroll-margin 0
              scroll-conservatively 101
              scroll-up-aggressively nil
              scroll-down-aggressively nil
              auto-window-vscroll t))

(defun +hidden-buffer-p (&optional buffer)
  "Return non-nil when BUFFER (default current) is an internal hidden buffer.
Emacs names internal buffers with a leading space (e.g. Org's reused
\" *org-src-fontification:<mode>*\" buffers)."
  (string-prefix-p " " (buffer-name buffer)))

(provide 'init-emacs-util)
