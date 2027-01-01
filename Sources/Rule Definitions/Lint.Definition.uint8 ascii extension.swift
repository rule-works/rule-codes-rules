#if Command
    public import Lint_Place
    internal import Rule

    extension Lint.Definition {
        public static var `uint8 ascii extension`: Self {
            Self(
                Rule(
                    "uint8 ascii extension",
                    statement: "`extension UInt8` declares members under the `.ascii` namespace (or extends `UInt8.ASCII` directly).",
                    reason: "An ASCII character is an `ASCII.Code`, never a `UInt8`: write `ASCII.Code.lf`, not `UInt8.ascii.lf`.",
                    basis: .judgement("K4"),
                    fix: nil,
                    check: .detector(
                        sees: "an extension of `UInt8.ASCII`, or an extension of `UInt8` that declares a value or function named "
                            + "`ascii` or a type named `ASCII`",
                        repair: .cheap
                    )
                ),
                applies: .always,
                examples: [
                    .breach(
                        "UInt8 namespace",
                        at: "Sources/Byte Core/UInt8ASCII.swift",
                        "extension UInt8 { static var ascii: Self { 0 } }"
                    ),
                    .passes(
                        "ASCII Code",
                        at: "Sources/Byte Core/ASCIICode.swift",
                        "extension ASCII.Code { static let lf: ASCII.Code = 0x0A }"
                    ),
                    .passes(
                        "unrelated member",
                        at: "Sources/Byte Core/UInt8Zero.swift",
                        "extension UInt8 { static var zero: Self { 0 } }"
                    ),
                ]
            )
        }
    }
#endif
