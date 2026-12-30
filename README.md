# tab-bar-widgets

Buttons and labels in the Emacs tab bar, defined as a list.

![The bar in an Emacs Lisp buffer, and in a Markdown buffer where a preview button appears](images/screenshot.png)

- Buttons light up while the thing they toggle is open.
- Buttons can appear only in some major modes. In the screenshot, a preview button appears in Markdown.
- Commands act on the window you were editing in, even when a sidebar or a terminal is selected.
- Buttons for packages you have not installed stay hidden.
- Tooltips show the key bound to the command.

## Requirements

Emacs 30.1 or later (tested on 31.1 on Linux). There are no other dependencies.

## Installation

```elisp
(use-package tab-bar-widgets
  :vc (:url "https://github.com/kuratas/tab-bar-widgets" :rev :newest)
  :config (tab-bar-widgets-mode 1))
```

## Defining widgets

```elisp
(setq tab-bar-widgets-right
      '((:label "Preview" :help "Toggle the Markdown preview"
         :modes (markdown-mode markdown-ts-mode)
         :command markdown-sidecar :active markdown-sidecar-active-p)
        (:label "M-x" :help "Run a command"
         :command execute-extended-command)))
```

Every key is optional.

| Key | Meaning |
|---|---|
| `:icon` | Icon name, passed to `tab-bar-widgets-icon-function` |
| `:label` | String, or function returning one. Shown after the icon |
| `:help` | Tooltip |
| `:command` | Command to run on a click. The widget is hidden while the command is not defined |
| `:active` | Function. The widget is lit while it returns non-nil |
| `:modes` | List of major modes, including derived ones, in which the widget is shown |
| `:visible` | Function. The widget is hidden while it returns nil |

Functions run whenever the tab bar is redrawn, so keep them fast. A widget whose function signals an error is hidden, and the others stay.

In the right-hand list, put widgets that come and go first, so that the others keep their place.

## Example: the bar in the screenshot

This is the author's setup, with the parts that depend on the rest of the configuration simplified. It needs [nerd-icons](https://github.com/rainstormstudio/nerd-icons.el) and its font. The buttons use [treemacs](https://github.com/Alexander-Miller/treemacs), [markdown-sidecar](https://github.com/kuratas/markdown-sidecar), and [ghostel](https://github.com/dakra/ghostel) to run a shell and [herdr](https://herdr.dev) in a panel at the bottom. Leave out the ones you do not use.

```elisp
(require 'nerd-icons)

(defun my/dock-toggle (name program)
  "Toggle a panel at the bottom running PROGRAM in terminal buffer NAME."
  (require 'ghostel)
  (let* ((buffer (get-buffer-create name))
         (window (get-buffer-window buffer)))
    (if window
        (delete-window window)
      (select-window
       (display-buffer-in-side-window
        buffer '((side . bottom) (window-height . 0.4))))
      (unless (get-buffer-process buffer)
        (ghostel-exec buffer program)))))

(defun my/terminal-toggle () (interactive) (my/dock-toggle "*terminal*" shell-file-name))
(defun my/terminal-open-p () (get-buffer-window "*terminal*"))
(defun my/herdr-toggle () (interactive) (my/dock-toggle "*herdr*" "herdr"))
(defun my/herdr-open-p () (get-buffer-window "*herdr*"))

(defun my/project-label ()
  (concat (tab-bar-widgets-project-name) " "
          (nerd-icons-codicon "nf-cod-chevron_down" :height 0.8)))

(use-package tab-bar-widgets
  :vc (:url "https://github.com/kuratas/tab-bar-widgets" :rev :newest)
  :custom
  (tab-bar-widgets-icon-function
   (lambda (name) (nerd-icons-codicon name :height 1.2)))
  (tab-bar-widgets-left
   '((:icon "nf-cod-layout_sidebar_left" :help "Toggle the sidebar"
      :command treemacs :active treemacs-get-local-window)
     (:label my/project-label :help "Switch project"
      :command project-switch-project)))
  (tab-bar-widgets-right
   '((:icon "nf-cod-open_preview" :help "Toggle the Markdown preview"
      :modes (markdown-ts-mode markdown-mode)
      :command markdown-sidecar :active markdown-sidecar-active-p)
     (:icon "nf-cod-go_to_file" :help "Find a file in the project"
      :command project-find-file)
     (:icon "nf-cod-symbol_event" :help "Run a command"
      :command execute-extended-command)
     (:icon "nf-cod-hubot" :help "Toggle herdr"
      :command my/herdr-toggle :active my/herdr-open-p)
     (:icon "nf-cod-terminal" :help "Toggle the terminal"
      :command my/terminal-toggle :active my/terminal-open-p)))
  :custom-face
  (tab-bar-widgets-active ((t (:foreground "#7aa2f7"))))
  :config (tab-bar-widgets-mode 1))
```

## Options

| Variable | Default | Meaning |
|---|---|---|
| `tab-bar-widgets-left` | project name | Widgets at the left end |
| `tab-bar-widgets-right` | `Open`, `M-x` | Widgets at the right end |
| `tab-bar-widgets-icon-function` | `identity` | Turns an `:icon` into the string to show |
| `tab-bar-widgets-window-function` | `tab-bar-widgets-main-window` | Returns the window that widgets act on. The default is the most recently used window that is not a side window |

The face `tab-bar-widgets-active` is used for lit widgets.

## Keeping your tabs

`tab-bar-widgets-mode` replaces the tabs. To show both, leave the mode off and place the widgets in `tab-bar-format` yourself:

```elisp
(setq tab-bar-format '(tab-bar-widgets-format-left
                       tab-bar-format-tabs
                       tab-bar-format-align-right
                       tab-bar-widgets-format-right))
(tab-bar-mode 1)
```

## Development

```sh
emacs --batch -L . -l test/tab-bar-widgets-test.el -f ert-run-tests-batch-and-exit
```

## Author

Shinsuke Kurata

## License

GPL-3.0-or-later
