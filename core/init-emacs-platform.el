;;; -*- lexical-binding: t -*-
(when (eq system-type 'darwin)
  ;; [Modifier keys] Command as Meta, Option as Super
  ;; (setq mac-command-modifier 'meta
  ;;       mac-option-modifier 'super)

  (unbind-key "s-,")
  (bind-keys ("s-a" . mark-whole-buffer)
             ("s-x" . kill-region)
             ("s-s" . save-buffer)
             ("s-v" . yank)
             ("s-c" . copy-region-as-kill)
             ("s-z" . undo)
             ("s-Z" . undo-redo)
             ("s-f" . isearch-forward)
             ("s-w" . tab-close)
             ("s-t" . tab-new)
             ;; ("s-o" . other-window)
             ;; ("s-SPC" . toggle-input-method) ; input method: C-\ only
             )

  ;; [Foreground window raise for background Emacs.app / emacsclient -t]
  (defun +macos-raise-pid (pid)
    "Asynchronously bring macOS process PID to the front via AppKit."
    (when (and pid (executable-find "osascript"))
      (make-process
       :name "macos-raise-pid"
       :buffer nil
       :connection-type 'pipe
       :noquery t
       :command
       (list "osascript" "-l" "JavaScript" "-e"
             (format "ObjC.import('AppKit');
ObjC.import('Foundation');
for (var i = 0; i < 30; i++) {
  var app = $.NSRunningApplication.runningApplicationWithProcessIdentifier(%d);
  if (app && !app.isNil() && app.finishedLaunching) {
    app.activateWithOptions($.NSApplicationActivateIgnoringOtherApps | $.NSApplicationActivateAllWindows);
    break;
  }
  $.NSThread.sleepForTimeInterval(0.05);
}" pid)))))

  (defun +macos-open-and-raise (target &optional url-p)
    "Open file or URL TARGET with macOS `open' and raise its handler app to front.
When URL-P is non-nil, treat TARGET as a URL string instead of a file path."
    (let ((arg (if url-p target (expand-file-name target))))
      (call-process "open" nil 0 nil arg)
      (when (executable-find "osascript")
        (let ((process-environment
               (append (list (concat "EMACS_OPEN_TARGET=" arg)
                             (concat "EMACS_OPEN_IS_URL=" (if url-p "1" "0")))
                       process-environment)))
          (make-process
           :name "macos-open-raise"
           :buffer nil
           :connection-type 'pipe
           :noquery t
           :command
           (list "osascript" "-l" "JavaScript" "-e"
                 "ObjC.import('AppKit');
ObjC.import('Foundation');
var env = $.NSProcessInfo.processInfo.environment;
var target = ObjC.unwrap(env.objectForKey('EMACS_OPEN_TARGET'));
var isUrl = ObjC.unwrap(env.objectForKey('EMACS_OPEN_IS_URL')) === '1';
var nsurl = isUrl ? $.NSURL.URLWithString(target) : $.NSURL.fileURLWithPath(target);
var ws = $.NSWorkspace.sharedWorkspace;
var appUrl = nsurl && !nsurl.isNil() ? ws.URLForApplicationToOpenURL(nsurl) : null;
var bid = appUrl && !appUrl.isNil() ? ObjC.unwrap($.NSBundle.bundleWithURL(appUrl).bundleIdentifier) : null;
if (bid) {
  for (var i = 0; i < 40; i++) {
    var apps = $.NSRunningApplication.runningApplicationsWithBundleIdentifier(bid);
    var raised = false;
    for (var j = 0; j < apps.count; j++) {
      var a = apps.objectAtIndex(j);
      if (a.finishedLaunching && a.activationPolicy === 0) {
        a.activateWithOptions($.NSApplicationActivateIgnoringOtherApps | $.NSApplicationActivateAllWindows);
        raised = true;
      }
    }
    if (raised) break;
    $.NSThread.sleepForTimeInterval(0.05);
  }
}")))))))

(provide 'init-emacs-platform)
