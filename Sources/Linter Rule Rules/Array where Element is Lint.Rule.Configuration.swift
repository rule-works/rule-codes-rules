#if Command
    public import Lint
    public import Lint_Place
    internal import Package
    public import Fleet
    internal import Rule_Linter_Rule_Architecture
    internal import Rule_Linter_Rule_Byte
    internal import Rule_Linter_Rule_Framework
    internal import Rule_Linter_Rule_Manifest
    internal import Rule_Linter_Rule_Naming
    internal import Rule_Linter_Rule_Platform
    internal import Rule_Linter_Rule_Structure
    internal import Fleet_Policy

    extension Array where Element == Lint.Rule.Configuration {
        public func located(
            in repository: Fleet.Repository.Coordinate?,
            standing: Fleet.Repository.Standing = .init()
        ) -> Self {
            var located: [Lint.Rule.ID: Lint.Rule] = [
                Lint.Rule.`agpl license`.id: standing.published ? .`agpl license` : .`agpl license in private repository`,
                Lint.Rule.`commercial license`.id: standing.published ? .`commercial license` : .`commercial license in private repository`,
                Lint.Rule.`package readme`.id: standing.swept ? .`package readme beside the sweep` : .`package readme`,
                Lint.Rule.`libc import in composition`.id: .`libc import in composition`(in: repository),
                Lint.Rule.`top level type owner`.id: .`top level type owner`(in: repository),
                Lint.Rule.`claimed path owner`.id: .`claimed path owner`(in: repository),
                Lint.Rule.`capability before noun`.id: .`capability before noun`(in: repository),
                Lint.Rule.`conversion by hand`.id: .`conversion by hand`(beneath: standing.beneath),
                Lint.Rule.`key path as function`.id: .`key path as function`(in: standing),
                Lint.Rule.`platform namespace`.id: .`platform namespace`(in: standing),
                Lint.Rule.`c library selection`.id: .`c library selection`(in: standing),
                Lint.Rule.`platform one system`.id: .`platform one system`(in: standing),
                Lint.Rule.`platform standard name`.id: .`platform standard name`(in: repository, standing: standing),
            ]
            if repository == nil || standing.fork {
                located[Lint.Rule.`foreign package`.id] = .`foreign package outside the organization`
            }
            if standing.title != nil || standing.publication != nil {
                let publication = standing.publication ?? []
                located[Lint.Rule.`compound type name`.id] = .`compound type name`(words: [], title: standing.title, publication: publication)
                located[Lint.Rule.`manifest naming grammar`.id] = .`manifest naming grammar`(words: [], title: standing.title, publication: publication)
                located[Lint.Rule.`path name grammar`.id] = .`path name grammar`(words: [], title: standing.title, publication: publication)
            }
            if standing.fork {
                located[Lint.Rule.`repository name`.id] = .`repository name of a fork`(original: standing.original)
                located[Lint.Rule.`comment in source`.id] = .`comment in source in fork`
                located[Lint.Rule.`package policy revision 1`.id] = .`package policy revision 1 in fork`
                located[Lint.Rule.`xctest import`.id] = .`xctest import in fork`
                located[Lint.Rule.`xctest case`.id] = .`xctest case in fork`
                located[Lint.Rule.`default trait`.id] = .`default trait`(upstream: standing.defaults)
                located[Lint.Rule.`canonical settings tail`.id] = .`canonical settings tail in fork`
            }
            if standing.beneath.contains("byte") {
                located[Lint.Rule.`raw octet`.id] = Lint.Rule.`raw octet`.inapplicable(where: "in a package that byte depends on")
            }
            if standing.product {
                located[Lint.Rule.`repository name`.id] = .`repository name of a product`
            }
            let place = repository.map { Lint.Place.Repository($0, standing: standing) }
            let claimed: Swift.Set<Lint.Rule.ID> = [Lint.Rule.`path name grammar`.id]
            let standard = standing.kind == Fleet.Kind.standard.name
            return map { configuration in
                standard ? configuration.ofStandard : configuration.outsideStandards
            }.map { configuration in
                standing.fork ? configuration.inFork : configuration
            }.map { configuration in
                if let repository, claimed.contains(configuration.rule.id) {
                    let claims = Manifest.concepts(of: Package.Name(_unchecked: repository.name))
                    return Lint.Rule.Configuration(
                        rule: claims.reduce(configuration.rule) { $0.`sparing claimed root`($1) },
                        mode: configuration.mode,
                        severity: configuration.severity
                    )
                }
                var rule = located[configuration.rule.id]?.`skipping deprecated` ?? configuration.rule
                if let place, rule.definition != nil { rule = rule.located(in: place) }
                return Lint.Rule.Configuration(rule: rule, mode: configuration.mode, severity: configuration.severity)
            }
        }
    }
#endif
