//
//  ModulesDraft.swift
//  Anywhere
//
//  Created by NodePassProject on 11/14/26.
//

import Foundation
import AnywhereCore
import AnywhereData

struct ModuleRoutingRuleSetDraft: Identifiable, Equatable {
    let id: UUID
    var name: String
    var ruleDrafts: [RoutingRuleDraft]

    init(_ ruleSet: ModuleRoutingRuleSet) {
        id = ruleSet.id
        name = ruleSet.name
        ruleDrafts = RoutingRuleSetDraft.drafts(for: ruleSet.rules)
    }

    var rules: [RoutingRule] {
        RoutingRuleSetDraft.rules(for: ruleDrafts)
    }

    func name(fallback: String) -> String {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return name.isEmpty ? fallback : name
    }
}

struct ModuleDraft: Identifiable, Equatable {
    var module: Module
    var routingRuleSets: [ModuleRoutingRuleSetDraft]

    var id: UUID { module.id }
    var isSubscribed: Bool { module.isSubscribed }
    var ruleSetCount: Int { routingRuleSets.count + module.mitmRuleSets.count }

    init(_ module: Module) {
        self.module = module
        routingRuleSets = module.routingRuleSets.map(ModuleRoutingRuleSetDraft.init)
    }

    func name(fallback: String) -> String {
        let name = module.name.trimmingCharacters(in: .whitespacesAndNewlines)
        return name.isEmpty ? fallback : name
    }

    func resolved(fallbackName: String) -> Module {
        var resolved = module
        resolved.name = name(fallback: fallbackName)
        resolved.routingRuleSets = routingRuleSets.map { ruleSet in
            ModuleRoutingRuleSet(id: ruleSet.id, name: ruleSet.name(fallback: String(localized: "Rule Set")), rules: ruleSet.rules)
        }
        return resolved
    }

    mutating func setMITMParameterValue(name: String, value: String) {
        for index in module.mitmRuleSets.indices {
            guard let definition = module.mitmRuleSets[index].parameters.first(where: { $0.name == name }) else { continue }
            module.mitmRuleSets[index].parameterValues[name] = definition.defaultValue == value ? nil : value
        }
    }
}

struct ModulesDraft: Equatable {
    var modules: [ModuleDraft] = []
    var assignments: [String: String] = [:]

    init() {}

    init(store: ModuleStore) {
        modules = store.modules.map(ModuleDraft.init)
        assignments = store.routingRuleSetAssignments
    }

    mutating func replaceModule(with updated: Module, storedAssignments: [String: String], keepingEdits: Bool) {
        guard let index = modules.firstIndex(where: { $0.id == updated.id }) else { return }
        let previous = modules[index]
        var module = updated
        if keepingEdits {
            module.name = previous.module.name
            module.enabled = previous.module.enabled
            for ruleSetIndex in module.mitmRuleSets.indices {
                guard let old = previous.module.mitmRuleSet(id: module.mitmRuleSets[ruleSetIndex].id) else { continue }
                module.mitmRuleSets[ruleSetIndex].enabled = old.enabled
                module.mitmRuleSets[ruleSetIndex].parameterValues = MITMRuleSetStore.mergedParameterValues(
                    definitions: module.mitmRuleSets[ruleSetIndex].parameters,
                    previousValues: old.parameterValues
                )
            }
        }
        modules[index] = ModuleDraft(module)

        let liveIds = Set(updated.routingRuleSets.map(\.id))
        for ruleSet in previous.routingRuleSets where !liveIds.contains(ruleSet.id) {
            assignments[ruleSet.id.uuidString] = nil
        }
        for ruleSet in updated.routingRuleSets {
            if keepingEdits, previous.routingRuleSets.contains(where: { $0.id == ruleSet.id }) { continue }
            assignments[ruleSet.id.uuidString] = storedAssignments[ruleSet.id.uuidString]
        }
    }

    // MARK: - Persistence

    func store(changesFrom initial: ModulesDraft, in store: ModuleStore, using operations: ModuleOperations) {
        let ids = Set(modules.map(\.id))
        for removed in initial.modules where !ids.contains(removed.id) {
            operations.remove(id: removed.id)
        }
        for draft in modules {
            guard let original = initial.modules.first(where: { $0.id == draft.id }) else {
                let module = draft.resolved(fallbackName: String(localized: "Module"))
                var seeds: [UUID: String] = [:]
                for ruleSet in module.routingRuleSets {
                    seeds[ruleSet.id] = assignments[ruleSet.id.uuidString]
                }
                operations.add(module, routingSeeds: seeds)
                continue
            }
            self.store(draft, changesFrom: original, initialAssignments: initial.assignments, in: store, using: operations)
        }

        let order = modules.map(\.id).filter { id in store.modules.contains { $0.id == id } }
        if order != store.modules.map(\.id).filter(ids.contains) {
            for (index, id) in order.enumerated() {
                guard let current = store.modules.firstIndex(where: { $0.id == id }), current != index else { continue }
                operations.move(fromOffsets: IndexSet(integer: current), toOffset: index)
            }
        }
    }

