#if Command
    internal import Guidance
    internal import Lint
    internal import Lint_Place
    internal import Linter_Product_Rules
    internal import Linter_Rule_Rules
    internal import Rule_Definitions
    internal import Rule_Linter_Rule_Naming
    public import Fleet
    internal import Tagged
    public import Fleet_Policy

    extension Fleet.Policy {
        public static func rule(identity: Fleet.Identity) -> Fleet.Policy {
            .init(
                instance: .rule,
                bundles: { read in
                    let standing = Fleet.Repository.Standing(environment: { read($0) })
                    let repository = read(Fleet.Repository.Coordinate.variable)
                        .flatMap { Fleet.Repository.Slug($0) }
                        .flatMap { Fleet.Repository.Coordinate($0, in: Fleet.Instance.rule.organization, kind: Fleet.Kind(name: standing.kind)) }
                    return [
                        "rule": Lint.Rule.Bundle.rule.located(in: repository, standing: standing),
                        "product": Lint.Rule.Bundle.product.located(in: repository, standing: standing),
                    ]
                },
                asked: Lint.Rule.Bundle.asked,
                subjects: subjects,
                definitions: Lint.Definition.all,
                words: Lint.Word.fleet,
                binary: .init(repository: .init(owner: Fleet.Instance.rule.products, name: "rule-codes-rules"), product: .init(_unchecked: "rule")),
                identity: identity,
                rules: ["Sources/Rule Definitions", "Sources/Rule Linter", "Sources/Rule Policy", "Sources/Linter"]
            )
        }
    }
#endif
