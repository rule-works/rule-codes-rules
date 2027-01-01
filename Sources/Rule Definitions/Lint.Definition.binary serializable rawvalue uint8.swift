#if Command
    public import Lint_Place
    internal import Rule

    extension Lint.Definition {
        public static var `binary serializable rawvalue uint8`: Self {
            Self(
                Rule(
                    "binary serializable rawvalue uint8",
                    statement: "type conforms to `Binary.Serializable` / `Binary.Parseable` and stores `rawValue: UInt8`.",
                    reason: "What is written as an octet is a `Byte`. Store a `Byte`; where the value is a number that is calculated with, give "
                        + "the property that number's own name and type.",
                    basis: .judgement("K4"),
                    fix: nil,
                    check: .detector(
                        sees: "a `rawValue` annotated `UInt8` in a type that the same file declares or extends as "
                            + "`Binary.Serializable` or `Binary.Parseable`; a conformance in another file is not seen",
                        repair: .cheap
                    )
                ),
                applies: .always,
                examples: [
                    .breach(
                        "conformer",
                        at: "Sources/Byte Core/ConformingUInt8.swift",
                        "public struct TypeOfService: Binary.Serializable { public let rawValue: UInt8 }"
                    ),
                    .passes(
                        "Byte",
                        at: "Sources/Byte Core/ConformingByte.swift",
                        "public struct TypeOfService: Binary.Serializable { public let rawValue: Byte }"
                    ),
                    .passes(
                        "nonconforming",
                        at: "Sources/Byte Core/NonconformingUInt8.swift",
                        "public struct TypeOfService { public let rawValue: UInt8 }"
                    ),
                ]
            )
        }
    }
#endif
