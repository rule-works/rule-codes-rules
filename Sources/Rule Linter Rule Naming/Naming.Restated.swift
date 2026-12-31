#if Command
    internal import SwiftSyntax

    extension Naming {
        internal enum Restated {}
    }

    extension Naming.Restated {
        private static let signatures: [(name: Swift::String, labels: [Swift::String], fixed: Swift::Set<Swift::String>)] = [
            ("replacing", ["_", "with", "maxReplacements"], ["maxReplacements"]),
            ("split", ["separator", "maxSplits", "omittingEmptySubsequences"], ["maxSplits", "omittingEmptySubsequences"]),
        ]

        internal static func labels(of function: FunctionDeclSyntax) -> Swift::Set<Swift::String> {
            let labels = function.signature.parameterClause.parameters.map(\.firstName.text)
            guard let signature = signatures.first(where: { $0.name == function.name.text && $0.labels == labels }) else { return [] }
            var parent = function.parent
            while let node = parent {
                if let declaration = node.as(ExtensionDeclSyntax.self) {
                    return declaration.extendedType.trimmedDescription.hasPrefix("Swift.") ? signature.fixed : []
                }
                parent = node.parent
            }
            return []
        }
    }
#endif
