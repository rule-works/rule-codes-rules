#if Command
    internal import File_System
    internal import Package_Manager_Syntax

    extension Package.Manifest.Declaration.Target {
        package var isShipped: Swift::Bool { [.regular, .executable, .macro].contains(kind) }

        internal var isCompiled: Swift::Bool { isShipped || kind == .test }

        internal var uncompiled: [Swift::String] {
            (excluded + copied).map { $0.split(separator: "/").joined(separator: "/") }
        }

        internal func swiftFiles(in checkout: Swift::String) -> [(path: Swift::String, text: Swift::String)] {
            guard let folder = folder?.portable else { return [] }
            return manifestSwiftFiles(under: checkout + "/" + folder)
        }
    }
#endif
