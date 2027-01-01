#if Command
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    internal import SwiftSyntax

    internal struct `Testing Untimed Test Signal` {
        let helpers: Swift::Set<Swift::String>
        private(set) var found: Swift::String?
        private(set) var called: [Swift::String] = []
        private let body: SyntaxIdentifier

        init(helpers: Swift::Set<Swift::String>, in body: some SyntaxProtocol) {
            self.helpers = helpers
            self.body = body.id
            Lint.Syntax.walk(in: body) { node in
                if let call = node.as(FunctionCallExprSyntax.self) {
                    visit(call)
                } else if let loop = node.as(ForStmtSyntax.self) {
                    if loop.awaitKeyword != nil { note("iterates an asynchronous sequence with `for await`") }
                } else if let token = node.as(TokenSyntax.self) {
                    if case .identifier(let text) = token.tokenKind, Self.isPrimitive(text) {
                        note("waits on `\(text)`")
                    }
                }
                return .visitChildren
            }
        }
    }

    extension `Testing Untimed Test Signal` {

        static let roots: Swift::Set<Swift::String> = [
            "Socket", "IO", "Process", "FileHandle", "FileManager", "Pipe", "URLSession",
        ]

        static let qualified: [Swift::String: Swift::Set<Swift::String>] = [
            "File": ["System", "Descriptor", "Handle", "Directory"],
            "Kernel": ["IO", "File", "Socket", "Process", "Descriptor", "Event", "Lock"],
            "Foundation": ["Process", "FileHandle", "FileManager", "Pipe", "URLSession"],
        ]

        static let free: Swift::Set<Swift::String> = [
            "socket", "connect", "accept", "bind", "listen", "open", "openat", "fopen", "popen", "fork", "vfork",
            "posix_spawn", "posix_spawnp", "recv", "recvfrom", "recvmsg", "send", "sendto", "sendmsg", "pipe",
            "read", "write", "pread", "pwrite", "waitpid", "mkfifo", "system", "sem_wait", "pthread_cond_wait",
            "pthread_join",
        ]

        static let awaited: Swift::Set<Swift::String> = ["read", "write", "accept", "connect", "receive", "send", "recv"]

        static func isValue(_ component: Swift::String) -> Swift::Bool {
            component.hasSuffix("Error")
                || [
                    "Path", "Options", "Flags", "Mode", "Permission", "Permissions", "Configuration", "Kind", "Status",
                    "Code", "Address", "Port", "Name", "Family", "Domain",
                ].contains(component)
        }

        static func isPrimitive(_ name: Swift::String) -> Swift::Bool {
            name.hasSuffix("Semaphore") || name.hasSuffix("Continuation") || name == "Condition"
                || ["DispatchGroup", "NSCondition", "NSConditionLock"].contains(name)
        }

        static func chain(_ expression: ExprSyntax) -> [Swift::String]? {
            if let reference = expression.as(DeclReferenceExprSyntax.self) {
                return [`Testing Untimed Test Visitor`.components(reference.baseName.text).joined(separator: ".")]
            }
            if let generic = expression.as(GenericSpecializationExprSyntax.self) {
                return chain(generic.expression)
            }
            if let member = expression.as(MemberAccessExprSyntax.self), let base = member.base, let prefix = chain(base) {
                return prefix + [member.declName.baseName.text]
            }
            return nil
        }

        private func isLocal(_ name: Swift::String, at call: FunctionCallExprSyntax) -> Swift::Bool {
            var current = Syntax(call)
            var inside = true
            while let parent = current.parent {
                if current.id == body { inside = false }
                if inside, let block = parent.as(CodeBlockItemListSyntax.self) {
                    if Self.declares(name, in: block, before: current.position) { return true }
                }
                if Self.binds(name, in: parent, around: current) { return true }
                current = parent
            }
            return false
        }

        static func declares(
            _ name: Swift::String,
            in block: CodeBlockItemListSyntax,
            before position: AbsolutePosition
        ) -> Swift::Bool {
            block.contains { statement in
                if let function = statement.item.as(FunctionDeclSyntax.self) {
                    return `Testing Unchecked Test Visitor`.plain(function.name) == name
                }
                if let conditional = statement.item.as(IfConfigDeclSyntax.self) {
                    return conditional.clauses.contains { clause in
                        clause.elements?.as(CodeBlockItemListSyntax.self).map { declares(name, in: $0, before: position) } == true
                    }
                }
                guard statement.position < position else { return false }
                if let variable = statement.item.as(VariableDeclSyntax.self) {
                    return variable.bindings.contains { names(name, in: $0.pattern) }
                }
                return statement.item.as(GuardStmtSyntax.self).map { names(name, in: $0.conditions) } == true
            }
        }

        private static func binds(_ name: Swift::String, in parent: Syntax, around child: Syntax) -> Swift::Bool {
            if let closure = parent.as(ClosureExprSyntax.self) {
                return closure.signature.map { $0.id != child.id && names(name, in: $0) } == true
            }
            if let function = parent.as(FunctionDeclSyntax.self) {
                return function.body?.id == child.id && names(name, in: function.signature.parameterClause)
            }
            if let initializer = parent.as(InitializerDeclSyntax.self) {
                return initializer.body?.id == child.id && names(name, in: initializer.signature.parameterClause)
            }
            if let member = parent.as(SubscriptDeclSyntax.self) {
                return member.accessorBlock?.id == child.id && names(name, in: member.parameterClause)
            }
            if let loop = parent.as(ForStmtSyntax.self) {
                return (loop.body.id == child.id || loop.whereClause?.id == child.id) && names(name, in: loop.pattern)
            }
            if let branch = parent.as(IfExprSyntax.self) {
                return branch.body.id == child.id && names(name, in: branch.conditions)
            }
            if let loop = parent.as(WhileStmtSyntax.self) {
                return loop.body.id == child.id && names(name, in: loop.conditions)
            }
            if let conditions = parent.as(ConditionElementListSyntax.self) {
                return conditions.contains { $0.position < child.position && names(name, in: $0) }
            }
            if let branch = parent.as(SwitchCaseSyntax.self) {
                return branch.label.id != child.id && names(name, in: branch.label)
            }
            if let item = parent.as(SwitchCaseItemSyntax.self) {
                return item.whereClause?.id == child.id && names(name, in: item.pattern)
            }
            if let clause = parent.as(CatchClauseSyntax.self) {
                return clause.body.id == child.id && names(name, in: clause.catchItems)
            }
            return false
        }

        private static func names(_ name: Swift::String, in node: some SyntaxProtocol) -> Swift::Bool {
            var found = false
            Lint.Syntax.walk(in: node) { child in
                let token =
                    child.as(IdentifierPatternSyntax.self)?.identifier
                    ?? child.as(ClosureShorthandParameterSyntax.self)?.name
                    ?? child.as(ClosureCaptureSyntax.self)?.name
                    ?? child.as(ClosureParameterSyntax.self).map { $0.secondName ?? $0.firstName }
                    ?? child.as(FunctionParameterSyntax.self).map { $0.secondName ?? $0.firstName }
                if token.map(`Testing Unchecked Test Visitor`.plain) == name { found = true }
                return .visitChildren
            }
            return found
        }

        private mutating func note(_ text: Swift::String) {
            if found == nil { found = text }
        }

        private mutating func visit(_ node: FunctionCallExprSyntax) {
            let callee = node.calledExpression
            if let names = Self.chain(callee), let root = names.first {
                if names.count == 1 {
                    guard !isLocal(root, at: node) else { return }
                    if helpers.contains(root) {
                        called.append(root)
                    } else if Self.free.contains(root) {
                        note("calls `\(root)(…)`")
                    }
                } else if !names.contains(where: Self.isValue), names.last?.first?.isUppercase != true {
                    let reaches = Self.roots.contains(root) || (Self.qualified[root]?.contains(names[1]) ?? false)
                    if reaches { note("does I/O through `\(names.joined(separator: "."))`") }
                }
            }
            if let member = callee.as(MemberAccessExprSyntax.self) {
                let name = member.declName.baseName.text
                if name == "wait" {
                    note("waits with `.wait(…)`")
                } else if Self.awaited.contains(name), Self.isAwaited(node) {
                    note("awaits `.\(name)(…)`")
                }
            }
        }

        static func isAwaited(_ node: FunctionCallExprSyntax) -> Swift::Bool {
            var current = node.parent
            while let candidate = current, candidate.is(TryExprSyntax.self) || candidate.is(UnsafeExprSyntax.self) { current = candidate.parent }
            return current?.is(AwaitExprSyntax.self) == true
        }
    }
#endif
