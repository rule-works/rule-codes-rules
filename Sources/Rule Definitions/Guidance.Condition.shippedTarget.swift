#if Command
    public import Lint_Place

    extension Guidance.Condition<Lint.Place> {
        public static var shippedTarget: Self {
            .holds(Guidance.Fact("in a target under Sources/", test: Predicate { isInSources($0, below: ["Sources", "Tests"]) }))
        }

        public static var hostOrSourceTarget: Self {
            .holds(
                Guidance.Fact(
                    "under Hosts/ or in a target under Sources/",
                    test: Predicate { components(of: $0).dropLast().contains("Hosts") || isInSources($0, below: ["Sources"]) }
                )
            )
        }

        public static var manifestFile: Self {
            .holds(
                Guidance.Fact(
                    "in a file named as a package manifest",
                    test: Predicate { place in
                        guard let name = components(of: place).last else { return false }
                        return name == "Package.swift" || (name.hasPrefix("Package@swift-") && name.hasSuffix(".swift"))
                    }
                )
            )
        }

        public static var projectOrRootManifest: Self {
            .holds(
                Guidance.Fact(
                    "in an Xcode project file or the root Package.swift",
                    test: Predicate { $0.path.portable.hasSuffix(".pbxproj") || components(of: $0) == ["Package.swift"] }
                )
            )
        }

        fileprivate static func components(of place: Lint.Place) -> [Swift::Substring] {
            place.path.portable.split(separator: "/").filter { $0 != "." }
        }

        fileprivate static func isInSources(_ place: Lint.Place, below anchors: Swift::Set<Swift::Substring>) -> Swift::Bool {
            let anchored = components(of: place).drop { !anchors.contains($0) }
            return anchored.first == "Sources" && anchored.count > 2
        }
    }
#endif