    private func store(
        _ draft: ModuleDraft,
        changesFrom original: ModuleDraft,
        initialAssignments: [String: String],
        in store: ModuleStore,
        using operations: ModuleOperations
    ) {
        let moduleId = draft.id

        let name = draft.name(fallback: original.module.name)
        if name != original.module.name {
            operations.rename(id: moduleId, name: name)
        }
        if draft.module.enabled != original.module.enabled {
            operations.setEnabled(id: moduleId, enabled: draft.module.enabled)
        }

        for parameter in draft.module.mitmParameters {
            let value = draft.module.mitmParameterValue(name: parameter.name) ?? parameter.defaultValue
            let originalValue = original.module.mitmParameterValue(name: parameter.name) ?? parameter.defaultValue
            if value != originalValue {
                operations.setMITMParameterValue(in: moduleId, name: parameter.name, value: value)
            }
        }

        let mitmIds = Set(draft.module.mitmRuleSets.map(\.id))
        let removedMITMIds = Set(original.module.mitmRuleSets.map(\.id)).subtracting(mitmIds)
        if !removedMITMIds.isEmpty, let stored = store.module(id: moduleId) {
            let offsets = IndexSet(stored.mitmRuleSets.indices.filter { removedMITMIds.contains(stored.mitmRuleSets[$0].id) })
            operations.removeMITMRuleSets(atOffsets: offsets, in: moduleId)
        }
        for ruleSet in draft.module.mitmRuleSets {
            if let originalRuleSet = original.module.mitmRuleSet(id: ruleSet.id) {
                if originalRuleSet.enabled != ruleSet.enabled {
                    operations.setMITMRuleSet(ruleSet.id, in: moduleId, enabled: ruleSet.enabled)
                }
                if originalRuleSet.domainSuffixes != ruleSet.domainSuffixes || originalRuleSet.rules != ruleSet.rules {
                    operations.updateMITMRuleSet(ruleSet.id, in: moduleId, domainSuffixes: ruleSet.domainSuffixes, rules: ruleSet.rules)
                }
            } else {
                let name = ruleSet.name.trimmingCharacters(in: .whitespacesAndNewlines)
                let created = operations.addMITMRuleSet(name: name.isEmpty ? String(localized: "Rule Set") : name, to: moduleId)
                if !ruleSet.domainSuffixes.isEmpty || !ruleSet.rules.isEmpty {
                    operations.updateMITMRuleSet(created.id, in: moduleId, domainSuffixes: ruleSet.domainSuffixes, rules: ruleSet.rules)
                }
                if !ruleSet.enabled {
                    operations.setMITMRuleSet(created.id, in: moduleId, enabled: false)
                }
            }
        }

        let routingIds = Set(draft.routingRuleSets.map(\.id))
        let removedRoutingIds = Set(original.routingRuleSets.map(\.id)).subtracting(routingIds)
        if !removedRoutingIds.isEmpty, let stored = store.module(id: moduleId) {
            let offsets = IndexSet(stored.routingRuleSets.indices.filter { removedRoutingIds.contains(stored.routingRuleSets[$0].id) })
            operations.removeRoutingRuleSets(atOffsets: offsets, in: moduleId)
        }
        for ruleSet in draft.routingRuleSets {
            var storedId = ruleSet.id
            if let originalRuleSet = original.routingRuleSets.first(where: { $0.id == ruleSet.id }) {
                if ruleSet != originalRuleSet, let storedRuleSet = original.module.routingRuleSet(id: ruleSet.id) {
                    let name = ruleSet.name(fallback: storedRuleSet.name)
                    let rules = ruleSet.rules
                    let nameChanged = name != storedRuleSet.name
                    let rulesChanged = rules != storedRuleSet.rules
                    if nameChanged || rulesChanged {
                        operations.updateRoutingRuleSet(
                            ruleSet.id,
                            in: moduleId,
                            name: nameChanged ? name : nil,
                            rules: rulesChanged ? rules : nil
                        )
                    }
                }
            } else {
                let created = operations.addRoutingRuleSet(name: ruleSet.name(fallback: String(localized: "Rule Set")), to: moduleId)
                storedId = created.id
                let rules = ruleSet.rules
                if !rules.isEmpty {
                    operations.updateRoutingRuleSet(created.id, in: moduleId, rules: rules)
                }
            }
            let key = ruleSet.id.uuidString
            if assignments[key] != initialAssignments[key] {
                operations.setRoutingRuleSetAssignment(assignments[key], for: storedId)
            }
        }
    }
}
