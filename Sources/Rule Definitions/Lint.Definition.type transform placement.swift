#if Command
    public import Lint_Place
    internal import Rule

    extension Lint.Definition {
        public static var `type transform placement`: Self {
            Self(
                Rule(
                    "type transform placement",
                    statement: "instance method `to<Type>()` / `as<Type>()` returning the matching type is the type-transformation "
                        + "anti-pattern.",
                    reason: "Move the conversion to an `init(_ source: Source)` on the target type or a static method "
                        + "(`Target.from(_ source: Source)`) so the canonical conversion site lives with the target.",
                    basis: .judgement("PATTERN-012"),
                    fix: nil,
                    check: .detector(
                        sees: "an instance method `to<Type>` or `as<Type>` that returns that type; protocol requirements and executor witnesses "
                            + "are passed over",
                        repair: .cheap
                    )
                ),
                applies: .always,
                examples: [
                    .passes(
                        "executor witness",
                        at: "Sources/Structure Core/Loop.swift",
                        "final class Loop: SerialExecutor { func asUnownedSerialExecutor() -> UnownedSerialExecutor { "
                            + "UnownedSerialExecutor(ordinary: self) } }"
                    ),
                    .breach(
                        "instance conversion",
                        at: "Sources/Structure Core/Source.swift",
                        "extension Source { func toTarget() -> Target { fatalError() } }"
                    ),
                    .passes(
                        "target static conversion",
                        at: "Sources/Structure Core/Target.swift",
                        "extension Target { static func from(_ source: Source) -> Target { fatalError() } }"
                    ),
                    .passes(
                        "protocol requirement",
                        at: "Sources/Structure Core/Conversion.swift",
                        "protocol Conversion { func toTarget() -> Target }"
                    ),
                ]
            )
        }
    }
#endif
