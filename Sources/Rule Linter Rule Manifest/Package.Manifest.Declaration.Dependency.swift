#if Command
    package import Package_Manager_Syntax

    extension Package.Manifest.Declaration.Dependency {
        internal var names: [Swift::String] { [identity, name].compactMap(\.self) }

        package var owner: Swift::String? { location.flatMap(manifestForeignPackageOwner) }
    }
#endif
