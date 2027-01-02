#if Command
    internal import Lint
    internal import Lint_Place

    extension Conversion {
        internal static let entries: [Self] = [
            parsed, appended, encoded, decoded, listed, tagged, positioned, measured, counted, cardinal, ordinal,
        ]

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
            ) + forms(["$type(UInt.max)"], [Call("$type.max")])
        )

        private static let counted = Self(
            function: "Cardinal(counting:)",
            package: "cardinal",
            type: "Cardinal",
            operands: ["$type": .spelled(["Cardinal"]), "$elements": .value],
            forms: forms(
                [
                    "$type(UInt($elements.count))", "$type(UInt(bitPattern: $elements.count))", "$type(UInt(clamping: $elements.count))",
                    "$type(UInt(truncatingIfNeeded: $elements.count))",
                ],
                [Call("$type(counting: $elements)", where: ["$elements": .collection])]
            )
        )

        private static let measured = Self(
            function: "Magnitude<Cardinal>(_: UInt)",
            package: "cardinal",
            type: "Cardinal",
            operands: [
                "$type": .spelled(["Magnitude<Cardinal>", "Difference.Magnitude"]), "$cardinal": .spelled(["Cardinal"]), "$number": .value,
            ],
            forms: numbered(["$type($cardinal(UInt($number)))", "$type($cardinal($number as UInt))"], ["$type($cardinal($number))"])
        )

        private static let positioned = Self(
            function: "Tagged<Tag, Ordinal>(_:)",
            package: "ordinal",
            type: "Ordinal",
            operands: [
                "$type": .spelled(["Text.Position", "Memory.Address", "Index<*>", "Tagged<*,Ordinal>"]),
                "$ordinal": .spelled(["Ordinal"]), "$number": .value,
            ],
            forms: numbered(
                [
                    "$type(_unchecked: $ordinal(UInt($number)))", "$type($ordinal(UInt($number)))",
                    "$type(_unchecked: $ordinal($number as UInt))", "$type($ordinal($number as UInt))",
                ],
                ["$type(_unchecked: $ordinal($number))", "$type($ordinal($number))"]
            )
        )

        private static func numbered(_ wrapped: [Swift::String], _ plain: [Swift::String]) -> [Form] {
            forms(wrapped, [Call("$type($number)", where: ["$number": .integer])])
                + forms(
                    plain,
                    [Call("$type($number)", where: ["$number": .integer]), Call("$type($number)", where: ["$number": .unsigned])]
                )
        }

        private static let parsed = Self(
            function: "ASCII.Parseable(ascii:)",
            package: "ascii",
            type: "ASCII",
            operands: ["$type": .value, "$self": .spelled(["self"]), "$text": .value, "$byte": byte],
            forms: [("$type", "$type"), ("$self.init", "$self")].flatMap { callee, type in
                forms(
                    (encodings + ["$text.utf8.lazy.map($byte)"]).map { "\(callee)(ascii: \($0))" },
                    [Call("\(callee)(ascii: $text)", where: [type: .parseable, "$text": .characters])]
                ) + forms(["\(callee)(ascii: [Byte](utf8: $text))"], [Call("\(callee)(ascii: $text)", where: [type: .parseable])])
            }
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
