#if Command
    public import Lint_Place
    internal import Rule

    extension Lint.Definition {
        public static var `conversion by hand`: Self {
            func manifest(_ packages: Swift.String...) -> Lint.Place.Surroundings {
                let taken = packages.map { ".package(url: \"https://github.com/rule-codes/\($0)\", branch: \"main\")" }
                return .init(files: ["Package.swift": "let package = Package(name: \"ledger\", dependencies: [\(taken.joined(separator: ", "))])"])
            }
            return Self(
                Rule(
                    "conversion by hand",
                    statement: "where a shared function converts between two types, code calls it.",
                    reason: nil,
                    basis: .judgement("rule-codes/Issues#459"),
                    fix: nil,
                    cases: [
                        .init(
                            "conversion by hand",
                            "`‹form›` writes out a conversion that package `‹package›` has: `‹function›`. Fix: write `‹call›`."
                        )
                    ],
                    check: .detector(
                        sees: "the handwritten forms that the rule's table lists beside the function that replaces them: text to `Byte`, "
                            + "`Byte` to text, a list of raw values to `Byte`, an integer literal wrapped in `UInt` for a `Cardinal` or an "
                            + "`Ordinal`, a tagged `Cardinal` or `Ordinal` and a magnitude from a `UInt`, the count of a collection as a `Cardinal`, and "
                            + "text given as bytes to a type of the package that parses ASCII; a form that depends on a type is found where the file "
                            + "states that type; a lazy view that no array is made of, the package that declares the function, a package "
                            + "it depends on, and a package whose manifest does not take it are passed over",
                        repair: .cheap
                    )
                ),
                applies: .always,
                examples: [
                    .breach(
                        "text to bytes",
                        at: Lint.Place("Sources/Ledger/Write.swift", beside: manifest("byte")),
                        count: 4,
                        "func write(_ text: String) {\n    send(text.utf8.map(Byte.init(bitPattern:)))\n    send(Array(text.utf8.lazy.map { Byte($0) }))\n"
                            + "    send(Array(text.utf8).map { unit in Byte(bitPattern: unit) })\n    send(name().utf8.map(Byte.init(bitPattern:)))\n}"
                    ),
                    .breach(
                        "text added to a buffer",
                        at: Lint.Place("Sources/Ledger/Write.swift", beside: manifest("byte")),
                        count: 2,
                        "func write<Buffer: RangeReplaceableCollection>(_ text: String, into buffer: inout Buffer) where Buffer.Element == Byte {\n"
                            + "    buffer.append(contentsOf: text.utf8.lazy.map(Byte.init(bitPattern:)))\n"
                            + "    buffer.append(contentsOf: [Byte](utf8: text))\n}"
                    ),
                    .breach(
                        "bytes to text",
                        at: Lint.Place("Sources/Ledger/Read.swift", beside: manifest("byte")),
                        count: 2,
                        "func read(_ bytes: [Byte]) -> [String] {\n    [String(decoding: bytes.map(\\.bitPattern), as: UTF8.self), "
                            + "String(decoding: bytes.map(\\.underlying), as: UTF8.self)]\n}"
                    ),
                    .breach(
                        "a list of raw values",
                        at: Lint.Place("Sources/Ledger/Mark.swift", beside: manifest("byte")),
                        count: 3,
                        "let mark = ([1, 2] as [UInt8]).map(Byte.init(bitPattern:))\nlet end = [0x0D, 0x0A].map { Byte($0) }\n"
                            + "func bytes(_ raw: [UInt8]) -> [Byte] { raw.map(Byte.init(bitPattern:)) }"
                    ),
                    .breach(
                        "a wrapped literal",
                        at: Lint.Place("Sources/Ledger/Count.swift", beside: manifest("cardinal", "ordinal")),
                        count: 4,
                        "let one = Cardinal(UInt(1))\nlet most = Cardinal(UInt.max)\nlet width: Cardinal = Cardinal(UInt(4))\nlet third = Ordinal(2 as UInt)"
                    ),
                    .breach(
                        "a tagged count",
                        at: Lint.Place("Sources/Ledger/Place.swift", beside: manifest("cardinal", "text")),
                        "func column(_ number: UInt) -> Text.Line.Column { Text.Line.Column(_unchecked: Cardinal(number)) }"
                    ),
                    .breach(
                        "a position, a magnitude and a count",
                        at: Lint.Place("Sources/Ledger/Place.swift", beside: manifest("cardinal", "ordinal")),
                        count: 3,
                        "func place(_ rows: [Row], _ number: UInt) {\n    take(Index<Row>(_unchecked: Ordinal(number)))\n"
                            + "    take(Magnitude<Cardinal>(Cardinal(number)))\n    take(Cardinal(UInt(rows.count)))\n}"
                    ),
                    .breach(
                        "text to a type that parses ASCII",
                        at: Lint.Place("Sources/Ledger/Mark.swift", beside: manifest("ascii")),
                        "import ASCII_Grammar\n\nextension Mark: ASCII.Parseable {\n    init(_ text: some StringProtocol) throws(Error) {\n"
                            + "        try self.init(ascii: text.utf8.lazy.map(Byte.init(bitPattern:)))\n    }\n}"
                    ),
                    .passes(
                        "the count of a span",
                        at: Lint.Place("Sources/Ledger/Count.swift", beside: manifest("cardinal")),
                        "func count(_ rows: Span<Row>) -> Cardinal { Cardinal(UInt(rows.count)) }"
                    ),
                    .passes(
                        "the shared functions",
                        at: Lint.Place("Sources/Ledger/Write.swift", beside: manifest("byte", "cardinal", "text")),
                        "func write(_ text: String, _ bytes: [Byte], into buffer: inout [Byte]) {\n    buffer.append(utf8: text)\n"
                            + "    send([Byte](utf8: text), [Byte](bitPatterns: [1, 2]), String(decoding: bytes, as: UTF8.self), Cardinal(4))\n}"
                    ),
                    .passes(
                        "a lazy view",
                        at: Lint.Place("Sources/Ledger/Scan.swift", beside: manifest("byte")),
                        "func scan(_ text: String) { for byte in text.utf8.lazy.map(Byte.init(bitPattern:)) { take(byte) } }"
                    ),
                    .passes(
                        "another type's bits",
                        at: Lint.Place("Sources/Ledger/Scan.swift", beside: manifest("byte")),
                        "func scan(_ values: [Double], _ codes: [ASCII.Code]) {\n    take(values.map(\\.bitPattern))\n"
                            + "    take(String(decoding: codes.map(\\.underlying), as: UTF8.self))\n}"
                    ),
                    .passes(
                        "a number that is calculated",
                        at: Lint.Place("Sources/Ledger/Count.swift", beside: manifest("cardinal", "text")),
                        "func count(_ width: UInt8) {\n    take(Cardinal(UInt(width)))\n    take(Text.Line.Column(_unchecked: Cardinal(width)))\n}"
                    ),
                    .passes(
                        "a package that does not take the function's",
                        at: Lint.Place("Sources/Ledger/Write.swift", beside: manifest("text")),
                        "func write(_ text: String) { send(text.utf8.map(Byte.init(bitPattern:))) }"
                    ),
                    .passes(
                        "the package that declares the function",
                        at: Lint.Place("Sources/Byte/Write.swift", beside: manifest("bit")),
                        "func write(_ text: String) { send(text.utf8.map(Byte.init(bitPattern:))) }"
                    ),
                ]
            )
        }
    }
#endif
