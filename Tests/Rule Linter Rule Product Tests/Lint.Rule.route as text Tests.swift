#if Command
    import Lint
    import Lint_Place
    import Rule_Linter_Rule_Product
    import Testing

    extension `Lint.Rule Tests` {
        @Suite
        struct `route as text Tests` {
            @Test
            func `a target compared, split and switched over as text is flagged`() {
                let findings = Lint.Rule.`route as text`.findings(
                    """
                    import IETF_RFC_9110
                    let new = "/new"
                    func handle(_ request: HTTP.Request) async -> HTTP.Response {
                        guard let reference = request.target.reference else { return missing() }
                        let path = Swift.String(reference.prefix { $0 != "?" })
                        if path == "/" { return home() }
                        if "/health" != request.target.path { log() }
                        if path.hasSuffix(".json") || path.contains("/admin") { return refused() }
                        let segments = path.split(separator: "/")
                        switch path {
                        case new: return create()
                        default: return missing()
                        }
                    }
                    """,
                    at: "Sources/Delivery Server/Server.swift"
                )
                #expect(findings.count == 6)
            }

            @Test
            func `file-path code that does not read a request's target passes`() {
                let findings = Lint.Rule.`route as text`.findings(
                    """
                    import HTTP
                    func asset(_ path: Swift.String, request: HTTP.Request) -> Swift.Bool {
                        let parts = path.split(separator: "/")
                        let target = request.target
                        switch path {
                        case "/style.css": return true
                        default: return path.hasPrefix("/static/") || parts.first == "files"
                        }
                    }
                    """,
                    at: "Sources/Census Server/Files.swift"
                )
                #expect(findings.isEmpty)
            }

            @Test
            func `a name holds a request's path only within the function or accessor that read it, and not behind a parameter of that name`() {
                let findings = Lint.Rule.`route as text`.findings(
                    """
                    import HTTP
                    let first = request.target.path
                    func a() { let p = request.target.path; if p == "/a" {} }
                    func b(p: String) { if p == "/b" {} }
                    func c(first: String) { if first == "/c" {} }
                    func d() { if first == "/d" {} }
                    func e(to first: String) { if first == "/e" {} }
                    struct F {
                        var g: Int {
                            get { let q = request.target.path; return q == "/g" ? 1 : 0 }
                            set { if q == "/h" {} }
                        }
                    }
                    """,
                    at: "Sources/Census Server/Server.swift"
                )
                #expect(findings.map(\.location.line) == [3, 6, 10])
            }

            @Test
            func `a later function's own path parameter passes`() {
                let findings = Lint.Rule.`route as text`.findings(
                    """
                    import HTTP
                    func handle(_ request: HTTP.Request) async -> HTTP.Response {
                        let path = request.target.path
                        if path == "/" { return home() }
                        return missing()
                    }
                    func load(_ path: Swift.String) -> [Swift.Substring] {
                        path.split(separator: "/")
                    }
                    func asset(named name: Swift.String) -> Swift.Bool {
                        let path = name
                        return path.hasSuffix(".css")
                    }
                    """,
                    at: "Sources/Delivery Server/Server.swift"
                )
                #expect(findings.count == 1)
            }

            @Test
            func `a check that a return address is relative passes`() {
                let findings = Lint.Rule.`route as text`.findings(
                    """
                    import HTTP
                    func back(_ request: HTTP.Request) -> Swift.String {
                        guard let reference = request.target.reference,
                            reference.hasPrefix("/"), !reference.hasPrefix("//")
                        else { return Route.home.address }
                        return reference
                    }
                    """,
                    at: "Sources/Identity Server/Back.swift"
                )
                #expect(findings.isEmpty)
            }

            @Test
            func `a handler that routes through an http-router router passes`() {
                let findings = Lint.Rule.`route as text`.findings(
                    """
                    import HTTP
                    func handle(_ request: HTTP.Request) async -> HTTP.Response {
                        guard let route = try? Route.router.parse(request) else { return missing() }
                        switch route {
                        case .home: return home()
                        case .survey(let id): return survey(id, back: Route.home.address)
                        }
                    }
                    """,
                    at: "Sources/Census Server/Server.swift"
                )
                #expect(findings.isEmpty)
            }

            @Test
            func `every control holds`() {
                for control in Lint.Rule.`route as text`.controls {
                    let observation = Lint.Rule.`route as text`.observation(control.source, at: control.path.portable)
                    #expect(observation.applicability == control.applicability, "\(control.id.underlying)")
                    #expect(observation.findings.count == control.expectation.count, "\(control.id.underlying)")
                }
            }

            @Test
            func `a path compared, matched or taken apart as text is flagged`() {
                let observation = Lint.Rule.`route as text`.observation(
                    """
                    import HTTP
                    var a: Int { let path = request.target.path; return path == "/a" ? 1 : 0 }
                    var b: Int { get { let path = request.target.path; return 1 } set { if path == "/b" { x() } } }
                    let c = { (path: String) in path == "/c" }
                    func d(_ request: R) { if let path = request.target.path { if "/d" == path { x() } } }
                    func e(_ request: R) { if let path { x(path == "/e") } }
                    func f(_ request: R) { let path = request.target.path; let other: Int; if path != "/f" && x == "/f" && path < "/f" { x() } }
                    func g(_ request: R) { switch request.target.path { case "/g": x()
                     default: x() } }
                    func h(_ request: R) { switch (request.method, request.target.path) { case (.get, "/h"): x()
                    #if DEBUG
                    case (.get, "/i"): x()
                    #endif
                     default: x() } }
                    func i(_ request: R) { let new = "/new"; switch request.target.path { case new: x()
                     default: x() } }
                    func j(_ request: R) { switch request.target.path { case other: x()
                     default: x() } }
                    func k(_ request: R) { switch x { case "/k": x()
                     default: x() } }
                    func l(_ request: R) { let p = request.target.path; _ = p.split(separator: "/"); _ = p.split(separator: ","); _ = p.split("/"); _ = p.count("/") }
                    func m(_ request: R) { let p = request.target.path; _ = p.hasPrefix("/"); _ = p.hasSuffix("/"); _ = p.hasPrefix("/x"); _ = p.contains("/x", y); _ = p.contains(x); _ = x.p.contains("/x") }
                    func n(_ p: R) { _ = p.contains("/x"); _ = request.path.contains("/x"); _ = request.target.reference.contains("/x"); _ = target.path.contains("/x") }
                    """,
                    at: "Sources/Census Server/A.swift"
                )
                #expect(observation.applicability == .applicable)
                #expect(
                    observation.findings.differing(from: [
                        (2, "`Census Server` routes by its path as text (`==` with a literal)"),
                        (3, "`Census Server` routes by its path as text (`==` with a literal)"),
                        (4, "`Census Server` routes by its path as text (`==` with a literal)"),
                        (5, "`Census Server` routes by its path as text (`==` with a literal)"),
                        (6, "`Census Server` routes by its path as text (`==` with a literal)"),
                        (7, "`Census Server` routes by its path as text (`!=` with a literal)"),
                        (8, "`Census Server` routes by its path as text (a `switch` over it)"),
                        (10, "`Census Server` routes by its path as text (a `switch` over it)"),
                        (15, "`Census Server` routes by its path as text (a `switch` over it)"),
                        (21, #"`Census Server` routes by its path as text (`split(separator: "/")`)"#),
                        (22, "`Census Server` routes by its path as text (`hasSuffix` with a literal)"),
                        (22, "`Census Server` routes by its path as text (`hasPrefix` with a literal)"),
                        (23, "`Census Server` routes by its path as text (`contains` with a literal)"),
                    ]) == []
                )
            }

            @Test
            func `a path as text in a test is not measured`() {
                let observation = Lint.Rule.`route as text`.observation(
                    """
                    import HTTP
                    func g(_ request: R) { _ = request.target.path == "/g" }
                    """,
                    at: "Tests/Census Server Tests/A.swift"
                )
                #expect(observation.applicability == .inapplicable)
            }

            @Test
            func `a manifest among the sources is not measured`() {
                let observation = Lint.Rule.`route as text`.observation(
                    """
                    import HTTP
                    let a = request.target.path == "/a"
                    """,
                    at: "Sources/Census Server/Package.swift"
                )
                #expect(observation.applicability == .inapplicable)
            }
        }
    }
#endif
