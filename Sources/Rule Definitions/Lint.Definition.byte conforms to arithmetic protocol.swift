#if Command
    public import Lint_Place
    internal import Rule

    extension Lint.Definition {
        public static var `byte conforms to arithmetic protocol`: Self {
            Self(
                Rule(
                    "byte conforms to arithmetic protocol",
                    statement: "`Byte` conforms to no arithmetic protocol of the standard library.",
                    reason: "A `Byte` is an octet, not a number that is calculated with. Calculate with `.underlying`, or keep a `UInt8` "
                        + "where the value is a number.",
                    basis: .judgement("K4"),
                    fix: nil,
                    check: .detector(
                        sees: "the inheritance clause of an extension of `Byte` or of a struct named `Byte`, for the names of the "
                            + "stdlib arithmetic protocols",
                        repair: .cheap
                    )
                ),
                applies: .always,
                examples: [
                    .breach(
                        "Byte",
                        at: "Sources/Byte Core/ByteArithmetic.swift",
                        "extension Byte: AdditiveArithmetic {}"
                    ),
                    .passes(
                        "Sendable",
                        at: "Sources/Byte Core/ByteSendable.swift",
                        "extension Byte: Sendable {}"
                    ),
                    .passes(
                        "UInt8",
                        at: "Sources/Byte Core/UInt8Arithmetic.swift",
                        "extension UInt8: AdditiveArithmetic {}"
                    ),
                ]
            )
        }
    }
#endif
