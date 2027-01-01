#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import Rule_Linter_Rule_Manifest
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `task sleep` = Lint.Rule(.`task sleep`, suppression: .next) { source in
            let path = source.file.name.id
            let isSource = path.hasPrefix("Sources/") || path.contains("/Sources/")
            let isTest = path.hasPrefix("Tests/") || path.contains("/Tests/")
            guard isSource || isTest else {
                return []
            }
            let index = source.index
            let sites = Lint.Syntax.collect(FunctionCallExprSyntax.self, in: source.tree).compactMap { node in
                idiomTaskSleepCase(for: node, isSource: isSource, index: index).map { name in
                    Lint.Rule.Site(node, case: name)
                }
            }
            if isTest, !sites.isEmpty, idiomIsLiveTest(source) { return [] }
            return sites
        }
    }

    private func idiomIsLiveTest(_ source: borrowing Lint.Source.Parsed) -> Swift::Bool {
        if let test = Manifest.Test(source) { return test.live }
        let graph = Lint.Rule.Scope.File.root(of: source).flatMap(ManifestPackageSources.graph(root:))
        return source.file.name.id.split(separator: "/").dropLast().contains { Manifest.Test.isLive(Swift::String($0), in: graph) }
    }

    private let idiomYieldingProtocols: Swift::Set<Swift::String> = [
        "AsyncSequence", "AsyncIteratorProtocol", "Executor", "SerialExecutor", "TaskExecutor",
    ]

    private func idiomTaskSleepCase(
        for node: FunctionCallExprSyntax,
        isSource: Swift::Bool,
        index: Lint.Source.Index
    ) -> Swift::String? {
        guard let member = node.calledExpression.as(MemberAccessExprSyntax.self),
            let base = member.base?.as(DeclReferenceExprSyntax.self)?.baseName.text
        else { return nil }
        switch member.declName.baseName.text {
        case "sleep" where isSource && (base == "Task" || base == "Thread"):
            return "sleep"

        case "yield"
        where base == "Task" && !idiomRunsOnAPreferredExecutor(Syntax(node))
            && !(isSource && idiomImplementsYieldingProtocol(Syntax(node), index: index)):
            return "yield"

        default:
            return nil
        }
    }

    private func idiomRunsOnAPreferredExecutor(_ node: Syntax) -> Swift::Bool {
        var current = node.parent
        while let candidate = current, !candidate.is(ClosureExprSyntax.self) {
            current = candidate.parent
        }
        var holder = current?.parent
        while let candidate = holder, !candidate.is(FunctionCallExprSyntax.self) {
            guard candidate.is(LabeledExprSyntax.self) || candidate.is(LabeledExprListSyntax.self) else { return false }
            holder = candidate.parent
        }
        return holder?.as(FunctionCallExprSyntax.self)?.arguments
            .contains { $0.label?.text == "executorPreference" } == true
    }

    private func idiomImplementsYieldingProtocol(_ node: Syntax, index: Lint.Source.Index) -> Swift::Bool {
        var current = node.parent
        while let candidate = current {
            if let declared = Lint.Scope.Declaration.implementation(candidate) {
                let written =
                    declared.inheritanceClause?.inheritedTypes.map { Lint.Scope.Declaration.leaf($0.type) } ?? []
                let conformances = Swift::Set(written).union(index.protocols(reachableFrom: Lint.Scope.Declaration.written(declared)))
                if !conformances.isDisjoint(with: idiomYieldingProtocols) { return true }
            }
            current = candidate.parent
        }
        return false
    }
#endif
