#if Command
    public import Lint_Place
    internal import Rule

    extension Lint.Definition {
        public static var `exported import`: Self {
            Self(
                Rule(
                    "exported import",
                    statement: "`@_exported` re-exports a module to every consumer and hides the real dependency edge; consumers "
                        + "import what they use.",
                    reason: "The one admitted re-export is a whole-module `@_exported public import` in a target's own "
                        + "`Sources/<Target>/exports.swift`.",
                    basis: .judgement("SOURCE-EXPORTED-IMPORT"),
                    fix: nil,
                    check: .detector(
                        sees: "each `@_exported` import under `Sources`; a public whole-module one in a target's own "
                            + "`exports.swift` is passed over; so is a file under a folder named Generated",
                        repair: .cheap
                    )
                ),
                applies: .not(.path(containing: "/Generated/")),
                examples: [
                    .breach(
                        "re-export",
                        at: "Sources/Architecture Consumer/Consumer.swift",
                        "@_exported public import Owner"
                    ),
                    .passes(
                        "exports file",
                        at: "Sources/Architecture Consumer/exports.swift",
                        "@_exported public import Owner"
                    ),
                    .breach(
                        "exports file near miss",
                        at: "Sources/Architecture Consumer/exports.swift",
                        count: 2,
                        "@_exported import Owner\n@_exported public import struct Owner.Value"
                    ),
                    .breach(
                        "exports-like file name",
                        at: "Sources/Architecture Consumer/Owner exports.swift",
                        "@_exported public import Owner"
                    ),
                    .passes(
                        "plain",
                        at: "Sources/Architecture Consumer/Consumer.swift",
                        "public import Owner"
                    ),
                    .passes(
                        "test",
                        at: "Tests/Architecture Consumer Tests/exports.swift",
                        "@_exported import Owner"
                    ),
                    .outside(
                        "in a generated file",
                        at: "Sources/Vendor/Generated/Vendor.Exports.swift",
                        "@_exported public import Vendor_Types"
                    ),
                ]
            )
        }
    }
#endif
