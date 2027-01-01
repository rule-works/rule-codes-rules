#if Command
    public import Lint_Place
    internal import Rule

    extension Lint.Definition {
        public static var `phantom suppression`: Self {
            Self(
                Rule(
                    "phantom suppression",
                    statement: "phantom generic parameter (a pure Tagged/Index/Property discriminator, never stored) is "
                        + "under-suppressed — bind it `~Copyable & ~Escapable`, not `~Copyable`-only or bare.",
                    reason: "A marker requirement on a phantom is vacuous over-constraint (Reynolds parametricity).",
                    basis: .judgement("API-NAME-010b"),
                    fix: nil,
                    check: .detector(
                        sees: "a `~Copyable`-only bound on the phantom parameter of an extension of `Tagged`, `Index` or `Property`, and on "
                            + "a generic parameter used only as their discriminator; a parameter that is stored is passed over",
                        repair: .cheap
                    )
                ),
                applies: .always,
                examples: [
                    .breach(
                        "copyable only",
                        at: "Sources/Naming Core/CopyableOnly.swift",
                        "extension Tagged where Underlying == Ordinal, Tag: ~Copyable { public var probe: Int { 0 } }"
                    ),
                    .passes(
                        "maximal bound",
                        at: "Sources/Naming Core/MaximalBound.swift",
                        "extension Tagged where Underlying == Ordinal, Tag: ~Copyable & ~Escapable { public var probe: Int { 0 } }"
                    ),
                    .passes(
                        "qualified maximal bound",
                        at: "Sources/Naming Core/QualifiedMaximalBound.swift",
                        "extension Tagged: Swift.Escapable where Tag: ~Copyable & ~Swift.Escapable, Underlying: Swift.Escapable & ~Copyable {}"
                    ),
                    .passes(
                        "stored value",
                        at: "Sources/Naming Core/StoredValue.swift",
                        "extension Sequence { public func collect<Element: ~Copyable>(_ value: [Element]) {} }"
                    ),
                ]
            )
        }
    }
#endif
