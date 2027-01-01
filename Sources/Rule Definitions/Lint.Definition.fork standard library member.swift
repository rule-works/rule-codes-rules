#if Command
    public import Lint_Place
    internal import Rule

    extension Lint.Definition {
        public static var `fork standard library member`: Self {
            let fork = Lint.Place.Repository("apple-swift-http-types", kind: "fork")
            let atom = Lint.Place.Repository("swift-package", kind: "atom")
            return Self(
                Rule(
                    "fork standard library member",
                    statement: "No module reached from a fork's imports declares a public member on a standard library type or protocol whose "
                        + "signature names no type of the fleet, unless the original's imports also bring it in.",
                    reason: "Swift shows such a member in every file that imports any module above it, also through `internal import`, unless "
                        + "the file turns on `MemberImportVisibility`, so a user's own member with the same name and constraints but another "
                        + "result type fails with \"ambiguous use of\".",
                    basis: .judgement("rule-codes/Issues#304"),
                    fix: nil,
                    check: .wanted(issue: "rule-codes/Issues#304")
                ),
                applies: .fork,
                examples: [
                    .breach(
                        "a mean on every sequence of integers",
                        at: Lint.Place("/workspace/apple-swift-http-types/Sources/HTTPTypes/Mean.swift", in: fork),
                        "extension Sequence where Element: BinaryInteger { public func mean() -> Double { 0 } }"
                    ),
                    .passes(
                        "a member that names a type of the fleet",
                        at: Lint.Place("/workspace/apple-swift-http-types/Sources/HTTPTypes/Byte.swift", in: fork),
                        "extension Sequence where Element == Byte { public func joined() -> [Byte] { [] } }"
                    ),
                    .outside(
                        "no fork",
                        at: Lint.Place("/workspace/swift-package/Sources/Kernel/Mean.swift", in: atom),
                        "extension Sequence where Element: BinaryInteger { public func mean() -> Double { 0 } }"
                    ),
                ]
            )
        }
    }
#endif
