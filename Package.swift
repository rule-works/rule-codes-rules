// swift-tools-version: 6.4

import PackageDescription

let package = Package(
    name: "rule-codes-rules",
    platforms: [
        .macOS(.v27),
        .iOS(.v27),
        .tvOS(.v27),
        .watchOS(.v27),
        .visionOS(.v27),
    ],
    products: [
        .executable(
            name: "rule",
            targets: ["Rule CLI"]
        )
    ],
    traits: [
        .trait(
            name: "Command",
            description: "The rule command and the linter's rules: all this package holds."
        )
    ],
    dependencies: [
        .package(
            url: "https://github.com/rule-codes/fleet",
            branch: "main",
            traits: [.trait(name: "Command", condition: .when(traits: ["Command"]))]
        ),
        .package(url: "https://github.com/rule-codes/byte", branch: "main"),
        .package(url: "https://github.com/rule-codes/cardinal", branch: "main"),
        .package(url: "https://github.com/rule-codes/text", branch: "main", traits: ["Byte"]),
        .package(url: "https://github.com/rule-codes/tagged", branch: "main"),
        .package(url: "https://github.com/swiftlang/swift-syntax.git", "604.0.0"..<"605.0.0"),
        .package(url: "https://github.com/rule-codes/lint", branch: "main", traits: ["Rule", "Runner"]),
        .package(url: "https://github.com/rule-codes/console", branch: "main"),
        .package(url: "https://github.com/rule-codes/file-system", branch: "main", traits: ["Threads"]),
        .package(url: "https://github.com/rule-codes/git", branch: "main", traits: ["JSON"]),
        .package(url: "https://github.com/rule-codes/package-manager", branch: "main", traits: ["SwiftSyntax"]),
        .package(url: "https://github.com/rule-codes/package", branch: "main"),
        .package(url: "https://github.com/rule-codes/package-graph", branch: "main", traits: ["SwiftSyntax"]),
        .package(url: "https://github.com/rule-codes/path", branch: "main"),
        .package(url: "https://github.com/rule-codes/product", branch: "main", traits: ["Macro", "Syntax"]),
        .package(url: "https://github.com/rule-codes/algebra", branch: "main", traits: [.defaults, "Syntax"]),
        .package(url: "https://github.com/rule-codes/guidance", branch: "main"),
        .package(url: "https://github.com/rule-codes/rule", branch: "main"),
    ],
    targets: [
        .executableTarget(
            name: "Rule CLI",
            dependencies: [
                .product(name: "Fleet Command", package: "fleet", condition: .when(traits: ["Command"])),
                .product(name: "Fleet", package: "fleet", condition: .when(traits: ["Command"])),
                .product(name: "Fleet Policy", package: "fleet", condition: .when(traits: ["Command"])),
                .target(name: "Rule Policy"),
            ],
            plugins: [.plugin(name: "Fleet Commit", package: "fleet")]
        ),
        .testTarget(
            name: "Integration Tests",
            dependencies: [
                .product(name: "Fleet", package: "fleet", condition: .when(traits: ["Command"])),
                .product(name: "Fleet Command", package: "fleet", condition: .when(traits: ["Command"])),
                .product(name: "Fleet Policy", package: "fleet", condition: .when(traits: ["Command"])),
                .product(name: "Fleet Repository Policy", package: "fleet", condition: .when(traits: ["Command"])),
                .product(name: "Git", package: "git", condition: .when(traits: ["Command"])),
            ]
        ),
        .testTarget(
            name: "Rule Policy Tests",
            dependencies: [
                .product(name: "Byte", package: "byte", condition: .when(traits: ["Command"])),
                .product(name: "File System", package: "file-system", condition: .when(traits: ["Command"])),
                .product(name: "Git", package: "git", condition: .when(traits: ["Command"])),
                .product(name: "Git Client", package: "git", condition: .when(traits: ["Command"])),
                .product(name: "Fleet", package: "fleet", condition: .when(traits: ["Command"])),
                .product(name: "Fleet Policy", package: "fleet", condition: .when(traits: ["Command"])),
                .product(name: "Fleet Command", package: "fleet", condition: .when(traits: ["Command"])),
                .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Rule", package: "rule", condition: .when(traits: ["Command"])),
                .target(name: "Rule Policy"),
                .product(name: "Guidance", package: "guidance", condition: .when(traits: ["Command"])),
                .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
            ]
        ),
        .target(
            name: "Rule Policy",
            dependencies: [
                .product(name: "Fleet", package: "fleet", condition: .when(traits: ["Command"])),
                .product(name: "Fleet Policy", package: "fleet", condition: .when(traits: ["Command"])),
                .target(name: "Linter Product Rules"),
                .target(name: "Linter Rule Rules"),
                .target(name: "Rule Definitions"),
                .target(name: "Rule Linter Rule Naming"),
                .product(name: "Guidance", package: "guidance", condition: .when(traits: ["Command"])),
                .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Tagged", package: "tagged", condition: .when(traits: ["Command"])),
            ]
        ),
        .target(
            name: "Rule Linter Rule Architecture",
            dependencies: [
                .product(name: "Fleet Policy", package: "fleet", condition: .when(traits: ["Command"])),
                .product(name: "Path", package: "path", condition: .when(traits: ["Command"])),
                .target(name: "Rule Definitions"),
                .target(name: "Rule Linter Rule Adapter"),
                .product(name: "Fleet", package: "fleet", condition: .when(traits: ["Command"])),
                .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Rule Scope", package: "lint", condition: .when(traits: ["Command"])),
                .target(name: "Rule Linter Rule Manifest"),
                .product(name: "Package", package: "package", condition: .when(traits: ["Command"])),
                .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
            ]
        ),
        .target(
            name: "Rule Linter Rule Naming",
            dependencies: [
                .product(name: "Path", package: "path", condition: .when(traits: ["Command"])),
                .target(name: "Rule Definitions"),
                .product(name: "Fleet Policy", package: "fleet", condition: .when(traits: ["Command"])),
                .product(name: "Byte", package: "byte", condition: .when(traits: ["Command"])),
                .product(name: "Package", package: "package", condition: .when(traits: ["Command"])),
                .product(name: "File System", package: "file-system", condition: .when(traits: ["Command"])),
                .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Rule Scope", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "SwiftParser", package: "swift-syntax", condition: .when(traits: ["Command"])),
                .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
            ]
        ),
        .target(
            name: "Rule Linter Rule Foundation",
            dependencies: [
                .product(name: "Path", package: "path", condition: .when(traits: ["Command"])),
                .target(name: "Rule Definitions"),
                .target(name: "Rule Linter Rule Adapter"),
                .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Rule Scope", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
            ]
        ),
        .target(
            name: "Rule Linter Rule Framework",
            dependencies: [
                .product(name: "Path", package: "path", condition: .when(traits: ["Command"])),
                .target(name: "Rule Definitions"),
                .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Rule Scope", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
            ]
        ),
        .target(
            name: "Rule Linter Rule Byte",
            dependencies: [
                .product(name: "Path", package: "path", condition: .when(traits: ["Command"])),
                .target(name: "Rule Definitions"),
                .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Rule Scope", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
            ]
        ),
        .target(
            name: "Rule Linter Rule Closure",
            dependencies: [
                .target(name: "Rule Definitions"),
                .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Rule Scope", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
            ]
        ),
        .target(
            name: "Rule Linter Rule Idiom",
            dependencies: [
                .target(name: "Rule Definitions"),
                .target(name: "Rule Linter Rule Manifest"),
                .product(name: "Algebra Shape Syntax", package: "algebra", condition: .when(traits: ["Command"])),
                .product(name: "Product Syntax", package: "product", condition: .when(traits: ["Command"])),
                .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Rule Scope", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "SwiftParser", package: "swift-syntax", condition: .when(traits: ["Command"])),
                .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
            ]
        ),
        .target(
            name: "Rule Linter Rule Manifest",
            dependencies: [
                .product(name: "Package Manager Syntax", package: "package-manager", condition: .when(traits: ["Command"])),
                .product(name: "Fleet Manifest", package: "fleet", condition: .when(traits: ["Command"])),
                .product(name: "Git", package: "git", condition: .when(traits: ["Command"])),
                .product(name: "Path", package: "path", condition: .when(traits: ["Command"])),
                .product(name: "Lint Rule Package", package: "lint", condition: .when(traits: ["Command"])),
                .target(name: "Rule Definitions"),
                .product(name: "Fleet", package: "fleet", condition: .when(traits: ["Command"])),
                .product(name: "Fleet Repository Policy", package: "fleet", condition: .when(traits: ["Command"])),
                .product(name: "Console", package: "console", condition: .when(traits: ["Command"])),
                .product(name: "File System", package: "file-system", condition: .when(traits: ["Command"])),
                .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Rule Scope", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Package", package: "package", condition: .when(traits: ["Command"])),
                .product(name: "SwiftParser", package: "swift-syntax", condition: .when(traits: ["Command"])),
                .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
                .product(name: "Package Manager Model", package: "package-manager", condition: .when(traits: ["Command"])),
                .product(name: "Package Graph Syntax", package: "package-graph", condition: .when(traits: ["Command"])),
                .product(name: "Byte", package: "byte", condition: .when(traits: ["Command"])),
                .product(name: "Product Macro", package: "product", condition: .when(traits: ["Command"])),
            ]
        ),
        .target(
            name: "Rule Linter Rule Memory",
            dependencies: [
                .target(name: "Rule Definitions"),
                .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Rule Scope", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
            ]
        ),
        .target(
            name: "Rule Linter Rule Concurrency",
            dependencies: [
                .product(name: "Path", package: "path", condition: .when(traits: ["Command"])),
                .target(name: "Rule Definitions"),
                .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Rule Scope", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
            ]
        ),
        .target(
            name: "Rule Linter Rule Allocation",
            dependencies: [
                .product(name: "Path", package: "path", condition: .when(traits: ["Command"])),
                .target(name: "Rule Definitions"),
                .product(name: "Fleet", package: "fleet", condition: .when(traits: ["Command"])),
                .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Rule Scope", package: "lint", condition: .when(traits: ["Command"])),
                .target(name: "Rule Linter Rule Manifest"),
                .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
            ]
        ),
        .target(
            name: "Rule Linter Rule Platform",
            dependencies: [
                .product(name: "Path", package: "path", condition: .when(traits: ["Command"])),
                .product(name: "Package", package: "package", condition: .when(traits: ["Command"])),
                .target(name: "Rule Definitions"),
                .product(name: "Fleet", package: "fleet", condition: .when(traits: ["Command"])),
                .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
                .target(name: "Rule Linter Rule Manifest"),
                .target(name: "Rule Linter Rule Naming"),
                .product(name: "Lint Rule Scope", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
            ]
        ),
        .target(
            name: "Rule Linter Rule Structure",
            dependencies: [
                .product(name: "Path", package: "path", condition: .when(traits: ["Command"])),
                .target(name: "Rule Definitions"),
                .product(name: "Fleet", package: "fleet", condition: .when(traits: ["Command"])),
                .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Rule Scope", package: "lint", condition: .when(traits: ["Command"])),
                .target(name: "Rule Linter Rule Manifest"),
                .product(name: "Lint Rule Structure", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Byte", package: "byte", condition: .when(traits: ["Command"])),
                .product(name: "Cardinal", package: "cardinal", condition: .when(traits: ["Command"])),
                .product(name: "File System", package: "file-system", condition: .when(traits: ["Command"])),
                .product(name: "SwiftParser", package: "swift-syntax", condition: .when(traits: ["Command"])),
                .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
            ]
        ),
        .target(
            name: "Rule Linter Rule Testing",
            dependencies: [
                .product(name: "Path", package: "path", condition: .when(traits: ["Command"])),
                .product(name: "Package", package: "package", condition: .when(traits: ["Command"])),
                .target(name: "Rule Definitions"),
                .product(name: "File System", package: "file-system", condition: .when(traits: ["Command"])),
                .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Rule Scope", package: "lint", condition: .when(traits: ["Command"])),
                .target(name: "Rule Linter Rule Manifest"),
                .product(name: "SwiftParser", package: "swift-syntax", condition: .when(traits: ["Command"])),
                .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
            ]
        ),
        .target(
            name: "Rule Linter Rule Throws",
            dependencies: [
                .target(name: "Rule Definitions"),
                .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Rule Scope", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
            ]
        ),
        .target(
            name: "Rule Linter Rule Try",
            dependencies: [
                .target(name: "Rule Definitions"),
                .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Rule Scope", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
            ]
        ),
        .target(
            name: "Rule Linter Rule Unchecked",
            dependencies: [
                .target(name: "Rule Definitions"),
                .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Rule Scope", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
            ]
        ),
        .target(
            name: "Rule Linter Rule Raw Value",
            dependencies: [
                .target(name: "Rule Definitions"),
                .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Rule Scope", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
            ]
        ),
        .target(
            name: "Rule Linter Rule Cardinal",
            dependencies: [
                .target(name: "Rule Definitions"),
                .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Rule Scope", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
                .product(name: "SwiftOperators", package: "swift-syntax", condition: .when(traits: ["Command"])),
            ]
        ),
        .target(
            name: "Linter Rule Rules",
            dependencies: [
                .product(name: "Fleet Policy", package: "fleet", condition: .when(traits: ["Command"])),
                .product(name: "Fleet", package: "fleet", condition: .when(traits: ["Command"])),
                .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
                .target(name: "Rule Linter Rule Architecture"),
                .target(name: "Rule Linter Rule Naming"),
                .target(name: "Rule Linter Rule Foundation"),
                .target(name: "Rule Linter Rule Framework"),
                .target(name: "Rule Linter Rule Byte"),
                .target(name: "Rule Linter Rule Closure"),
                .target(name: "Rule Linter Rule Idiom"),
                .target(name: "Rule Linter Rule Manifest"),
                .target(name: "Rule Linter Rule Memory"),
                .target(name: "Rule Linter Rule Concurrency"),
                .target(name: "Rule Linter Rule Allocation"),
                .target(name: "Rule Linter Rule Platform"),
                .target(name: "Rule Linter Rule Product"),
                .target(name: "Rule Linter Rule Seam"),
                .target(name: "Rule Linter Rule Structure"),
                .target(name: "Rule Linter Rule Testing"),
                .target(name: "Rule Linter Rule Throws"),
                .target(name: "Rule Linter Rule Try"),
                .target(name: "Rule Linter Rule Unchecked"),
                .target(name: "Rule Linter Rule Raw Value"),
                .target(name: "Rule Linter Rule Cardinal"),
                .product(name: "Lint Rule", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Package", package: "package", condition: .when(traits: ["Command"])),
            ]
        ),
        .testTarget(
            name: "Rule Linter Rule Architecture Tests",
            dependencies: [
                .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
                .product(name: "Fleet", package: "fleet", condition: .when(traits: ["Command"])),
                .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
                .target(name: "Rule Linter Rule Architecture"),
                .product(name: "Lint Rule Test Support", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Package", package: "package", condition: .when(traits: ["Command"])),
                .product(name: "SwiftParser", package: "swift-syntax", condition: .when(traits: ["Command"])),
            ]
        ),
        .testTarget(
            name: "Rule Linter Rule Naming Tests",
            dependencies: [
                .product(name: "Path", package: "path", condition: .when(traits: ["Command"])),
                .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
                .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
                .target(name: "Rule Linter Rule Naming"),
                .product(name: "Lint Engine", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Rule Test Support", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Package", package: "package", condition: .when(traits: ["Command"])),
                .product(name: "SwiftParser", package: "swift-syntax", condition: .when(traits: ["Command"])),
                .product(name: "Text", package: "text", condition: .when(traits: ["Command"])),
            ]
        ),
        .testTarget(
            name: "Rule Linter Rule Foundation Tests",
            dependencies: [
                .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
                .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
                .target(name: "Rule Linter Rule Foundation"),
                .product(name: "Lint Rule Test Support", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "SwiftParser", package: "swift-syntax", condition: .when(traits: ["Command"])),
            ]
        ),
        .testTarget(
            name: "Rule Linter Rule Framework Tests",
            dependencies: [
                .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
                .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
                .target(name: "Rule Linter Rule Framework"),
                .product(name: "Lint Rule Testing", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Rule Test Support", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "SwiftParser", package: "swift-syntax", condition: .when(traits: ["Command"])),
            ]
        ),
        .testTarget(
            name: "Rule Linter Rule Byte Tests",
            dependencies: [
                .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
                .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
                .target(name: "Rule Linter Rule Byte"),
                .product(name: "Lint Rule Test Support", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "SwiftParser", package: "swift-syntax", condition: .when(traits: ["Command"])),
            ]
        ),
        .testTarget(
            name: "Rule Linter Rule Closure Tests",
            dependencies: [
                .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
                .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
                .target(name: "Rule Linter Rule Closure"),
                .product(name: "Lint Rule Test Support", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "SwiftParser", package: "swift-syntax", condition: .when(traits: ["Command"])),
            ]
        ),
        .testTarget(
            name: "Rule Linter Rule Idiom Tests",
            dependencies: [
                .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
                .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
                .target(name: "Rule Linter Rule Idiom"),
                .product(name: "Lint Engine", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Rule Test Support", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "SwiftParser", package: "swift-syntax", condition: .when(traits: ["Command"])),
                .product(name: "Text", package: "text", condition: .when(traits: ["Command"])),
            ]
        ),
        .testTarget(
            name: "Rule Linter Rule Manifest Tests",
            dependencies: [
                .product(name: "File System", package: "file-system", condition: .when(traits: ["Command"])),
                .product(name: "Git", package: "git", condition: .when(traits: ["Command"])),
                .product(name: "Path", package: "path", condition: .when(traits: ["Command"])),
                .product(name: "Lint Rule Package", package: "lint", condition: .when(traits: ["Command"])),
                .target(name: "Rule Definitions"),
                .product(name: "Text", package: "text", condition: .when(traits: ["Command"])),
                .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
                .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Fleet", package: "fleet", condition: .when(traits: ["Command"])),
                .target(name: "Rule Linter Rule Manifest"),
                .product(name: "Lint Engine", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Rule Scope", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Rule Test Support", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "SwiftParser", package: "swift-syntax", condition: .when(traits: ["Command"])),
            ]
        ),
        .testTarget(
            name: "Rule Linter Rule Memory Tests",
            dependencies: [
                .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
                .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
                .target(name: "Rule Linter Rule Memory"),
                .product(name: "Lint Rule Test Support", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "SwiftParser", package: "swift-syntax", condition: .when(traits: ["Command"])),
            ]
        ),
        .testTarget(
            name: "Rule Linter Rule Concurrency Tests",
            dependencies: [
                .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
                .target(name: "Rule Linter Rule Concurrency"),
                .product(name: "Lint Engine", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Rule Test Support", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "SwiftParser", package: "swift-syntax", condition: .when(traits: ["Command"])),
                .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
                .product(name: "Text", package: "text", condition: .when(traits: ["Command"])),
            ]
        ),
        .testTarget(
            name: "Rule Linter Rule Platform Tests",
            dependencies: [
                .target(name: "Rule Linter Rule Manifest"),
                .product(name: "Text", package: "text", condition: .when(traits: ["Command"])),
                .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
                .product(name: "Fleet", package: "fleet", condition: .when(traits: ["Command"])),
                .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
                .target(name: "Rule Linter Rule Platform"),
                .product(name: "Lint Rule Testing", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Rule Test Support", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "SwiftParser", package: "swift-syntax", condition: .when(traits: ["Command"])),
            ]
        ),
        .testTarget(
            name: "Rule Linter Rule Allocation Tests",
            dependencies: [
                .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
                .target(name: "Rule Linter Rule Allocation"),
                .product(name: "Fleet", package: "fleet", condition: .when(traits: ["Command"])),
                .product(name: "Lint Rule Test Support", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "SwiftParser", package: "swift-syntax", condition: .when(traits: ["Command"])),
            ]
        ),
        .testTarget(
            name: "Rule Linter Rule Structure Tests",
            dependencies: [
                .product(name: "Path", package: "path", condition: .when(traits: ["Command"])),
                .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
                .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
                .target(name: "Rule Linter Rule Structure"),
                .product(name: "Lint Rule Structure", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Rule Testing", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Rule Test Support", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "SwiftParser", package: "swift-syntax", condition: .when(traits: ["Command"])),
            ]
        ),
        .testTarget(
            name: "Rule Linter Rule Testing Tests",
            dependencies: [
                .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
                .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
                .target(name: "Rule Linter Rule Testing"),
                .product(name: "Lint Rule Testing", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Rule Test Support", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "SwiftParser", package: "swift-syntax", condition: .when(traits: ["Command"])),
                .product(name: "Text", package: "text", condition: .when(traits: ["Command"])),
            ]
        ),
        .testTarget(
            name: "Rule Linter Rule Throws Tests",
            dependencies: [
                .product(name: "Text", package: "text", condition: .when(traits: ["Command"])),
                .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
                .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Engine", package: "lint", condition: .when(traits: ["Command"])),
                .target(name: "Rule Linter Rule Throws"),
                .product(name: "Lint Rule Test Support", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "SwiftParser", package: "swift-syntax", condition: .when(traits: ["Command"])),
            ]
        ),
        .testTarget(
            name: "Rule Linter Rule Try Tests",
            dependencies: [
                .product(name: "Text", package: "text", condition: .when(traits: ["Command"])),
                .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
                .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
                .target(name: "Rule Linter Rule Try"),
                .product(name: "Lint Engine", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Byte", package: "byte", condition: .when(traits: ["Command"])),
                .product(name: "Lint Rule Test Support", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "SwiftParser", package: "swift-syntax", condition: .when(traits: ["Command"])),
            ]
        ),
        .testTarget(
            name: "Rule Linter Rule Unchecked Tests",
            dependencies: [
                .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
                .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
                .target(name: "Rule Linter Rule Unchecked"),
                .product(name: "Lint Rule Test Support", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "SwiftParser", package: "swift-syntax", condition: .when(traits: ["Command"])),
            ]
        ),
        .testTarget(
            name: "Rule Linter Rule Raw Value Tests",
            dependencies: [
                .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
                .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
                .target(name: "Rule Linter Rule Raw Value"),
                .product(name: "Lint Rule Test Support", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "SwiftParser", package: "swift-syntax", condition: .when(traits: ["Command"])),
            ]
        ),
        .testTarget(
            name: "Rule Linter Rule Cardinal Tests",
            dependencies: [
                .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
                .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
                .target(name: "Rule Linter Rule Cardinal"),
                .product(name: "Lint Rule Test Support", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "SwiftParser", package: "swift-syntax", condition: .when(traits: ["Command"])),
            ]
        ),
        .testTarget(
            name: "Linter Rule Rules Tests",
            dependencies: [
                .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
                .product(name: "SwiftParser", package: "swift-syntax", condition: .when(traits: ["Command"])),
                .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
                .target(name: "Linter Rule Rules"),
                .product(name: "Fleet", package: "fleet", condition: .when(traits: ["Command"])),
                .target(name: "Rule Linter Rule Architecture"),
                .target(name: "Rule Linter Rule Manifest"),
                .target(name: "Rule Linter Rule Naming"),
                .target(name: "Rule Linter Rule Raw Value"),
                .target(name: "Rule Linter Rule Structure"),
                .target(name: "Rule Linter Rule Testing"),
                .product(name: "Lint Rule", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Rule Test Support", package: "lint", condition: .when(traits: ["Command"])),
            ]
        ),
        .target(
            name: "Rule Linter Rule Seam",
            dependencies: [
                .product(name: "Package", package: "package", condition: .when(traits: ["Command"])),
                .product(name: "Git", package: "git", condition: .when(traits: ["Command"])),
                .target(name: "Rule Definitions"),
                .target(name: "Rule Linter Rule Manifest"),
                .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Rule Scope", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Path", package: "path", condition: .when(traits: ["Command"])),
                .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
                .product(name: "Product Macro", package: "product", condition: .when(traits: ["Command"])),
            ]
        ),
        .testTarget(
            name: "Rule Linter Rule Seam Tests",
            dependencies: [
                .product(name: "Path", package: "path", condition: .when(traits: ["Command"])),
                .target(name: "Rule Linter Rule Seam"),
                .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Rule Test Support", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "SwiftParser", package: "swift-syntax", condition: .when(traits: ["Command"])),
            ]
        ),
        .target(
            name: "Rule Linter Rule Adapter",
            dependencies: [
                .target(name: "Rule Definitions"),
                .target(name: "Rule Linter Rule Seam"),
                .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Rule Scope", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
            ]
        ),
        .testTarget(
            name: "Rule Linter Rule Adapter Tests",
            dependencies: [
                .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
                .target(name: "Rule Linter Rule Adapter"),
                .product(name: "Lint Rule Test Support", package: "lint", condition: .when(traits: ["Command"])),
            ]
        ),
        .target(
            name: "Rule Definitions",
            dependencies: [
                .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Fleet Policy", package: "fleet", condition: .when(traits: ["Command"])),
                .product(name: "Path", package: "path", condition: .when(traits: ["Command"])),
                .product(name: "Fleet", package: "fleet", condition: .when(traits: ["Command"])),
                .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Rule Definitions", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Rule", package: "rule", condition: .when(traits: ["Command"])),
            ]
        ),
        .testTarget(
            name: "Rule Definitions Tests",
            dependencies: [
                .target(name: "Rule Definitions"),
                .product(name: "Byte", package: "byte", condition: .when(traits: ["Command"])),
                .product(name: "SwiftParser", package: "swift-syntax", condition: .when(traits: ["Command"])),
                .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
                .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Path", package: "path", condition: .when(traits: ["Command"])),
            ]
        ),
        .target(
            name: "Rule Linter Rule SQL",
            dependencies: [
                .product(name: "Path", package: "path", condition: .when(traits: ["Command"])),
                .product(name: "File System", package: "file-system", condition: .when(traits: ["Command"])),
                .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
                .target(name: "Rule Definitions"),
                .product(name: "Lint Rule Scope", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "SwiftParser", package: "swift-syntax", condition: .when(traits: ["Command"])),
                .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
                .product(name: "Product Macro", package: "product", condition: .when(traits: ["Command"])),
            ]
        ),
        .testTarget(
            name: "Rule Linter Rule SQL Tests",
            dependencies: [
                .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
                .target(name: "Rule Definitions"),
                .target(name: "Rule Linter Rule SQL"),
                .product(name: "Lint Rule Test Support", package: "lint", condition: .when(traits: ["Command"])),
            ]
        ),
        .target(
            name: "Rule Linter Rule View",
            dependencies: [
                .target(name: "Rule Definitions"),
                .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Rule Scope", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
            ]
        ),
        .testTarget(
            name: "Rule Linter Rule View Tests",
            dependencies: [
                .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
                .target(name: "Rule Linter Rule View"),
                .product(name: "Lint Rule Scope", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Rule Test Support", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
            ]
        ),
        .target(
            name: "Rule Linter Rule Feature",
            dependencies: [
                .product(name: "Path", package: "path", condition: .when(traits: ["Command"])),
                .target(name: "Rule Definitions"),
                .target(name: "Rule Linter Rule Seam"),
                .target(name: "Rule Linter Rule View"),
                .product(name: "File System", package: "file-system", condition: .when(traits: ["Command"])),
                .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Rule Scope", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
                .product(name: "SwiftParser", package: "swift-syntax", condition: .when(traits: ["Command"])),
            ]
        ),
        .testTarget(
            name: "Rule Linter Rule Feature Tests",
            dependencies: [
                .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
                .target(name: "Rule Linter Rule Feature"),
                .product(name: "Lint Rule Test Support", package: "lint", condition: .when(traits: ["Command"])),
            ]
        ),
        .target(
            name: "Rule Linter Rule Product",
            dependencies: [
                .product(name: "Path", package: "path", condition: .when(traits: ["Command"])),
                .target(name: "Rule Definitions"),
                .product(name: "File System", package: "file-system", condition: .when(traits: ["Command"])),
                .target(name: "Rule Linter Rule Adapter"),
                .target(name: "Rule Linter Rule Manifest"),
                .target(name: "Rule Linter Rule Seam"),
                .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Rule Scope", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "SwiftParser", package: "swift-syntax", condition: .when(traits: ["Command"])),
                .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
            ]
        ),
        .testTarget(
            name: "Rule Linter Rule Product Tests",
            dependencies: [
                .target(name: "Rule Linter Rule Manifest"),
                .product(name: "Text", package: "text", condition: .when(traits: ["Command"])),
                .target(name: "Rule Linter Rule Product"),
                .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Rule Test Support", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Rule", package: "lint", condition: .when(traits: ["Command"])),
            ]
        ),
        .target(
            name: "Linter Product Rules",
            dependencies: [
                .target(name: "Rule Linter Rule Manifest"),
                .target(name: "Rule Linter Rule Architecture"),
                .target(name: "Rule Linter Rule Adapter"),
                .target(name: "Rule Linter Rule Feature"),
                .target(name: "Rule Linter Rule Naming"),
                .target(name: "Rule Linter Rule Product"),
                .target(name: "Rule Linter Rule Seam"),
                .target(name: "Rule Linter Rule SQL"),
                .target(name: "Rule Linter Rule View"),
                .target(name: "Linter Rule Rules"),
                .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
            ]
        ),
        .testTarget(
            name: "Linter Product Rules Tests",
            dependencies: [
                .product(name: "Lint Rule Structure", package: "lint", condition: .when(traits: ["Command"])),
                .target(name: "Rule Definitions"),
                .target(name: "Rule Linter Rule Closure"),
                .target(name: "Rule Linter Rule Framework"),
                .target(name: "Rule Linter Rule Structure"),
                .target(name: "Rule Linter Rule Testing"),
                .target(name: "Rule Linter Rule Throws"),
                .target(name: "Linter Product Rules"),
                .target(name: "Linter Rule Rules"),
                .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Rule", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Rule Test Support", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "SwiftParser", package: "swift-syntax", condition: .when(traits: ["Command"])),
            ]
        ),
    ]
)
for target in package.targets where ![.system, .binary, .plugin, .macro].contains(target.type) {
    target.swiftSettings =
        (target.swiftSettings ?? []) + [
            .strictMemorySafety(),
            .enableUpcomingFeature("ExistentialAny"),
            .enableUpcomingFeature("InternalImportsByDefault"),
            .enableUpcomingFeature("MemberImportVisibility"),
            .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
            .enableUpcomingFeature("InferIsolatedConformances"),
            .enableExperimentalFeature("Lifetimes"),
            .treatAllWarnings(as: .error),
        ]
}
