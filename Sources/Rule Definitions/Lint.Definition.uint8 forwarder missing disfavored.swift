#if Command
    public import Lint_Place
    internal import Rule

    extension Lint.Definition {
        public static var `uint8 forwarder missing disfavored`: Self {
            Self(
                Rule(
                    "uint8 forwarder missing disfavored",
                    statement: "function in an extension of a collection of `Byte` takes or gives a `UInt8` without "
                        + "`@_disfavoredOverload`.",
                    reason: "An octet is a `Byte`: an operation on a collection of `Byte` takes and gives `Byte`. Take a `Byte`; a companion for a "
                        + "`UInt8` that the standard library gives carries `@_disfavoredOverload`, so that it never competes with the one on `Byte`.",
                    basis: .judgement("K4"),
                    fix: nil,
                    check: .detector(
                        sees: "a function or initializer in an extension of a collection of `Byte` that takes or gives a single `UInt8`; "
                            + "a collection of `UInt8` is the rule `raw octet`'s, and one with `@_disfavoredOverload` is passed over",
                        repair: .cheap
                    )
                ),
                applies: .always,
                examples: [
                    .breach(
                        "Byte domain",
                        at: "Sources/Byte Core/UInt8Forwarder.swift",
                        "extension Array where Element == Byte { public func append(_ value: UInt8) {} }"
                    ),
                    .passes(
                        "annotation",
                        at: "Sources/Byte Core/DisfavoredUInt8Forwarder.swift",
                        "extension Array where Element == Byte { @_disfavoredOverload public func append(_ value: UInt8) {} }"
                    ),
                    .passes(
                        "outside Byte",
                        at: "Sources/Byte Core/UnconstrainedUInt8Forwarder.swift",
                        "extension Array { public func appendRaw(_ value: UInt8) {} }"
                    ),
                ]
            )
        }
    }
#endif
