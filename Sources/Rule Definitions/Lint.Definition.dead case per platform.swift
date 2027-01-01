#if Command
    public import Lint_Place
    internal import Rule

    extension Lint.Definition {
        public static var `dead case per platform`: Self {
            Self(
                Rule(
                    "dead case per platform",
                    statement: "public enum cases enumerate platforms (POSIX / Windows or UTF8 / UTF16).",
                    reason: "Consumer `switch` statements get N-1 dead branches per platform. Replace with the ecosystem's "
                        + "existing platform-conditional typealias (`Path.Char`, `String.Char`) for storage; add a local "
                        + "`Encoding` typealias for decoder calls.",
                    basis: .judgement("PATTERN-056"),
                    fix: nil,
                    check: .detector(
                        sees: "a public enum whose cases include a known pair of platform or encoding names; an enum with a "
                            + "`String` raw value, an open vocabulary (`RawRepresentable` with a case for any other `String`) and one that "
                            + "is not public are passed over",
                        repair: .cheap
                    )
                ),
                applies: .always,
                examples: [
                    .breach(
                        "public platform cases",
                        at: "Sources/Platform Core/PlatformEncoding.swift",
                        "public enum Encoding { case posix; case windows }"
                    ),
                    .passes(
                        "string vocabulary",
                        at: "Sources/Platform Core/Platform.swift",
                        "public enum Platform: String { case macOS = \"macos\"; case linux = \"linux\" }"
                    ),
                    .passes(
                        "open vocabulary",
                        at: "Sources/Platform Core/OperatingSystem.swift",
                        "public enum OperatingSystem: RawRepresentable { case windows; case linux; case macOS; case other(String) }"
                    ),
                    .breach(
                        "integer raw value",
                        at: "Sources/Platform Core/PlatformEncoding.swift",
                        "public enum Encoding: UInt8 { case posix; case windows }"
                    ),
                    .breach(
                        "string conformance not first",
                        at: "Sources/Platform Core/PlatformEncoding.swift",
                        "public enum Encoding: Sendable, CustomStringConvertible { case posix; case windows }"
                    ),
                    .passes(
                        "domain alternatives",
                        at: "Sources/Platform Core/DomainAlternatives.swift",
                        "public enum URLScheme { case http; case https }"
                    ),
                    .passes(
                        "internal boundary",
                        at: "Sources/Platform Core/InternalEncoding.swift",
                        "internal enum Encoding { case posix; case windows }"
                    ),
                ]
            )
        }
    }
#endif
