#if Command
    public import Fleet
    internal import Git

    extension Fleet.Instance {
        public static let rule = Self(
            organization: "rule-codes",
            interfaces: "rule-interfaces",
            forks: "rule-forks",
            products: "rule-works",
            others: ["rule-law"],
            accounts: ["coenttb"],
            author: .init(name: "Coen ten Thije Boonkkamp", address: "coen@coenttb.com"),
            gitignores: [
                .init(owner: "rule-law", name: "legal"): "legal",
                .init(owner: "rule-codes", name: "toolchain-issues"): "reproducers",
                .init(owner: "rule-works", name: "rule-codes-rules"): "rule",
            ],
            prose: [
                .init(owner: "rule-codes", name: "toolchain-issues"),
                .init(owner: "coenttb", name: "swift-package-manager"),
            ]
        )
    }
#endif
