#if Command
    internal import Path
    internal import Console
    package import File_System
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Package
    internal import Package_Graph_Syntax
    package import Fleet
    internal import Rule_Definitions
    internal import Fleet_Repository_Policy
    internal import SwiftParser
    package import SwiftSyntax
    internal import Synchronization
    internal import Lint_Rule_Package

    extension Lint.Rule {
        public static let `no primary target` = Lint.Rule(.`no primary target`) { source, severity in
            Lint.Rule.observation(manifest: source, severity: severity, identifier: "no primary target") { graph in
                guard !graph.products.isEmpty, let name = graph.name, let position = graph.position else { return nil }
                return manifestNoPrimaryTargetMessage(graph, package: name).map { [(position: position, message: $0)] } ?? []
            }
        }
    }

    extension Lint.Rule {
        public static let `product name` = Lint.Rule(.`product name`) { source, severity in
            Lint.Rule.observation(manifest: source, severity: severity, definition: .`product name`) { graph in
                guard let primary = graph.primaryProduct?.name else { return nil }
                return graph.products.filter { product in
                    product.name != primary && !(product.name.hasPrefix(primary + " ") && product.name != primary + " ")
                }.map { product in
                    Lint.Rule.Site(
                        at: product.position,
                        here: "`\(product.name)` does not begin with `\(primary) `; name it `\(primary)` and its role in words."
                    )
                }
            }
        }
    }

    extension Lint.Rule {
        public static let `stratum target` = Lint.Rule(.`stratum target`) { source, severity in
            let sources = ManifestPackageSources.of(source)
            return Lint.Rule.observation(manifest: source, severity: severity, definition: .`stratum target`) { graph in
                manifestStratumTargetFindings(graph, types: sources.map(manifestPublicTypes) ?? [:])
                    .map { Lint.Rule.Site(at: $0.position, here: $0.here) }
            }
        }
    }

    internal func manifestPublicTypes(_ sources: ManifestPackageSources) -> [Package.Concept: [Swift::String]] {
        var types: [Package.Concept: [Swift::String]] = [:]
        for (target, files) in sources.files.sorted(by: { $0.key < $1.key }) {
            for declaration in files.compactMap({ sources.facts[$0] }).flatMap(\.declarations)
            where declaration.isPublic && declaration.kind != .macro {
                types[Package.Concept(type: declaration.path), default: []].append(target)
            }
        }
        return types
    }

    extension Lint.Rule {

        public static let `package policy revision 1` = `package policy revision 1`(fork: false)

        public static let `package policy revision 1 in fork` = `package policy revision 1`(fork: true)

        internal static func `package policy revision 1`(fork: Swift::Bool) -> Lint.Rule {
            let definition = Lint.Definition.`package policy revision 1`
            return Lint.Rule(
                definition,
                default: .error,
                observe: { source, severity in
                    guard isPackageManifest(source) else {
                        return Lint.Rule.Observation(
                            findings: [],
                            coverage: .measured,
                            applicability: .inapplicable
                        )
                    }

                    let inspection = `Manifest Package Policy Inspection`(source.tree, fork: fork)
                    if let reason = inspection.unmeasuredReason {
                        return Lint.Rule.Observation(
                            findings: [],
                            coverage: .unmeasured(.unsupportedSourceShape(reason))
                        )
                    }

                    let location = Source.Location(
                        fileID: source.file.name.id,
                        filePath: source.file.name.path,
                        line: 1,
                        column: 1
                    )
                    var findings: [Diagnostic.Record] = []

                    func require(
                        _ condition: Swift::Bool,
                        _ name: Swift::String,
                        _ values: [Swift::String: Swift::String] = [:]
                    ) {
                        guard !condition else { return }
                        findings.append(
                            Diagnostic.Record(
                                location: location,
                                severity: severity,
                                identifier: "package policy revision 1",
                                message: definition.rule.message(case: name, values)
                            )
                        )
                    }

                    require(inspection.toolsVersionIs64, "tools version")
                    require(inspection.languageModeIsV6, "language mode")
                    for platform in inspection.applePlatformsNotAtV27.sorted() {
                        require(false, "platform", ["platform": "\(platform)"])
                    }
                    if inspection.hasOrdinaryTargets {
                        for setting in inspection.missingOrdinaryTargetSettings.sorted() {
                            require(false, "target setting", ["setting": "\(setting)"])
                        }
                    }

                    return Lint.Rule.Observation(findings: findings, coverage: .measured)
                }
            )
        }
    }

    extension Lint.Rule {
        public static let `commercial license in private repository` =
            Lint.Rule(.`commercial license in private repository`) { _ in nil }

        public static let `commercial license` = Lint.Rule(.`commercial license`) { source in
            guard Manifest.isRoot(path: source.path), source.index.license != .unread else { return nil }
            guard !source.index.documents.contains(Fleet::Fleet.Markdown.commercialLicense) else { return [] }
            return [Lint.Rule.Site(at: AbsolutePosition(utf8Offset: 0))]
        }
    }

    extension Lint.Rule {
        public static let `trait conditional product dependency` = Lint.Rule(
            .`trait conditional product dependency`,
            repair: { source in
                guard isPackageManifest(source)
                else { return .unchanged }
                let sources = ManifestPackageSources.of(source)
                let graph = Package.Manifest.Declaration(tree: source.tree)
                guard graph.unhandledSourceShape == nil else { return .unchanged }
                let repairs = manifestTraitConditionalProductDependencyRepairs(graph) { target in
                    manifestTargetSourceGate(target, in: sources, declared: Swift::Set(graph.traits))
                }
                guard let contents = manifestTraitConditionalProductDependencyFixed(source.tree, repairs: repairs)
                else { return .unchanged }
                return .edits([.rewrite(path: source.path, contents: contents)])
            },
            observe: { source, severity in
                let sources = ManifestPackageSources.of(source)
                return Lint.Rule.observation(
                    manifest: source,
                    severity: severity,
                    identifier: "trait conditional product dependency"
                ) { graph in
                    manifestTraitConditionalProductDependencyFindings(graph) { target in
                        manifestTargetSourceGate(target, in: sources, declared: Swift::Set(graph.traits))
                    }
                }
            }
        )
    }

    extension Lint.Rule {
        public static let `markdown file` = Lint.Rule(.`markdown file`) { source in
            Fleet::Fleet.Markdown.stray(source.index.documents, packages: source.index.packages).map { document in
                Lint.Rule.Site(
                    at: AbsolutePosition(utf8Offset: 0),
                    found: "`\(document)` is prose outside a package's README.md."
                )
            }
        }
    }

    extension Lint.Rule {
        package static func observation(
            manifest source: borrowing Lint.Source.Parsed,
            severity: Diagnostic.Severity,
            definition: Lint.Definition,
            sites: (Package.Manifest.Declaration) -> [Lint.Rule.Site]?
        ) -> Lint.Rule.Observation {
            observation(manifest: source, severity: severity, identifier: definition.rule.id) { graph in
                sites(graph)?.map { site in
                    (
                        position: site.position,
                        message: site.named.map { definition.rule.message(case: $0, site.values) }
                            ?? definition.rule.message(site.found, here: site.here, fix: site.fix)
                    )
                }
            }
        }

        package static func observation(
            manifest source: borrowing Lint.Source.Parsed,
            severity: Diagnostic.Severity,
            identifier: Swift::String,
            findings: (Package.Manifest.Declaration) -> [(position: AbsolutePosition, message: Swift::String)]?
        ) -> Lint.Rule.Observation {
            guard isPackageManifest(source)
            else {
                return Lint.Rule.Observation(findings: [], coverage: .measured, applicability: .inapplicable)
            }
            let graph = Package.Manifest.Declaration(tree: source.tree)
            let coverage: Lint.Rule.Coverage =
                graph.unhandledSourceShape.map { .unmeasured(.unsupportedSourceShape($0)) } ?? .measured
            guard let found = findings(graph) else {
                return Lint.Rule.Observation(findings: [], coverage: coverage, applicability: .inapplicable)
            }
            let records = found.map { finding in
                return source.record(
                    at: finding.position,
                    severity: severity,
                    identifier: identifier,
                    message: finding.message
                )
            }
            return Lint.Rule.Observation(findings: records, coverage: coverage)
        }
    }

    extension Lint.Rule {

        public static let `target import edge` = Lint.Rule(.`target import edge`) { source in
            packageTargetImportEdgeSites(source: source)
        }
    }

    package let platformFrameworks: Swift::Set<Swift::String> = [
        "AppKit", "UIKit", "SwiftUI", "Cocoa", "WatchKit", "TVUIKit", "AVFoundation", "AVFAudio", "AVKit",
        "ScreenCaptureKit", "WebKit", "CloudKit", "Metal", "MetalKit", "Vision", "VisionKit", "Speech", "PhotosUI",
        "Photos", "PDFKit", "QuickLook", "StoreKit", "MapKit", "CoreLocation", "CoreMedia", "CoreVideo", "CoreImage",
        "CoreText", "QuartzCore", "Quartz", "ImageIO", "CoreGraphics", "RealityKit", "ARKit", "SceneKit", "SpriteKit",
        "GameController", "MediaPlayer", "Contacts", "EventKit", "UserNotifications", "AppIntents", "WidgetKit",
        "ActivityKit", "CoreBluetooth", "CoreMotion", "HealthKit", "HomeKit", "LocalAuthentication",
        "AuthenticationServices", "CoreSpotlight", "CoreML", "NaturalLanguage", "FoundationModels",
    ]

    package let packageTargetImportEdgeToolchainModules: Swift::Set<Swift::String> = platformFrameworks.union([
        "Swift", "Testing", "XCTest", "Foundation", "FoundationEssentials",
        "Dispatch", "os", "Darwin", "MachO", "notify", "Glibc", "Musl", "Bionic", "WASILibc", "WinSDK", "Android",
        "Observation", "Synchronization", "Builtin", "CRT", "ucrt",
        "SwiftShims", "DistributedActors", "Distributed", "RegexBuilder",
        "StringProcessing", "CoreFoundation", "ObjectiveC", "simd", "Accelerate",
        "FoundationNetworking", "FoundationXML", "FoundationInternationalization",
        "SwiftUI", "AppKit", "UIKit", "WebKit", "Network", "Security", "CryptoKit",
        "CoreGraphics", "CoreImage", "ImageIO", "UniformTypeIdentifiers", "AVFoundation", "Combine",
        "CoreText", "QuartzCore", "CoreServices", "OSLog", "SystemConfiguration",
        "ScreenCaptureKit", "CoreVideo", "CoreMedia", "Metal", "MetalKit", "AVFAudio", "Speech",
        "Vision", "VisionKit", "Cocoa", "Quartz", "QuickLook", "PDFKit", "PhotosUI", "CoreData",
        "SwiftData", "CloudKit", "CoreLocation", "CoreSpotlight", "CoreTransferable", "Contacts",
        "AppIntents", "BackgroundTasks", "FoundationModels", "JavaScriptCore", "MetricKit",
        "ServiceManagement", "StoreKit", "TabularData", "TipKit", "UserNotifications", "QuickLookThumbnailing",
    ])

    internal func packageTargetImportEdgeDependencyManifests(
        root: Swift::String,
        manifest: Package.Manifest.Declaration
    ) -> (paths: [Swift::String], unread: [Swift::String]) {
        var paths: [Swift::String] = []
        var unread: [Swift::String] = []
        for dependency in manifest.dependencies {
            guard case .path(let relative) = dependency.address else { continue }
            let candidate = root + "/" + relative + "/Package.swift"
            guard Lint.Rule.Scope.File.isFile(candidate) else {
                unread.append(relative)
                continue
            }
            paths.append(candidate)
        }
        for dependency in manifest.dependencies {
            guard case .url(let url) = dependency.address else { continue }
            let tail = url.split(separator: "/").suffix(2)
            guard tail.count == 2, let organization = tail.first, let last = tail.last else {
                unread.append(url)
                continue
            }
            let name = Swift::String(last.hasSuffix(".git") ? last.dropLast(4) : last)
            let candidates = [
                root + "/../../" + organization + "/" + name + "/Package.swift",
                root + "/.build/checkouts/" + name + "/Package.swift",
                root + "/.build/checkouts/" + name.lowercased() + "/Package.swift",
            ]
            guard let found = candidates.first(where: Lint.Rule.Scope.File.isFile) else {
                unread.append(name)
                continue
            }
            paths.append(found)
        }
        return (paths, unread)
    }

    internal func manifestPortable(_ file: Source.File) -> Swift::String {
        file.name.id.split(separator: "\\", omittingEmptySubsequences: false).joined(separator: "/")
    }

    package func manifestSwiftFiles(under folder: File.Directory) -> [(path: Swift::String, text: Swift::String)] {
        Lint.Rule.Scope.File.sources(under: folder).compactMap { Path::Path(checking: $0) }.compactMap { path in
            Lint.Rule.Scope.File.text(at: path.string).map { (path.portable, $0) }
        }
    }

    internal func packageTargetImportEdgeUnreadLine(root: Swift::String, unread: [Swift::String]) -> Swift::String {
        "target import edge: \(root): could not read the manifest of \(unread.joined(separator: ", ")) "
            + "(no sibling checkout, no .build/checkouts); imports of this package are not checked\n"
    }

    // SAFETY: guards the roots whose unread dependencies the run said already, shared by lint checks running in parallel.
    private let packageTargetImportEdgeSaid = Mutex<Swift::Set<Swift::String>>([])

    internal func packageTargetImportEdgeUnsaid(_ root: Swift::String) -> Swift::Bool {
        packageTargetImportEdgeSaid.withLock { $0.insert(root).inserted }
    }

    internal func packageTargetImportEdgeSites(source: borrowing Lint.Source.Parsed) -> [Lint.Rule.Site] {

        let runPath = Swift::String(describing: source.path)
        guard runPath == "Package.swift" || runPath.hasSuffix("/Package.swift") else { return [] }

        let filePath = source.file.name.id
        let root = filePath.hasSuffix("/Package.swift") ? Swift::String(filePath.dropLast("/Package.swift".count)) : ""
        guard !root.isEmpty, Lint.Rule.Scope.File.isDirectory(root) else {
            return packageTargetImportEdgeIndexSites(source: source)
        }

        let manifest = Package.Manifest.Declaration(tree: source.tree)
        let reading = packageTargetImportEdgeDependencyManifests(root: root, manifest: manifest)
        guard reading.unread.isEmpty else {
            if packageTargetImportEdgeUnsaid(root) {
                Console.Output.error(packageTargetImportEdgeUnreadLine(root: root, unread: reading.unread))
            }
            return []
        }

        var dependencyProducts: [Swift::String: Swift::Set<Swift::String>] = [:]
        for text in reading.paths.compactMap(Lint.Rule.Scope.File.text(at:)) {
            for product in Package.Manifest.Declaration(tree: Parser.parse(source: text)).products {
                dependencyProducts[product.name, default: []].formUnion(product.modules)
            }
        }

        var sites: [Lint.Rule.Site] = []

        for target in manifest.targets where target.isCompiled {
            guard let place = target.folder?.portable else { continue }
            var allowed: Swift::Set<Swift::String> = [Package::Package.Module(of: target.name).name]
            for edge in target.edges {
                switch edge.reference {
                case .target(let name): allowed.insert(Package::Package.Module(of: name).name)
                case .product(let name, _): allowed.formUnion(dependencyProducts[name] ?? [Package::Package.Module(of: name).name])
                }
            }

            guard let folder = Path::Path(checking: root + "/" + place) else { continue }
            let skipped = target.uncompiled.map { folder.portable + "/" + $0 }
            var sightings: [Swift::String: (file: Swift::String, line: Swift::Int)] = [:]
            for (path, text) in manifestSwiftFiles(under: File.Directory(folder))
            where !skipped.contains(where: { path == $0 || path.hasPrefix($0 + "/") }) {
                let tree = Parser.parse(source: text)
                let converter = SourceLocationConverter(fileName: path, tree: tree)
                let relative = Swift::String(path.dropFirst(root.count + 1))
                for (module, line) in PackageTargetImportEdgeImportVisitor(tree: tree, converter: converter).imports
                where sightings[module] == nil {
                    sightings[module] = (relative, line)
                }
            }

            for (module, sighting) in sightings.sorted(by: { $0.key < $1.key })
            where packageTargetImportEdgeIsForeign(module, allowed: allowed) {
                sites.append(
                    Lint.Rule.Site(
                        at: target.position,
                        here: packageTargetImportEdgeDetail(
                            relative: sighting.file,
                            line: sighting.line.magnitude,
                            target: target.name,
                            module: module
                        )
                    )
                )
            }
        }
        return sites
    }

    private func packageTargetImportEdgeIsForeign(_ module: Swift::String, allowed: Swift::Set<Swift::String>) -> Swift::Bool {
        !allowed.contains(module) && !packageTargetImportEdgeToolchainModules.contains(module) && !module.hasPrefix("_")
    }

    extension Lint.Rule {
        public static let `agpl license in private repository` =
            Lint.Rule(.`agpl license in private repository`) { _ in nil }

        public static let `agpl license` = Lint.Rule(.`agpl license`) { source in
            guard Manifest.isRoot(path: source.path), source.index.license != .unread else { return nil }
            let start = AbsolutePosition(utf8Offset: 0)
            switch source.index.license {
            case .text(let text) where manifestLicenseNormalized(text).contains(manifestLicenseCanonical):
                return []

            case .text(let text) where manifestLicenseNamesUpstreamHolder(text):
                return []

            case .text:
                return [Lint.Rule.Site(at: start, case: "incomplete terms")]

            case .unread, .absent:
                return [Lint.Rule.Site(at: start, case: "no file")]
            }
        }
    }

    package let manifestLicenseOwnHolders: [Swift::String] = [
        "rule b.v.",
        "coen ten thije boonkkamp",
        "swift institute",
        "the swift institute",
        "free software foundation",
    ]

    internal func manifestLicenseNamesUpstreamHolder(_ text: Swift::String) -> Swift::Bool {
        text.split(separator: "\n").contains { line in
            var rest = Swift::Substring(manifestLicenseNormalized(Swift::String(line)))
            guard rest.hasPrefix("copyright ") else { return false }
            rest = rest.dropFirst("copyright ".count)
            if rest.hasPrefix("(c) ") {
                rest = rest.dropFirst(4)
            } else if rest.hasPrefix("© ") {
                rest = rest.dropFirst(2)
            } else if rest.first?.isNumber != true {
                return false
            }
            let holder = rest.drop { $0.isNumber || $0 == "-" || $0 == "," || $0 == " " }
            guard holder.first?.isLetter == true else { return false }
            return !manifestLicenseOwnHolders.contains { holder.hasPrefix($0) }
        }
    }

    internal func manifestLicenseNormalized(_ text: Swift::String) -> Swift::String {
        var result = ""
        var pendingSpace = false
        for character in text.lowercased() {
            if character.isWhitespace || character == "*" || character == "_" || character == "#" {
                pendingSpace = !result.isEmpty
            } else {
                if pendingSpace { result.append(" ") }
                pendingSpace = false
                result.append(character)
            }
        }
        return result
    }

    package let manifestLicenseCanonical: Swift::String = manifestLicenseNormalized(agpl)

    extension Lint.Rule {
        public static let `canonical settings tail` = `canonical settings tail`(fork: false)

        public static let `canonical settings tail in fork` = `canonical settings tail`(fork: true)

        internal static func `canonical settings tail`(fork: Swift::Bool) -> Lint.Rule {
            let definition = Lint.Definition.`canonical settings tail`(fork: fork)
            return Lint.Rule(
                definition,
                repair: { source in
                    guard isPackageManifest(source) else { return .unchanged }
                    let text = source.tree.description
                    let tail = manifestSplitAtSettingsTail(text)?.tail
                    let own = fork ? tail.flatMap { manifestSettingsLoops($0)?.own } : tail
                    return
                        if manifestCanonicalSettingsTailHolds(tail, fork: fork)
                    {
                        .unchanged
                    } else if let tail, tail.contains(".treatWarning(") {
                        .refused(.ambiguousRepair("the tail keeps a diagnostic a warning, which a rewrite can drop"))
                    } else if let own, let dropped = manifestCanonicalSettingsTailDropped(own) {
                        .refused(.ambiguousRepair("the tail holds \(dropped), which the canonical tail drops; it can change what the package's code is"))
                    } else if let contents = fork ? manifestCanonicalSettingsTailForkRewrite(text) : manifestCanonicalSettingsTailRewrite(text) {
                        .edits([.rewrite(path: source.path, contents: contents)])
                    } else {
                        .refused(.ambiguousRepair("code follows the settings loop, or the loop is unbalanced"))
                    }
                },
                observe: { source, severity in
                    guard isPackageManifest(source) else {
                        return Lint.Rule.Observation(
                            findings: [],
                            coverage: .measured,
                            applicability: .inapplicable
                        )
                    }
                    let split = manifestSplitAtSettingsTail(source.tree.description)
                    guard !manifestCanonicalSettingsTailHolds(split?.tail, fork: fork) else {
                        return Lint.Rule.Observation(findings: [], coverage: .measured)
                    }
                    let lines = split?.before.split(separator: "\n", omittingEmptySubsequences: false).count
                    let found = split == nil ? "missing" : "drifted"
                    return Lint.Rule.Observation(
                        findings: [
                            Diagnostic.Record(
                                location: Source.Location(
                                    fileID: source.file.name.id,
                                    filePath: source.file.name.path,
                                    line: lines.map { Text.Line.Number($0.magnitude) } ?? 1,
                                    column: 1
                                ),
                                severity: severity,
                                identifier: "canonical settings tail",
                                message: definition.rule.message(case: found)
                            )
                        ],
                        coverage: .measured
                    )
                }
            )
        }
    }

    @usableFromInline
    internal let manifestCanonicalSettingsTailHead: Swift::String = "for target in package.targets"

    internal let manifestCanonicalSettingsTail: Swift::String = canonicalSettingsTailText

    internal func manifestCanonicalSettingsTailNormalized(_ text: Swift::String) -> Swift::String {
        text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    internal func manifestSplitAtSettingsTail(_ text: Swift::String) -> (before: Swift::String, tail: Swift::String)? {
        let parts = text.split(separator: manifestCanonicalSettingsTailHead, maxSplits: 1, omittingEmptySubsequences: false)
        guard parts.count > 1, let before = parts.first, let after = parts.last else { return nil }
        return (Swift::String(before), manifestCanonicalSettingsTailHead + after)
    }

    internal func manifestTrimmingEnd(_ text: Swift::String) -> Swift::String {
        Swift::String(text.reversed().drop(while: \.isWhitespace).reversed())
    }

    internal func manifestAppendingSettingsTail(_ tail: Swift::String, to text: Swift::String) -> Swift::String {
        manifestTrimmingEnd(text) + "\n\n" + tail
    }

    internal func manifestCanonicalSettingsTailRewrite(_ text: Swift::String) -> Swift::String? {
        guard let (before, tail) = manifestSplitAtSettingsTail(text) else {
            return manifestAppendingSettingsTail(manifestCanonicalSettingsTail, to: text)
        }
        guard let loop = Manifest.Loop(tail[...]), loop.rest.allSatisfy(\.isWhitespace) else { return nil }
        return before + manifestCanonicalSettingsTail
    }

    internal func manifestCanonicalSettingsTailDropped(_ tail: Swift::String) -> Swift::String? {
        let canonical = manifestCanonicalSettingsTailNormalized(manifestCanonicalSettingsTail)
        let harmless = [".enableUpcomingFeature(", ".strictMemorySafety(", ".treatAllWarnings("]
        for line in tail.split(separator: "\n", omittingEmptySubsequences: false).dropFirst() {
            let line = line.drop(while: \.isWhitespace)
            guard line.hasPrefix("."), !harmless.contains(where: { line.hasPrefix($0) }) else { continue }
            let setting = Swift::String(line.reversed().drop { $0 == "," || $0.isWhitespace }.reversed())
            guard !canonical.contains(manifestCanonicalSettingsTailNormalized(setting)) else { continue }
            return "`\(setting)`"
        }
        return nil
    }

    extension Lint.Rule {
        public static let `target kind` = Lint.Rule(.`target kind`, suppression: .next) { source, severity in
            let root = Lint.Rule.Scope.File.root(of: source)
            return Lint.Rule.observation(manifest: source, severity: severity, definition: .`target kind`) { graph in
                guard graph.primaryProduct != nil, !graph.dependencies.contains(where: { $0.path == ".." }) else {
                    return nil
                }
                return manifestTargetKindSites(graph) { target in
                    guard let root, let folder = target.folder?.portable else { return false }
                    return Lint.Rule.Scope.File.isDirectory(root + "/" + folder + "/include")
                }
            }
        }
    }

    internal func manifestTargetKindSites(
        _ graph: Package.Manifest.Declaration,
        headers: (Package.Manifest.Declaration.Target) -> Swift::Bool
    ) -> [Lint.Rule.Site] {
        var sites: [Lint.Rule.Site] = []
        for target in graph.targets where target.kind != .test && (target.c || (target.kind == .regular && headers(target))) {
            guard !target.name.hasSuffix(" Shims") else { continue }
            sites.append(
                Lint.Rule.Site(
                    at: target.position,
                    here: "`\(target.name)` is a C target; name it `… Shims` and keep logic "
                        + "out of it, or move the C code into a package of its own."
                )
            )
        }
        for product in graph.products where product.dynamic {
            sites.append(
                Lint.Rule.Site(
                    at: product.position,
                    case: "dynamic library",
                    ["name": product.name]
                )
            )
        }
        for product in graph.executables where !manifestIsOwnCommand(product, in: graph) {
            sites.append(
                Lint.Rule.Site(
                    at: product.position,
                    case: "executable product",
                    ["name": product.name]
                )
            )
        }
        return sites
    }

    internal func manifestIsOwnCommand(_ product: Package.Manifest.Declaration.Product, in graph: Package.Manifest.Declaration) -> Swift::Bool {
        let targets = product.targets.compactMap { graph.target(named: $0) }
        guard !targets.isEmpty, targets.count == product.targets.count,
            targets.allSatisfy({ target in
                target.kind == .executable && !manifestIsFixture(target.name) && target.edges.contains(where: \.gated)
            })
        else { return false }
        let library = manifestReached(from: graph.products.flatMap(\.targets), in: graph)
        let shared = Swift::Set(
            library.compactMap(graph.target(named:)).flatMap(\.edges).compactMap(manifestPackage)
        )
        return manifestReached(from: product.targets, in: graph).subtracting(library).compactMap(graph.target(named:))
            .flatMap(\.edges).allSatisfy { edge in
                edge.gated || manifestPackage(edge).map(shared.contains) ?? true
            }
    }

    internal func manifestIsFixture(_ name: Swift::String) -> Swift::Bool {
        ["Fixture", "Fixtures"].contains { name == $0 || name.hasSuffix(" " + $0) }
    }

    private func manifestPackage(_ edge: Package.Manifest.Declaration.Edge) -> Swift::String? {
        guard case .product(_, let package) = edge.reference else { return nil }
        return package.lowercased()
    }

    private func manifestReached(from targets: [Swift::String], in graph: Package.Manifest.Declaration) -> Swift::Set<Swift::String> {
        var seen: Swift::Set<Swift::String> = []
        var stack = targets
        while let name = stack.popLast() {
            guard seen.insert(name).inserted else { continue }
            stack += [graph.target(named: name)].compactMap(\.self).flatMap(\.edges).compactMap { edge in
                if case .target(let next) = edge.reference { next } else { nil }
            }
        }
        return seen
    }

    extension Lint.Rule {
        public static let `test support dependency` = Lint.Rule(.`test support dependency`) { source, severity in
            let root = manifestPackageRoot(source)
            return Lint.Rule.observation(manifest: source, severity: severity, definition: .`test support dependency`) {
                manifestTestSupportDependencySites($0, root: root)
            }
        }
    }

    internal func manifestIsTestSupport(_ name: Swift::String) -> Swift::Bool {
        name == "Test Support" || name.hasSuffix(" Test Support")
    }

    package func manifestIsEmbeddedTests(_ target: Package.Manifest.Declaration.Target) -> Swift::Bool {
        target.kind == .executable && (target.name == "Embedded Tests" || target.name.hasSuffix(" Embedded Tests"))
    }

    internal func manifestCheckout(of dependency: Package.Manifest.Declaration.Dependency, root: Swift::String) -> Swift::String? {
        let checkouts =
            dependency.path.map { [root + "/" + $0.portable] }
            ?? [root + "/../" + dependency.identity, root + "/.build/checkouts/" + dependency.identity]
        return checkouts.first { Lint.Rule.Scope.File.isFile($0 + "/Package.swift") }
    }

    internal func manifestTestSupportDependencySites(
        _ graph: Package.Manifest.Declaration,
        root: Swift::String?
    ) -> [Lint.Rule.Site] {
        var sites: [Lint.Rule.Site] = []
        for target in graph.targets where target.kind != .test && !manifestIsEmbeddedTests(target) {
            let support = manifestIsTestSupport(target.name)
            for edge in target.edges {
                switch edge.reference {
                case .target(let name):
                    guard !support, manifestIsTestSupport(name) else { continue }
                    sites.append(
                        Lint.Rule.Site(
                            at: edge.position,
                            here: "`\(target.name)` is not a test target and depends on `\(name)`; move what it needs "
                                + "into a library target, or the dependency into a test target."
                        )
                    )

                case .product(let name, let package):
                    if support, !manifestIsTestSupport(name) {
                        guard let root, let offered = graph.support(giving: .init(_unchecked: name), of: package, root: root)
                        else { continue }
                        sites.append(
                            Lint.Rule.Site(
                                at: edge.position,
                                here: "`\(target.name)` depends on `\(name)` of `\(package)`, which is not a Test "
                                    + "Support product; take `\(offered)` of `\(package)`, which gives its module."
                            )
                        )
                    } else if !support, manifestIsTestSupport(name) {
                        sites.append(
                            Lint.Rule.Site(
                                at: edge.position,
                                here: "`\(target.name)` is not a test target and depends on `\(name)` of `\(package)`; "
                                    + "shipped code that links Test Support ships invented data."
                            )
                        )
                    }
                }
            }
        }
        return sites
    }

    extension Lint.Rule {
        public static let `unnamed product trait` = Lint.Rule(.`unnamed product trait`) { source, severity in
            let root = manifestPackageRoot(source)
            return Lint.Rule.observation(manifest: source, severity: severity, definition: .`unnamed product trait`) { graph in
                guard let root else { return [] }
                return manifestUnnamedProductTraitSites(graph, root: root)
            }
        }
    }

    internal func manifestTargetTraitGate(
        of target: Package.Manifest.Declaration.Target,
        in graph: Package.Manifest.Declaration,
        checkout: Swift::String
    ) -> Swift::Set<Swift::String> {
        let gates = target.swiftFiles(in: checkout).map { Package.Trait.Gate(source: $0.text) }
        return Package.Trait.Gate.traits(of: gates, declared: Swift::Set(graph.traits))
    }

    internal func manifestUnnamedProductTraitSites(
        _ graph: Package.Manifest.Declaration,
        root: Swift::String
    ) -> [Lint.Rule.Site] {
        var sites: [Lint.Rule.Site] = []
        for dependency in graph.dependencies {
            guard let checkout = manifestCheckout(of: dependency, root: root),
                let upstream = ManifestPackageSources.graph(root: checkout)
            else { continue }
            var judged: Swift::Set<Swift::String> = []
            let products = Swift::Dictionary(grouping: upstream.products, by: \.name)
            for target in graph.targets {
                for edge in target.edges {
                    guard case .product(let product, let package) = edge.reference,
                        dependency.names.contains(package.lowercased()),
                        judged.insert(product).inserted,
                        let declared = products[product]?.first
                    else { continue }
                    for owner in declared.targets.compactMap(upstream.target(named:)) {
                        let gate = manifestTargetTraitGate(of: owner, in: upstream, checkout: checkout)
                        let requirement = Manifest.Traits.Requirement(product: .init(_unchecked: product), target: owner.name, traits: gate, isNamed: false)
                        guard !gate.isEmpty, !requirement.isMet(by: dependency.requested) else { continue }
                        let traits = requirement.traits.sorted().map { "`\($0)`" }.joined(separator: " or ")
                        sites.append(
                            Lint.Rule.Site(
                                at: edge.position,
                                here: "`\(target.name)` takes `\(product)` of "
                                    + "`\(dependency.identity)`, whose target `\(owner.name)` is behind the trait \(traits), and "
                                    + "the declaration of `\(dependency.identity)` does not name it: without the trait "
                                    + "the module is empty, and its names are not found."
                            )
                        )
                        break
                    }
                }
            }
        }
        return sites
    }

    extension Lint.Rule {
        public static let `unused package dependency` = Lint.Rule(.`unused package dependency`) { source, severity in
            let nested = !Manifest.isRoot(source)
            return Lint.Rule.observation(manifest: source, severity: severity, definition: .`unused package dependency`) {
                nested ? nil : manifestUnusedPackageDependencySites($0)
            }
        }
    }

    internal func manifestUnusedPackageDependencySites(
        _ graph: Package.Manifest.Declaration
    ) -> [Lint.Rule.Site] {
        var used = graph.pluginPackages
        for target in graph.targets {
            for edge in target.edges {
                if case .product(_, let package) = edge.reference { used.insert(package.lowercased()) }
            }
        }
        return graph.dependencies.filter { used.isDisjoint(with: $0.names) }.map { dependency in
            Lint.Rule.Site(
                at: dependency.position,
                case: dependency.traits ? "unused with traits" : "unused",
                ["dependency": dependency.identity]
            )
        }
    }

    package func manifestPackageRoot(_ source: borrowing Lint.Source.Parsed) -> Swift::String? {
        if let root = Lint.Rule.Scope.File.root(of: source) { return root }
        let file = manifestPortable(source.file)
        let relative = ManifestPackageSources.relative(source)
        guard !relative.isEmpty, file == "./" + relative else { return nil }
        return "."
    }

    extension Lint.Rule {
        public static let `package name affix` = Lint.Rule(.`package name affix`) { source, severity in
            Lint.Rule.observation(manifest: source, severity: severity, definition: .`package name affix`) { graph in
                guard let name = graph.name, let position = graph.position,
                    name.lowercased().hasPrefix("swift-") || name.lowercased().hasSuffix("-standard")
                else { return [] }
                return [Lint.Rule.Site(at: position, here: "Rename `\(name)` to its concept.")]
            }
        }
    }

    extension Lint.Rule {
        public static let `package readme` = Lint.Rule(.`package readme`) { source in
            packageReadmeSites(source, folders: [""] + packageReadmeLeaves(source))
        }

        public static let `package readme beside the sweep` = Lint.Rule(.`package readme beside the sweep`) { source in
            packageReadmeSites(source, folders: packageReadmeLeaves(source))
        }
    }

    private func packageReadmeLeaves(_ source: borrowing Lint.Source.Parsed) -> [Swift::String] {
        source.index.packages.filter { !$0.split(separator: "/").contains("Tests") }.sorted()
    }

    private func packageReadmeSites(_ source: borrowing Lint.Source.Parsed, folders: [Swift::String]) -> [Lint.Rule.Site] {
        folders.filter { !source.index.documents.contains($0.isEmpty ? "README.md" : $0 + "/README.md") }.map { folder in
            Lint.Rule.Site(
                at: AbsolutePosition(utf8Offset: 0),
                here: (folder.isEmpty ? "The repository's root" : "The leaf `\(folder)`") + " has none; add one."
            )
        }
    }

    internal func packageTargetImportEdgeDetail(
        relative: Swift::String,
        line: Swift::UInt,
        target: Swift::String,
        module: Swift::String
    ) -> Swift::String {
        "Here: \(relative):\(line): target '\(target)' imports '\(module)'."
    }

    internal func packageTargetImportEdgeIndexSites(source: borrowing Lint.Source.Parsed) -> [Lint.Rule.Site] {
        let manifest = Package.Manifest.Declaration(tree: source.tree)
        guard manifest.dependencies.isEmpty else { return [] }
        var sites: [Lint.Rule.Site] = []
        for target in manifest.targets where target.isCompiled {
            guard let base = target.folder.map({ $0.portable + "/" }) else { continue }
            var allowed: Swift::Set<Swift::String> = [Package::Package.Module(of: target.name).name]
            for edge in target.edges {
                switch edge.reference {
                case .target(let name), .product(let name, _):
                    allowed.insert(Package::Package.Module(of: name).name)
                }
            }
            let skipped = target.uncompiled.map { base + $0 }
            for files in source.index.imports.sorted(by: { $0.key.portable < $1.key.portable })
            where files.key.portable.hasPrefix(base)
                && !skipped.contains(where: { files.key.portable == $0 || files.key.portable.hasPrefix($0 + "/") })
            {
                for site in files.value where packageTargetImportEdgeIsForeign(site.module, allowed: allowed) {
                    sites.append(
                        Lint.Rule.Site(
                            at: target.position,
                            here: packageTargetImportEdgeDetail(
                                relative: files.key.portable,
                                line: site.line.underlying,
                                target: target.name,
                                module: site.module
                            )
                        )
                    )
                }
            }
        }
        return sites
    }

    extension Lint.Rule {
        public static let `package cycle` = Lint.Rule(.`package cycle`) { source, severity in
            let root = Lint.Rule.Scope.File.root(of: source)
            return Lint.Rule.observation(manifest: source, severity: severity, definition: .`package cycle`) { graph in
                guard Manifest.isRoot(path: source.path), let name = graph.name?.lowercased() else {
                    return nil
                }
                let identity = root.flatMap { $0.split(separator: "/").last.map { Swift::String($0).lowercased() } }
                let own = Swift::Set([name, identity].compactMap(\.self))
                return graph.dependencies.compactMap { dependency in
                    let back: Swift::Bool
                    if own.contains(dependency.identity) {
                        back = true
                    } else if let root {
                        let places = [root + "/.build/checkouts/", root + "/../"]
                        let other = places.lazy.compactMap { ManifestPackageSources.graph(root: $0 + dependency.identity) }.first
                        back = other?.dependencies.contains { !own.isDisjoint(with: $0.names) } ?? false
                    } else {
                        back = false
                    }
                    guard back else { return nil }
                    return Lint.Rule.Site(
                        at: dependency.position,
                        here: "`\(name)` depends on `\(dependency.identity)`, which depends on `\(name)`; one "
                            + "package holds the glue, or the shared part moves down into a third."
                    )
                }
            }
        }
    }

    extension Lint.Rule {
        public static let `standard name` = Lint.Rule(.`standard name`) { source, severity in
            let orphan = source.place.repository?.orphan
            return Lint.Rule.observation(manifest: source, severity: severity, definition: .`standard name`) { graph in
                guard Manifest.isRoot(path: source.path), let name = graph.name,
                    let position = graph.position
                else { return nil }
                let lowercase = name.allSatisfy { $0.isASCII && ($0.isLowercase || $0.isNumber) || $0 == "-" }
                let spelled = standardNameSpelled(name)
                var sites: [Lint.Rule.Site] = []
                if !lowercase || !standardNameHasPrimary(graph, named: name) {
                    sites.append(
                        Lint.Rule.Site(at: position, case: "no standard target", ["name": name, "spelled": spelled.uppercased()])
                    )
                }
                if let orphan {
                    sites.append(
                        Lint.Rule.Site(
                            at: position,
                            case: "number without a family",
                            ["name": name, "number": orphan.number, "family": orphan.family]
                        )
                    )
                }
                return sites
            }
        }
    }

    private func standardNameSpelled(_ name: Swift::String) -> Swift::String {
        ManifestVendor(Package.Name(_unchecked: name))?.claim.joined(separator: " ")
            ?? Swift::String((Fleet.Repository.Name.namespace(name) ?? name).map { $0 == "-" ? " " : $0 })
    }

    private func standardNameHasPrimary(_ graph: Package.Manifest.Declaration, named name: Swift::String) -> Swift::Bool {
        let spelled = standardNameSpelled(name).split(separator: " ", omittingEmptySubsequences: false)
        return graph.targets.contains { target in
            target.kind == .regular
                && standardNameMatches(
                    target.name.lowercased().split(omittingEmptySubsequences: false) { $0 == " " || $0 == "-" },
                    spelled: spelled
                )
        }
    }

    private func standardNameMatches(_ words: [Swift::Substring], spelled: [Swift::Substring]) -> Swift::Bool {
        var rest = words[...]
        for word in spelled {
            guard var written = rest.popFirst().map({ Swift::String($0) }) else { return false }
            while written != word, word.allSatisfy(\.isLetter), word.hasPrefix(written), let next = rest.popFirst() {
                written += next
            }
            guard written == word else { return false }
        }
        return rest.isEmpty
    }

    extension Lint.Rule {
        public static let `ui test target` = Lint.Rule(.`ui test target`) { source, severity in
            Lint.Rule.observation(manifest: source, severity: severity, definition: .`ui test target`) { graph in
                graph.targets.filter { $0.kind == .test && ($0.name == "UI Tests" || $0.name.hasSuffix(" UI Tests")) }
                    .map { target in
                        Lint.Rule.Site(at: target.position, here: "Fold `\(target.name)` into the feature's tests.")
                    }
            }
        }
    }

    extension Lint.Rule {
        public static let `file kind` = Lint.Rule(.`file kind`) { source in
            let files =
                Lint.Rule.Scope.File.root(of: source).map { fileKindFiles(under: $0, relative: "") }
                ?? source.index.documents.sorted()
            let servers = fileKindServers(source)
            return files.compactMap { file -> Lint.Rule.Site? in
                guard !servers.contains(file), let path = Path::Path(checking: file), let kind = fileKindForbidden(path) else { return nil }
                return Lint.Rule.Site(
                    at: AbsolutePosition(utf8Offset: 0),
                    here: "`\(file)` is \(kind); write it in Swift, or move it into a `… Shims` target."
                )
            }
        }
    }

    private let fileKindScripts: Swift::Set<Swift::String> = ["sh", "bash", "zsh", "py", "jq", "rb", "pl", "js", "mjs", "ts"]
    private let fileKindC: Swift::Set<Swift::String> = ["c", "h", "cc", "cpp", "hpp", "m", "mm"]

    private func fileKindServers(_ source: borrowing Lint.Source.Parsed) -> Swift::Set<Swift::String> {
        var scripts: Swift::Set<Swift::String> = []
        for folder in source.index.packages where folder.split(separator: "/").last?.hasSuffix("-server") == true {
            scripts.insert(folder + "/release.sh")
        }
        if let name = Package.Manifest.Declaration(tree: source.tree).name, name.hasSuffix("-server") || name.hasSuffix("-host") {
            scripts.insert("release.sh")
        }
        return scripts
    }

    private func fileKindForbidden(_ path: Path::Path) -> Swift::String? {
        let components = path.portable.split(separator: "/").map(Swift::String.init)
        guard let name = components.last else { return nil }
        if components.contains(where: { $0.hasPrefix(".") }) || fileKindFixture(components) { return nil }
        if name == "Makefile" || name == "GNUmakefile" { return "a Makefile" }
        guard let dot = name.lastIndex(of: "."), dot != name.startIndex else { return nil }
        let suffix = Swift::String(name[name.index(after: dot)...]).lowercased()
        if fileKindScripts.contains(suffix) { return "a script" }
        if fileKindC.contains(suffix), !components.dropLast().contains(where: { $0.hasSuffix("Shims") }),
            !components.contains("Tests")
        {
            return "C outside a `… Shims` target"
        }
        return nil
    }

    private func fileKindFixture(_ components: [Swift::String]) -> Swift::Bool {
        guard let tests = components.firstIndex(of: "Tests") else { return false }
        return components[components.index(after: tests)...].dropLast().contains { $0 == "Fixtures" || $0 == "fixtures" }
    }

    private func fileKindFiles(under root: Swift::String, relative: Swift::String) -> [Swift::String] {
        guard let folder = Path::Path(checking: relative.isEmpty ? root : root + "/" + relative) else { return [] }
        var files: [Swift::String] = []
        for name in Lint.Rule.Scope.File.entries(in: File.Directory(folder)) {
            let path = relative.isEmpty ? name : relative + "/" + name
            if Lint.Rule.Scope.File.isDirectory(root + "/" + path) {
                guard !Lint.Rule.Scope.File.skipped.contains(name), !name.hasPrefix(".") else { continue }
                files += fileKindFiles(under: root, relative: path)
            } else {
                files.append(path)
            }
        }
        return files
    }

    extension Lint.Rule {
        public static let `nested library package` = Lint.Rule(.`nested library package`) { source in
            let nested = source.index.packages.filter { !$0.split(separator: "/").contains("Tests") }.sorted()
            return nested.map { folder in
                Lint.Rule.Site(
                    at: AbsolutePosition(utf8Offset: 0),
                    here: "`\(folder)/Package.swift` is a second package; fold its targets into the library, move it under "
                        + "`Tests` as a fixture, or give it a repository of its own."
                )
            }
        }
    }

    extension Lint.Rule {
        public static let `repository name` = repositoryNameRule()

        public static let `repository name of a standards package` = repositoryNameRule(standards: true)

        public static let `repository name of a product` = repositoryNameRule(product: true)

        public static let `repository name of a fork` = `repository name of a fork`(original: nil)

        package static func `repository name of a fork`(original: Fleet.Repository.Slug?) -> Lint.Rule {
            let definition = Lint.Definition.`repository name of a fork`
            return Lint.Rule(
                definition,
                observe: { source, severity in
                    let held = source.place.repository?.name
                    let license: Swift::String? = if case .text(let text) = source.index.license { text } else { nil }
                    return Lint.Rule.observation(manifest: source, severity: severity, definition: definition) { graph in
                        guard Manifest.isRoot(path: source.path), let position = graph.position, let name = held else { return nil }
                        let stated = original.flatMap { original in
                            [original.name, "\(original.owner)-\(original.name)"].contains { $0.lowercased() == name.lowercased() }
                                ? original : nil
                        }
                        guard let owner = carriedOwner(of: name, original: stated, license: license) else { return [] }
                        let plain = Swift::String(name.dropFirst(owner.count + 1))
                        return [Lint.Rule.Site(at: position, case: "owner", ["name": name, "owner": owner, "plain": plain])]
                    }
                }
            )
        }
    }

    private func carriedOwner(of name: Swift::String, original: Fleet.Repository.Slug?, license: Swift::String?) -> Swift::String? {
        let owner: Swift::String
        if let original {
            let spdx = license.map(Fleet.Repository.Slug.isBSD3) == true ? "BSD-3-Clause" : nil
            guard original.fork(licensed: spdx, in: Fleet.Instance.rule.forks).name == original.name else { return nil }
            owner = original.owner
        } else {
            owner = "apple"
        }
        let prefix = "\(owner)-".lowercased()
        return name.lowercased().hasPrefix(prefix) && name.count > prefix.count ? Swift::String(name.prefix(owner.count)) : nil
    }

    private func repositoryNameRule(standards: Swift::Bool = false, product: Swift::Bool = false) -> Lint.Rule {
        let definition = Lint.Definition.`repository name`(standards: standards, product: product)
        return Lint.Rule(
            definition,
            observe: { source, severity in
                let held = source.place.repository?.name
                return Lint.Rule.observation(manifest: source, severity: severity, definition: definition) { graph in
                    guard Manifest.isRoot(path: source.path), let name = graph.name,
                        let position = graph.position, !name.contains(".")
                    else { return nil }
                    let words = name.lowercased().split(separator: "-").map(Swift::String.init)
                    var sites: [Lint.Rule.Site] = []
                    let own =
                        product || Fleet.Repository.Name.publications.contains(name)
                        || standards && (words.count == 1 || standardNameHasPrimary(graph, named: name))
                    if !own, let last = Fleet.Repository.Name.plural(name) {
                        sites.append(Lint.Rule.Site(at: position, case: "plural", ["name": name, "word": last]))
                    }
                    if let alone = [held, name].compactMap(\.self).first(where: Fleet.Publisher.isAlone) {
                        sites.append(Lint.Rule.Site(at: position, case: "publisher", ["name": alone]))
                    }
                    if let language = Fleet.Repository.Name.language(name) {
                        sites.append(Lint.Rule.Site(at: position, case: "language", ["name": name, "language": language]))
                    }
                    return sites
                }
            }
        )
    }
#endif
