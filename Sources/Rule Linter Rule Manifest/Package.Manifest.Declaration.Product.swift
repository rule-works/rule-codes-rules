#if Command
    internal import Package
    internal import Package_Manager_Syntax

    extension Package.Manifest.Declaration.Product {
        internal var modules: Swift::Set<Swift::String> { Swift::Set(targets.map { Package::Package.Module(of: $0).name }) }
    }
#endif
