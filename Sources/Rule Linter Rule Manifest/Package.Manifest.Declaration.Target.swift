#if Command
    internal import File_System
    internal import Path
    internal import Package_Manager_Syntax

    extension Package.Manifest.Declaration.Target {
        package var isShipped: Swift::Bool { [.regular, .executable, .macro].contains(kind) }

        internal var isCompiled: Swift::Bool { isShipped || kind == .test }

        internal var uncompiled: [Swift::String] {
            (excluded + copied).map { $0.split(separator: "/").joined(separator: "/") }
        }

        internal func swiftFiles(in checkout: Swift::String) -> [(path: Swift::String, text: Swift::String)] {
            guard let folder = folder.flatMap({ Path::Path(checking: checkout + "/" + $0.portable) }) else { return [] }
            return manifestSwiftFiles(under: File.Directory(folder))
        }
    }
#endif
