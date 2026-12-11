;;;; Lift this project's MCP servers into kli's native tool set.

(defstruct mcp-server
  id command arguments)

(defstruct mcp-lifecycle
  clients contributions)

(defun project-mcp-servers ()
  (list (make-mcp-server
         :id :doctrine-mcp
         :command "/home/david/.local/share/doctrine/bin/doctrine"
         :arguments (list "serve" "--mcp" "--path" (namestring (uiop:getcwd))))
        (make-mcp-server
         :id :quotient-mcp
         :command "quotient"
         :arguments nil)))

(defun retract-mcp-tools (protocol contributions context)
  (dolist (contribution contributions)
    (ignore-errors
      (kli/ext:retract-contribution protocol contribution context))))

(defun disconnect-mcp-clients (clients)
  (dolist (client clients)
    (ignore-errors
      (kli/runtime/isolated:mcp-disconnect client))))

(defun mcp-call-tool-with-timeout (client tool arguments context timeout)
  (let ((params (make-hash-table :test #'equal)))
    (setf (gethash "name" params) (kli/ext:tool-name tool))
    (when arguments
      ;; kli's MCP membrane owns the exact plist/hash-to-JSON coercion.
      (setf (gethash "arguments" params)
            (kli/runtime/isolated::jsonify arguments)))
    (kli/runtime/isolated:content->tool-result
     (kli/runtime/isolated:call-isolated
      (kli/runtime/isolated:mcp-client-process client)
      "tools/call" params :timeout timeout)
     context)))

(defun tune-mcp-tool (server client tool)
  ;; Quotient's synchronous agent and wait calls legitimately exceed kli's
  ;; generic 30-second isolated-process default. Keep the bound finite, but align
  ;; it with kli's normal maximum tool duration.
  (when (eq (mcp-server-id server) :quotient-mcp)
    (setf (kli/ext:tool-runner tool)
          (lambda (called-tool parameters context &key call-id on-update)
            (declare (ignore call-id on-update))
            (mcp-call-tool-with-timeout
             client called-tool parameters context 300))))
  tool)

(defun install-mcp-server (server protocol context)
  (let* ((root (uiop:getcwd))
         (client (kli/runtime/isolated:mcp-connect
                  (mcp-server-command server)
                  :arguments (mcp-server-arguments server)
                  :directory root
                  :context context
                  :client-name "kli-project-mcp"
                  :timeout 10))
         (installed '()))
    (unless client
      (error "Failed to start MCP server ~S." (mcp-server-id server)))
    (handler-case
        (progn
          (dolist (tool (kli/runtime/isolated:mcp-list-tools client))
            (tune-mcp-tool server client tool)
            (let ((contribution
                    (kli/ext:make-tool-contribution
                     :name (kli/ext:tool-name tool)
                     :tool tool
                     :source (mcp-server-id server))))
              (setf (kli/ext:contribution-extension contribution)
                    (mcp-server-id server))
              (kli/ext:install-contribution protocol contribution context)
              (push contribution installed)))
          (values client installed))
      (condition (condition)
        (retract-mcp-tools protocol installed context)
        (kli/runtime/isolated:mcp-disconnect client)
        (error condition)))))

(defun install-project-mcp (protocol contribution context)
  (declare (ignore contribution))
  (kli/ext:require-capability :extension/spawn-process)
  (let ((clients '())
        (contributions '()))
    (handler-case
        (progn
          (dolist (server (project-mcp-servers))
            (multiple-value-bind (client installed)
                (install-mcp-server server protocol context)
              (push client clients)
              (setf contributions (nconc installed contributions))))
          (make-mcp-lifecycle :clients clients :contributions contributions))
      (condition (condition)
        (retract-mcp-tools protocol contributions context)
        (disconnect-mcp-clients clients)
        (error condition)))))

(defun retract-project-mcp (protocol contribution context)
  (let ((state (kli/ext:contribution-state contribution)))
    (retract-mcp-tools protocol (mcp-lifecycle-contributions state) context)
    (disconnect-mcp-clients (mcp-lifecycle-clients state))))

(defextension project-mcp
  (:provides
   (effect project-mcp-lifecycle
     #'install-project-mcp
     #'retract-project-mcp)))
