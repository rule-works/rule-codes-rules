#if Command
    public import Lint_Place
    internal import Rule

    extension Lint.Definition {
        public static var `general body`: Self {
            let product = Lint.Place.Repository("census", kind: "product")
            let atom = Lint.Place.Repository("swift-package", kind: "atom")
            return Self(
                Rule(
                    "general body",
                    statement: "A body in a product, an instance or a host names a type its own repository declares.",
                    reason: "Such a body repeats something a lower package already has, or is general and belongs lower.",
                    basis: .judgement("rule-codes/Issues#243"),
                    fix: "Move the code to the lowest package that owns the concept.",
                    check: .wanted(issue: "rule-codes/Issues#243")
                ),
                applies: .all([.consumer, .not(.tests), .not(.manifest)]),
                examples: [
                    .breach(
                        "only standard library types",
                        at: Lint.Place("/workspace/census/Sources/Census/Total.swift", in: product),
                        "func total(_ counts: [Int]) -> Int { counts.reduce(0, +) }"
                    ),
                    .passes(
                        "a type of the repository",
                        at: Lint.Place("/workspace/census/Sources/Census/Label.swift", in: product),
                        "func label(of run: Census.Run) -> String { run.name }"
                    ),
                    .outside(
                        "a library",
                        at: Lint.Place("/workspace/swift-package/Sources/Kernel/Total.swift", in: atom),
                        "func total(_ counts: [Int]) -> Int { counts.reduce(0, +) }"
                    ),
                ]
            )
        }
    }
#endif
