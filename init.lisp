(in-package :lem-user)

(load-theme "ayu-dark")
(set-font :name "Inconsolata" :size 16)
(setf lem/tabbar:*enable-tabbar-on-startup* nil)
(lem-winner-mode:winner-mode)

(setf lem:*auto-format* t)

(push "~/common-lisp/lem-pareto/" asdf:*central-registry*)
(asdf:load-system :lem-pareto)

;;(push "~/common-lisp/organ-mode/" asdf:*central-registry*)
;;(asdf:load-system :organ-mode)

(add-hook lem-lisp-mode:*lisp-mode-hook* 'lem-paredit-mode:paredit-mode)
(add-hook lem-lisp-mode:*lisp-mode-hook* 'lem-pareto-mode:pareto-mode)

(define-key lem-lisp-mode:*lisp-mode-keymap* "F1" 'lem-lisp-mode:lisp-describe-symbol)

(add-hook (variable-value 'before-save-hook :global) 'delete-trailing-whitespace)

(add-hook *prompt-after-activate-hook*
          (lambda ()
            (call-command 'lem/prompt-window::prompt-completion nil)))

(add-hook *prompt-deactivate-hook*
          (lambda ()
            (lem/completion-mode:completion-end)))

(setf (variable-value 'lem-lisp-mode/paren-coloring:paren-coloring :global) t)

(add-hook lem-markdown-mode:*markdown-mode-hook*
          (lambda () (lem-spell-check:spell-check-mode t)))

(setf lem-trans:*trans-target-language* "zh")

(defvar *menu-keymap*
  (make-keymap)
  "Keymap for menu key.")
(define-keys *menu-keymap*
  ("h" 'move-to-beginning-of-buffer)
  ("n" 'move-to-end-of-buffer)
  ("f" 'select-buffer)
  (";" 'save-current-buffer)
  ("k" 'kill-buffer)
  ("b" 'mark-set-whole-buffer)
  ("g" 'revert-buffer)
  ("w" 'next-window)
  ("e" 'find-file)
  ("r" 'find-recent-file)
  ("0" 'delete-active-window)
  ("1" 'delete-other-windows)
  ("2" 'split-active-window-vertically)
  ("3" 'split-active-window-horizontally)
  ("d" 'lem/filer:filer)
  ("Space" 'lem/legit:legit-status)
  ("ContextMenu" 'execute-command)
  ("[" 'lem-winner-mode:winner-undo)
  ("]" 'lem-winner-mode:winner-redo)
  ("s" 'lem-spell-check:spell-check-word)
  ("x" 'lem/frame-multiplexer:frame-multiplexer-create-with-new-buffer-list )
  ("c" 'lem/frame-multiplexer:frame-multiplexer-prev)
  ("v" 'lem/frame-multiplexer:frame-multiplexer-next))

(define-key *global-keymap* "ContextMenu" *menu-keymap*)

(lem-lsp-mode:define-language-spec (go-spec lem-go-mode:go-mode)
  :language-id "go"
  :root-uri-patterns '("go.mod")
  :command '("gopls")
  :install-command "go install golang.org/x/tools/gopls@latest"
  :readme-url "https://github.com/golang/tools/tree/master/gopls"
  :connection-mode :stdio)

;;; ccls is strict about the initialize request: it rejects JSON null
;;; where the LSP spec expects a boolean, but Lem serializes the client
;;; capabilities' false booleans as null.  Drop those false entries so
;;; ccls sees them as absent (the default is false).
(defun fix-ccls-client-capabilities ()
  (when (boundp 'lem-lsp-mode::*client-capabilities-text*)
    (labels ((walk (node)
               (typecase node
                 (hash-table
                  (let ((false-keys '()))
                    (maphash (lambda (key value)
                               (if (null value)
                                   (push key false-keys)
                                   (walk value)))
                             node)
                    (dolist (key false-keys)
                      (remhash key node))))
                 (vector
                  (loop :for value :across node
                        :do (walk value))))))
      (let ((json (lem-lsp-base/yason-utils:parse-json
                   lem-lsp-mode::*client-capabilities-text*)))
        (walk json)
        (setf lem-lsp-mode::*client-capabilities-text*
              (with-output-to-string (out)
                (yason:encode json out)))))))

;;; ccls also rejects "workspaceFolders": null; Lem sends null here.
;;; Send an empty array instead, which ccls accepts.
(defmethod make-instance :around ((class-name (eql 'lsp:initialize-params))
                                  &rest initargs
                                  &key &allow-other-keys)
  (let ((initargs (copy-list initargs)))
    (when (eq (getf initargs :workspace-folders) :null)
      (setf (getf initargs :workspace-folders) #()))
    (apply #'call-next-method class-name initargs)))

(fix-ccls-client-capabilities)

(unless (lem-lsp-mode/spec:get-language-spec 'lem-c-mode:c-mode)
  (lem-lsp-mode:define-language-spec (c-spec lem-c-mode:c-mode)
    :language-id "c"
    :root-uri-patterns '("compile_commands.json" "CMakeLists.txt" "Makefile"
                          "meson.build" "build.ninja" ".ccls")
    :command '("ccls")
    :connection-mode :stdio))
