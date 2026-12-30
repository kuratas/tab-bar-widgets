;;; tab-bar-widgets.el --- Buttons and labels in the tab bar -*- lexical-binding: t -*-

;; Copyright (C) 2026 Shinsuke Kurata

;; Author: Shinsuke Kurata
;; URL: https://github.com/kuratas/tab-bar-widgets
;; Version: 0.1.0
;; Package-Requires: ((emacs "30.1"))
;; Keywords: convenience, frames
;; SPDX-License-Identifier: GPL-3.0-or-later

;; This program is free software; you can redistribute it and/or modify
;; it under the terms of the GNU General Public License as published by
;; the Free Software Foundation, either version 3 of the License, or
;; (at your option) any later version.

;; This program is distributed in the hope that it will be useful,
;; but WITHOUT ANY WARRANTY; without even the implied warranty of
;; MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
;; GNU General Public License for more details.

;; You should have received a copy of the GNU General Public License
;; along with this program.  If not, see <https://www.gnu.org/licenses/>.

;;; Commentary:

;; `tab-bar-widgets-mode' turns the tab bar at the top of the frame into a bar
;; of buttons and labels, defined as plists in `tab-bar-widgets-left' and
;; `tab-bar-widgets-right'.  A widget can light up while something is open, and
;; appear only in some major modes.
;;
;; To keep your tabs, leave the mode off and add `tab-bar-widgets-format-left'
;; and `tab-bar-widgets-format-right' to `tab-bar-format' yourself.

;;; Code:

(require 'project)
(require 'seq)
(require 'tab-bar)

(defgroup tab-bar-widgets nil
  "Buttons and labels in the tab bar."
  :group 'tab-bar
  :prefix "tab-bar-widgets-")

(defcustom tab-bar-widgets-left
  '((:label tab-bar-widgets-project-name :help "Switch project"
     :command project-switch-project))
  "Widgets at the left end of the tab bar.
Each widget is a plist with these keys, all optional:

:icon     Icon name, passed to `tab-bar-widgets-icon-function'.
:label    String, or function returning one.  Shown after the icon.
:help     Tooltip.  The key bound to the command is added to it.
:command  Command to run on a click.  While it is not defined, for example
          because its package is not installed, the widget is hidden.
:active   Function.  The widget is lit while it returns non-nil.
:modes    List of major modes.  The widget is shown only in these modes and
          modes derived from them.
:visible  Function.  The widget is hidden while it returns nil.

Commands run in the window returned by `tab-bar-widgets-window-function', and
functions are called in its buffer.  Functions run whenever the tab bar is
redrawn, so they must be fast.  A widget whose function fails is hidden."
  :type '(repeat plist))

(defcustom tab-bar-widgets-right
  '((:label "Open" :help "Find a file in the project" :command project-find-file)
    (:label "M-x" :help "Run a command" :command execute-extended-command))
  "Widgets at the right end of the tab bar.
See `tab-bar-widgets-left' for the format.  Put widgets that come and go first,
so that the others keep their place."
  :type '(repeat plist))

(defcustom tab-bar-widgets-icon-function #'identity
  "Function turning the :icon of a widget into the string to show.
The default shows it as is."
  :type 'function)

(defcustom tab-bar-widgets-window-function #'tab-bar-widgets-main-window
  "Function returning the window that widgets act on."
  :type 'function)

(defface tab-bar-widgets-active '((t :inherit success))
  "Face of widgets whose :active function returns non-nil.")

(defun tab-bar-widgets-main-window ()
  "Return the most recently used window that is not a side window."
  (or (car (sort (seq-remove (lambda (w) (window-parameter w 'window-side))
                             (window-list nil 'nomini))
                 :key #'window-use-time :reverse t))
      (selected-window)))

(defun tab-bar-widgets-project-name ()
  "Return the name of the current project, for use as a :label."
  (if-let* (((not (file-remote-p default-directory)))
            (project (project-current)))
      (project-name project)
    "No project"))

(defun tab-bar-widgets--help (help command)
  "Return the tooltip HELP with the key bound to COMMAND."
  ;; Looking up a key also visits the tab bar, which would call us again
  (let* ((tab-bar-format nil)
         (key (and command (where-is-internal command nil t))))
    (string-join (delq nil (list help (and key (key-description key)))) "  ")))

(defun tab-bar-widgets--item (key widget)
  "Return the tab bar item named KEY for WIDGET, or nil if it is hidden."
  (let ((icon (plist-get widget :icon))
        (label (plist-get widget :label))
        (command (plist-get widget :command))
        (active (plist-get widget :active))
        (modes (plist-get widget :modes))
        (visible (plist-get widget :visible)))
    (when (and (or (null command) (commandp command))
               (or (null modes) (derived-mode-p modes))
               (or (null visible) (funcall visible)))
      (let ((text (string-join
                   (delq nil (list (and icon (funcall tab-bar-widgets-icon-function icon))
                                   (if (functionp label) (funcall label) label)))
                   " ")))
        ;; The function may belong to a package that is not loaded yet
        (when (and (functionp active) (funcall active))
          (add-face-text-property 0 (length text) 'tab-bar-widgets-active nil text))
        `(,key menu-item ,(concat "  " text " ")
               ,(if command
                    (lambda ()
                      (interactive)
                      (select-window (funcall tab-bar-widgets-window-function))
                      (setq this-command command)
                      (call-interactively command))
                  #'ignore)
               :help ,(tab-bar-widgets--help (plist-get widget :help) command))))))

(defun tab-bar-widgets--items (side widgets)
  "Return the tab bar items for WIDGETS.  SIDE makes their names unique."
  (with-current-buffer (window-buffer (funcall tab-bar-widgets-window-function))
    (delq nil
          (seq-map-indexed
           (lambda (widget i)
             ;; One broken widget must not take the whole bar down
             (ignore-errors
               (tab-bar-widgets--item (intern (format "widget-%s-%d" side i)) widget)))
           widgets))))

(defun tab-bar-widgets-format-left ()
  "Return `tab-bar-widgets-left' as items for `tab-bar-format'."
  (tab-bar-widgets--items 'left tab-bar-widgets-left))

(defun tab-bar-widgets-format-right ()
  "Return `tab-bar-widgets-right' as items for `tab-bar-format'."
  (tab-bar-widgets--items 'right tab-bar-widgets-right))

(defvar tab-bar-widgets--saved nil
  "List of `tab-bar-format' and `tab-bar-mode' from before the mode was on.")

;;;###autoload
(define-minor-mode tab-bar-widgets-mode
  "Show widgets in the tab bar instead of tabs."
  :global t
  (cond ((and tab-bar-widgets-mode (not tab-bar-widgets--saved))
         (setq tab-bar-widgets--saved (list tab-bar-format tab-bar-mode)
               tab-bar-format '(tab-bar-widgets-format-left
                                tab-bar-format-align-right
                                tab-bar-widgets-format-right))
         (tab-bar-mode 1))
        ((and tab-bar-widgets--saved (not tab-bar-widgets-mode))
         (setq tab-bar-format (car tab-bar-widgets--saved))
         (tab-bar-mode (if (cadr tab-bar-widgets--saved) 1 -1))
         (setq tab-bar-widgets--saved nil)))
  (force-mode-line-update t))

(provide 'tab-bar-widgets)
;;; tab-bar-widgets.el ends here
