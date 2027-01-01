#if Command
    public import Lint
    public import Lint_Place
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `module selector spelling` = Lint.Rule(
            .`module selector spelling`,
            repair: { source in
                let names = `Naming Module Selector Imports`.names(in: source.tree)
                let visitor = `Naming Module Selector Spelling Visitor`(
                    modules: `Naming Module Selector Imports`.modules(among: names, types: source.types, index: source.index),
                    shown: `Naming Module Selector Imports`.shown(names, in: source.tree.description),
                    tree: source.tree
                )
                let periods = zip(visitor.periods, visitor.periodModules).filter { visitor.shown.contains($0.1) }
                guard !periods.isEmpty else { return .unchanged }
                let modules = periods.reduce(into: [:]) { modules, period in modules[period.0] = period.1 }
                var bytes: [Swift::UInt8] = []
                for (offset, byte) in source.tree.description.utf8.enumerated() {
                    if let module = modules[offset] { bytes += "::\(module)".utf8 }
                    bytes.append(byte)
                }
                return .edits([
                    .rewrite(path: source.path, contents: Swift::String(decoding: bytes, as: Swift::UTF8.self))
                ])
            },
            sites: { source in
                let names = `Naming Module Selector Imports`.names(in: source.tree)
                let visitor = `Naming Module Selector Spelling Visitor`(
                    modules: `Naming Module Selector Imports`.modules(among: names, types: source.types, index: source.index),
                    shown: `Naming Module Selector Imports`.shown(names, in: source.tree.description),
                    tree: source.tree
                )
                return visitor.matches
            }
        )
    }
#endif
