#if Command
    internal import Lint
    internal import Lint_Place
    internal import SwiftSyntax

    internal struct Collector {
        var primaryTypes: [Primary] = []
        var topLevelExtensions: [ExtensionDeclSyntax] = []

        init(_ node: SourceFileSyntax) {
            for item in Lint.Syntax.Conditional.statements(node.statements) {
                guard case .decl(let decl) = item.item else { continue }
                if let extensionDecl = decl.as(ExtensionDeclSyntax.self) {
                    topLevelExtensions.append(extensionDecl)
                    let prefix = structureDottedName(of: extensionDecl.extendedType) ?? ""
                    let nominal = extensionDecl.memberBlock.members.compactMap { structurePrimary($0.decl) }
                    if nominal.count == 1, let type = nominal.first {
                        primaryTypes.append(Primary(type: type, extensionPrefix: prefix, wrappingExtension: extensionDecl))
                    }
                    continue
                }
                guard let type = structurePrimary(decl) else { continue }
                primaryTypes.append(Primary(type: type, extensionPrefix: "", wrappingExtension: nil))
            }
        }
    }
#endif
