;;; tab-bar-widgets-test.el --- Tests -*- lexical-binding: t -*-

;; Run: emacs --batch -L . -l test/tab-bar-widgets-test.el -f ert-run-tests-batch-and-exit

(require 'ert)
(require 'tab-bar-widgets)

(defmacro tab-bar-widgets-test-in-buffer (&rest body)
  `(save-window-excursion
     (with-temp-buffer
       (set-window-buffer nil (current-buffer))
       ,@body)))

(defun tab-bar-widgets-test-keys (widgets)
  (mapcar #'car (tab-bar-widgets--items 'x widgets)))

(ert-deftest tab-bar-widgets-test-visibility ()
  (let ((widgets '((:label "mode" :modes (prog-mode))
                   (:label "broken" :visible error)
                   (:label "hidden" :visible ignore)
                   (:label "missing" :command tab-bar-widgets-test-no-such-command)
                   (:label "shown" :command ignore))))
    (tab-bar-widgets-test-in-buffer
     (should (equal '(widget-x-4) (tab-bar-widgets-test-keys widgets)))
     (delay-mode-hooks (emacs-lisp-mode))
     (should (equal '(widget-x-0 widget-x-4) (tab-bar-widgets-test-keys widgets))))))

(ert-deftest tab-bar-widgets-test-active ()
  (tab-bar-widgets-test-in-buffer
   (cl-flet ((face (active)
               (get-text-property
                2 'face (nth 2 (car (tab-bar-widgets--items
                                     'x `((:label "a" :active ,active))))))))
     (should (eq 'tab-bar-widgets-active (face #'always)))
     (should-not (face #'ignore))
     (should-not (face 'tab-bar-widgets-test-no-such-function)))))

(ert-deftest tab-bar-widgets-test-command-runs-in-main-window ()
  (tab-bar-widgets-test-in-buffer
   (let* ((main (selected-window))
          (side (display-buffer-in-side-window (get-buffer-create "*side*") nil))
          (ran nil)
          (command (lambda () (interactive) (setq ran (selected-window)))))
     (select-window side)
     (call-interactively
      (nth 3 (car (tab-bar-widgets--items 'x `((:label "a" :command ,command))))))
     (should (eq main ran)))))

(ert-deftest tab-bar-widgets-test-mode-restores-format ()
  (let ((format tab-bar-format) (on tab-bar-mode))
    (tab-bar-widgets-mode 1)
    (tab-bar-widgets-mode 1)
    (should (memq 'tab-bar-widgets-format-left tab-bar-format))
    (tab-bar-widgets-mode -1)
    (should (equal format tab-bar-format))
    (should (eq on tab-bar-mode))))

;;; tab-bar-widgets-test.el ends here
