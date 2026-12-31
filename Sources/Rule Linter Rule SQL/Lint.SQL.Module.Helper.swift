#if Command
    internal import File_System
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    internal import SwiftParser
    internal import SwiftSyntax
    internal import Synchronization

    extension Lint.SQL.Module {
        struct Helper: Sendable {
            var labels: [Swift::String]
            var defaulted: [Swift::Bool]
            var queries: Swift::Bool
            var executesOnly: Swift::Bool
            var returnsRows: Swift::Bool
        }
    }

    extension Lint.SQL.Module.Helper {

        func accepts(_ call: [Swift::String]) -> Swift::Bool {
            let stated = Swift::Array(zip(labels, defaulted))
            var parameters = stated[...]
            for label in call {
                parameters = parameters.drop { $0.0 != label && $0.1 }
                guard parameters.popFirst()?.0 == label else { return false }
            }
            return parameters.allSatisfy(\.1)
        }
    }
#endif
