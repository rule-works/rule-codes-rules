#if Command
    internal import Lint
    internal import Lint_Place

    extension Conversion {
        internal static let entries: [Self] = [appended, encoded, decoded, listed, tagged, cardinal, ordinal]

        private static let byte: Operand = .function([.initializer("Byte", label: "bitPattern"), .initializer("Byte", label: nil)])

        private static let encodings = [
            "$text.utf8.map($byte)",
            "[Byte]($text.utf8.map($byte))",
            "Array($text.utf8.map($byte))",
            "[Byte]($text.utf8.lazy.map($byte))",
            "Array($text.utf8.lazy.map($byte))",
            "[UInt8]($text.utf8).map($byte)",
            "Array($text.utf8).map($byte)",
        ]

        private static let appended = Self(
            function: "append(utf8:)",
            package: "byte",
            type: "Byte",
            operands: ["$buffer": .value, "$text": .value, "$byte": byte],
            forms: forms(
                (encodings + ["$text.utf8.lazy.map($byte)"]).map { "$buffer.append(contentsOf: \($0))" },
                [
                    Call(reading: "$buffer.append(utf8: $text)", where: ["$buffer": .growable, "$text": .characters]),
                    Call(reading: "$buffer.append(bitPatterns: $text.utf8)", where: ["$buffer": .growable]),
                ]
            ) + forms(["$buffer.append(contentsOf: [Byte](utf8: $text))"], [Call(reading: "$buffer.append(utf8: $text)", where: ["$buffer": .growable])])
        )

        private static let encoded = Self(
            function: "[Byte](utf8:)",
            package: "byte",
            type: "Byte",
            operands: ["$text": .value, "$byte": byte],
            forms: forms(encodings, [Call("[Byte](utf8: $text)", where: ["$text": .string]), Call("[Byte](bitPatterns: $text.utf8)")])
        )

        private static let decoded = Self(
            function: "String(decoding:as:)",
            package: "byte",
            type: "Byte",
            operands: [
                "$string": .spelled(["String"]), "$bytes": .value, "$encoding": .spelled(["UTF8.self", "Unicode.UTF8.self"]),
                "$pattern": .function([.property("bitPattern")]), "$underlying": .function([.property("underlying")]),
            ],
            forms: forms(
                [
                    "$string(decoding: $bytes.lazy.map($pattern), as: $encoding)",
                    "$string(decoding: $bytes.map($pattern), as: $encoding)",
                ],
                [Call("$string(decoding: $bytes, as: $encoding)")]
            )
                + forms(
                    [
                        "$string(decoding: $bytes.lazy.map($underlying), as: $encoding)",
                        "$string(decoding: $bytes.map($underlying), as: $encoding)",
                    ],
                    [Call("$string(decoding: $bytes, as: $encoding)", where: ["$bytes": .bytes])]
                )
        )

        private static let listed = Self(
            function: "[Byte](bitPatterns:)",
            package: "byte",
            type: "Byte",
            operands: [
                "$list": .value, "$pattern": .function([.initializer("Byte", label: "bitPattern")]),
                "$value": .function([.initializer("Byte", label: nil)]),
            ],
            forms: forms(
                ["($list as [UInt8]).map($pattern)", "($list as [UInt8]).map($value)", "[UInt8]($list).map($pattern)", "[UInt8]($list).map($value)"],
                [Call("[Byte](bitPatterns: $list)", where: ["$list": .list])]
            )
                + forms(
                    ["$list.map($pattern)"],
                    [
                        Call("[Byte](bitPatterns: $list)", where: ["$list": .list]),
                        Call("[Byte](bitPatterns: $list)", where: ["$list": .octets]),
                    ]
                )
                + forms(
                    ["$list.map($value)"],
                    [
                        Call("[Byte](bitPatterns: $list)", where: ["$list": .integers]),
                        Call("[Byte](bitPatterns: $list)", where: ["$list": .octets]),
                    ]
                )
        )

        private static let cardinal = Self(
            function: "the literal of Cardinal",
            package: "cardinal",
            type: "Cardinal",
            operands: ["$type": .spelled(["Cardinal"]), "$number": .value],
            forms: forms(
                ["$type(UInt($number))", "$type($number as UInt)"],
                [
                    Call("$number", where: ["$number": .integer], stated: "Cardinal"),
                    Call("$type.zero", where: ["$number": .literal("0")]),
                    Call("$type.one", where: ["$number": .literal("1")]),
                    Call("$type($number)", where: ["$number": .integer]),
                ]
            ) + forms(["$type(UInt.max)"], [Call("$type.max")])
        )

        private static let ordinal = Self(
            function: "the literal of Ordinal",
            package: "ordinal",
            type: "Ordinal",
            operands: ["$type": .spelled(["Ordinal"]), "$number": .value],
            forms: forms(
                ["$type(UInt($number))", "$type($number as UInt)"],
                [
                    Call("$number", where: ["$number": .integer], stated: "Ordinal"),
                    Call("$type($number)", where: ["$number": .integer]),
                ]
            )
        )

        private static let tagged = Self(
            function: "Tagged<Tag, Cardinal>(_:)",
            package: "cardinal",
            type: "Cardinal",
            operands: [
                "$type": .spelled(["Text.Line.Column", "Text.Count", "Index<*>.Count", "Tagged<*,Cardinal>"]),
                "$cardinal": .spelled(["Cardinal"]), "$number": .value,
            ],
            forms: forms(
                [
                    "$type(_unchecked: $cardinal(UInt($number)))", "$type($cardinal(UInt($number)))",
                    "$type(_unchecked: $cardinal($number as UInt))", "$type($cardinal($number as UInt))",
                ],
                [Call("$type($number)", where: ["$number": .integer])]
            )
                + forms(
                    ["$type(_unchecked: $cardinal($number))", "$type($cardinal($number))"],
                    [Call("$type($number)", where: ["$number": .unsigned])]
                )
        )
    }
#endif
