#if Command
    public import Lint_Place
    internal import Rule

    extension Lint.Definition {

        public static var `repository name`: Self {
            .`repository name`(standards: false, product: false)
        }

        public static var `repository name of a standards package`: Self {
            .`repository name`(standards: true, product: false)
        }

        public static var `repository name of a product`: Self {
            .`repository name`(standards: false, product: true)
        }

        public static func `repository name`(standards: Bool, product: Bool) -> Self {
            func named(_ name: String) -> String { "let package = Package(name: \"\(name)\")" }
            var examples: [Example] = []
            if standards {
                examples = [
                    .passes("a standards body", at: "Package.swift", named("incits-publications")),
                    .breach("a standards document in the plural", at: "Package.swift", named("incits-tables")),
                    .passes(
                        "a standard's own plural name",
                        at: "Package.swift",
                        "let package = Package(name: \"iana-media-types\", targets: [.target(name: \"IANA Media Types\")])"
                    ),
                ]
            }
            examples += [
                .breach("plural and a language", at: "Package.swift", count: product ? 1 : 2, named("swift-sockets")),
                standards || product
                    ? .passes("plural", at: "Package.swift", named("sockets"))
                    : .breach("plural", at: "Package.swift", named("sockets")),
                .passes("a publication's own plural name", at: "Package.swift", named("meta-threads")),
                .passes("singular", at: "Package.swift", named("socket")),
                .passes("a framework's extensions", at: "Package.swift", named("standard-library-extensions")),
                .passes("an operating system's name", at: "Package.swift", named("windows")),
                .passes("words that end in s", at: "Package.swift", named("acoustics-analysis")),
                .passes("an abbreviation that ends in s", at: "Package.swift", named("tls")),
                .breach("a company's name alone", at: "Package.swift", named("apple")),
                .breach("a body's name alone", at: "Package.swift", named("iso")),
                .passes("a publisher's namespace", at: "Package.swift", named("apple-publications")),
                .passes("a publisher's interface", at: "Package.swift", named("stripe-api")),
                .passes("a publication's own name", at: "Package.swift", named("dwarf")),
            ]
            return Self(
                Rule(
                    "repository name",
                    statement: "a repository is named for its concept in the singular, names no programming language and is not only the name of a company or a body; a product in "
                        + "rule-works may keep a plural name, and so may an interface whose publisher names its product in the plural "
                        + "(`meta-threads`).",
                    reason: nil,
                    basis: .judgement(nil),
                    fix: nil,
                    cases: [
                        .init(
                            "plural",
                            "a repository is named for its concept in the singular, names no programming language and is not only the name of a company or a body; a product in "
                                + "rule-works may keep a plural name, and so may an interface whose publisher names its product in the plural "
                                + "(`meta-threads`). `‹name›` ends in the plural `‹word›`; name the one thing."
                        ),
                        .init(
                            "language",
                            "a repository is named for its concept in the singular, names no programming language and is not only the name of a company or a body; a product in "
                                + "rule-works may keep a plural name, and so may an interface whose publisher names its product in the plural "
                                + "(`meta-threads`). `‹name›` names the language `‹language›`; leave it out."
                        ),
                        .init(
                            "publisher",
                            "no package is named with only the name of a company or a body. `‹name›` is one; name the publication "
                                + "(`ietf-rfc-3986`), the namespace of its publisher `‹name›-publications`, or its interface `‹name›-api`."
                        ),
                    ],
                    check: .detector(
                        sees: "the package name of the root manifest and the name of the repository; a name with a dot, a publication's own "
                            + "plural name and a framework's extensions are passed over",
                        repair: .cheap
                    )
                ),
                applies: .always,
                examples: examples
            )
        }

        public static var `repository name of a fork`: Self {
            let statement =
                "a fork is named `owner-Name`, as its upstream spells both; a fork of a repository of Apple, or of code under "
                + "the BSD-3 licence, is named without the owner."
            return Self(
                Rule(
                    "repository name",
                    statement: statement,
                    reason: "The licence of BSD-3 and Apple's guidelines forbid a name that uses the owner's to suggest its support.",
                    basis: .judgement(nil),
                    fix: nil,
                    cases: [
                        .init("owner", "\(statement) `‹name›` carries the owner `‹owner›`; name it `‹plain›`.")
                    ],
                    check: .detector(
                        sees: "the name of the repository, its original in rule.codes' inventory and the licence file at its root",
                        repair: .cheap
                    )
                ),
                applies: .always,
                examples: [
                    .breach(
                        "a fork of Apple with its owner",
                        at: Lint.Place("Package.swift", in: .init("apple-swift-log", kind: "fork")),
                        "let package = Package(name: \"swift-log\")"
                    ),
                    .passes(
                        "a fork without the owner",
                        at: Lint.Place("Package.swift", in: .init("swift-log", kind: "fork")),
                        "let package = Package(name: \"swift-log\")"
                    ),
                    .passes(
                        "a fork of another owner",
                        at: Lint.Place("Package.swift", in: .init("onevcat-Rainbow", kind: "fork")),
                        "let package = Package(name: \"Rainbow\")"
                    ),
                ]
            )
        }
    }
#endif
