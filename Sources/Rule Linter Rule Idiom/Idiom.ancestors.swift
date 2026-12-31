#if Command
    internal import SwiftSyntax

    extension Idiom {
        static func ancestors(of node: some SyntaxProtocol) -> [Syntax] {
            var ancestors: [Syntax] = []
            while let parent = (ancestors.last ?? Syntax(node)).parent { ancestors.append(parent) }
            return ancestors
        }
    }
#endif
