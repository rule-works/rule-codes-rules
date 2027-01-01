#if Command
    public import Lint_Place

    extension Guidance.Condition<Lint.Place> {
        public static var manifest: Self {
            .holds(Guidance.Fact("in a package manifest", test: Predicate { isManifest($0) }))
        }

        public static var atPackageRoot: Self {
            .holds(Guidance.Fact("at the root of the package", test: Predicate { components(of: $0).count <= 1 }))
        }

        public static var rootManifest: Self {
            .holds(Guidance.Fact("in the root Package.swift", test: Predicate { components(of: $0) == ["Package.swift"] }))
        }

        fileprivate static func components(of place: Lint.Place) -> [Swift::Substring] {
            place.path.portable.split(separator: "/").filter { $0 != "." }
        }

        fileprivate static func isManifest(_ place: Lint.Place) -> Swift::Bool {
            let parts = place.path.portable.split(separator: "/", omittingEmptySubsequences: true)
            guard let filename = parts.last, !parts.dropLast().contains(where: { $0 == "Sources" || $0 == "Plugins" }) else {
                return false
            }
            return filename == "Package.swift" || (filename.hasPrefix("Package@swift-") && filename.hasSuffix(".swift"))
        }
    }
#endif
