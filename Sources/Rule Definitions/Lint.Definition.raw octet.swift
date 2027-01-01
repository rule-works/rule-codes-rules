#if Command
    public import Lint_Place
    internal import Rule

    extension Lint.Definition {
        public static var `raw octet`: Self {
            Self(
                Rule(
                    "raw octet",
                    statement: "an octet in a collection is a `Byte`, never a `UInt8`.",
                    reason: nil,
                    basis: .judgement("K4"),
                    fix: nil,
                    cases: [
                        .init(
                            "collection of UInt8",
                            "`‹form›` holds `UInt8`, a number that is calculated with. Fix: write `‹byte›` for data and for encoded text, "
                                + "`ASCII.Code` for characters, and for a list of numbers a type for that number."
                        )
                    ],
                    check: .detector(
                        sees: "`UInt8`, or `UTF8.CodeUnit`, as the element of a collection in a declaration at every access level: "
                            + "parameters, results, properties, enum cases, extended types, constraints, and an alias or associated type named "
                            + "`Element`; local variables and expressions are passed over, as is a single `UInt8`, for no tool can tell an octet "
                            + "from a small number there; so are a declaration that overrides, one that a C symbol or a requirement of the "
                            + "standard library fixes, the package that "
                            + "declares `Byte`, the packages it depends on, and in a fork a declaration the upstream has unchanged",
                        repair: .cheap
                    )
                ),
                applies: .not(.tests),
                examples: [
                    .breach(
                        "parameter, result and property",
                        at: "Sources/Ledger/Entry.swift",
                        count: 3,
                        "public struct Entry {\n    private let salt: [UInt8]\n    func sealed(_ key: ArraySlice<UInt8>) -> [UInt8]? { nil }\n}"
                    ),
                    .breach(
                        "sets, spans, buffers and streams",
                        at: "Sources/Ledger/Entry.swift",
                        count: 6,
                        "struct Entry {\n    let marks: Set<UInt8>\n    let block: [16 of UInt8]\n    let words: InlineArray<4, Swift.UInt8>\n"
                            + "    func read(_ span: Span<UInt8>, _ buffer: UnsafeBufferPointer<UInt8>) -> AsyncStream<UInt8> { fatalError() }\n}"
                    ),
                    .breach(
                        "opaque, existential and constrained",
                        at: "Sources/Ledger/Read.swift",
                        count: 4,
                        "func read(_ bytes: some Sequence<UInt8>, _ rest: any Collection<UInt8>) {}\n"
                            + "func write<C: Collection>(_ bytes: C) where C.Element == UInt8 {}\n"
                            + "extension Array where Element == UInt8 {}"
                    ),
                    .breach(
                        "aliases, associated types and cases",
                        at: "Sources/Ledger/Form.swift",
                        count: 4,
                        "typealias Octets = [UInt8]\nprotocol Form { associatedtype Element = UInt8 }\nenum Part { case raw([UInt8]) }\n"
                            + "extension Form { typealias Element = UInt8 }"
                    ),
                    .breach(
                        "encoded text",
                        at: "Sources/Ledger/Text.swift",
                        "struct Text { let units: [UTF8.CodeUnit] }"
                    ),
                    .passes(
                        "byte, character and number",
                        at: "Sources/Ledger/Entry.swift",
                        "struct Entry {\n    let salt: [Byte]\n    let alphabet: [ASCII.Code]\n    let lengths: Huffman.Lengths\n}"
                    ),
                    .passes(
                        "a single number",
                        at: "Sources/Ledger/Entry.swift",
                        "struct Entry {\n    let depth: UInt8\n    let weights: [UInt8: String]\n    let range: Range<UInt8>\n}"
                    ),
                    .passes(
                        "the raw type inside a body",
                        at: "Sources/Ledger/Write.swift",
                        "func write(_ bytes: [Byte]) {\n    let raw: [UInt8] = bytes.map(\\.underlying)\n    print(raw as [UInt8])\n}"
                    ),
                    .passes(
                        "a type that C or a superclass fixes",
                        at: "Sources/Ledger/Seam.swift",
                        "@_cdecl(\"read\") func read(_ bytes: UnsafeBufferPointer<UInt8>) {}\n"
                            + "typealias Callback = @convention(c) (UnsafeBufferPointer<UInt8>) -> Void\n"
                            + "final class Input: InputStream { override func read(_ buffer: UnsafeMutableBufferPointer<UInt8>) -> Int { 0 } }"
                    ),
                    .passes(
                        "a type that a requirement of the standard library fixes",
                        at: "Sources/Ledger/Scan.swift",
                        "struct Scan: TextOutputStream {\n    mutating func write(_ string: String) {}\n"
                            + "    mutating func _writeASCII(_ buffer: UnsafeBufferPointer<UInt8>) {}\n}"
                    ),
                    .breach(
                        "the same name without the requirement",
                        at: "Sources/Ledger/Scan.swift",
                        "struct Scan {\n    mutating func _writeASCII(_ buffer: UnsafeBufferPointer<UInt8>) {}\n}"
                    ),
                    .outside(
                        "test",
                        at: "Tests/Ledger Tests/Entry Tests.swift",
                        "struct Vector { let salt: [UInt8] }"
                    ),
                ]
            )
        }
    }
#endif
