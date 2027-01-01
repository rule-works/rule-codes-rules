#if Command
    public import Lint_Place
    internal import Rule

    extension Lint.Definition {
        public static var `uint8 conforms to byte protocol`: Self {
            Self(
                Rule(
                    "uint8 conforms to byte protocol",
                    statement: "`UInt8` does not conform to `Byte.\\`Protocol\\``.",
                    reason: "`UInt8` is a number and `Byte` is an octet; the conformance makes them one. Remove it, and take a `Byte` where an "
                        + "octet is meant.",
                    basis: .judgement("K4"),
                    fix: nil,
                    check: .detector(
                        sees: "an extension of `UInt8` whose inheritance clause names `Byte.Protocol`",
                        repair: .cheap
                    )
                ),
                applies: .always,
                examples: [
                    .breach(
                        "UInt8",
                        at: "Sources/Byte Core/UInt8Conformance.swift",
                        "extension UInt8: Byte.`Protocol` {}"
                    ),
                    .passes(
                        "Sendable",
                        at: "Sources/Byte Core/SendableConformance.swift",
                        "extension UInt8: Sendable {}"
                    ),
                    .passes(
                        "Byte",
                        at: "Sources/Byte Core/ByteConformance.swift",
                        "extension Byte: Byte.`Protocol` {}"
                    ),
                ]
            )
        }
    }
#endif
