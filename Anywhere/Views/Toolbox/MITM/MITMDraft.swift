//
//  MITMDraft.swift
//  Anywhere
//
//  Created by NodePassProject on 11/14/26.
//

import Foundation
import AnywhereCore
import AnywhereData

struct MITMDraft: Equatable {
    var isEnabled = false
    var isHostEnabled = true
    var isGatewayEnabled = true
    var ruleSets: [MITMRuleSet] = []

    init() {}

    init(store: MITMRuleSetStore) {
        isEnabled = store.isEnabled
        isHostEnabled = AWCore.getMITMHostEnabled()
        isGatewayEnabled = AWCore.getMITMGatewayEnabled()
        ruleSets = store.ruleSets
    }

    mutating func replaceRuleSet(with updated: MITMRuleSet, keepingEdits: Bool) {
        guard let index = ruleSets.firstIndex(where: { $0.id == updated.id }) else { return }
        var ruleSet = updated
        if keepingEdits {
            ruleSet.enabled = ruleSets[index].enabled
            ruleSet.parameterValues = MITMRuleSetStore.mergedParameterValues(
                definitions: updated.parameters,
                previousValues: ruleSets[index].parameterValues
            )
        }
        ruleSets[index] = ruleSet
    }

    // MARK: - Persistence

    func store(changesFrom initial: MITMDraft, in store: MITMRuleSetStore, using operations: MITMRuleSetOperations) {
        if isEnabled != initial.isEnabled {
            operations.setEnabled(isEnabled)
        }
        if isHostEnabled != initial.isHostEnabled || isGatewayEnabled != initial.isGatewayEnabled {
            AWCore.setMITMHostEnabled(isHostEnabled)
            AWCore.setMITMGatewayEnabled(isGatewayEnabled)
            AWNotificationCenter.post(.tunnelSettings)
        }

        let ids = Set(ruleSets.map(\.id))
        for removed in initial.ruleSets where !ids.contains(removed.id) {
            operations.removeRuleSet(id: removed.id)
        }
        for ruleSet in ruleSets {
            guard let original = initial.ruleSets.first(where: { $0.id == ruleSet.id }) else {
                var added = ruleSet
                added.name = ruleSet.name(fallback: String(localized: "Rule Set"))
                operations.addRuleSet(added)
                continue
            }
            guard ruleSet != original else { continue }
            if ruleSet.enabled != original.enabled {
                operations.setRuleSet(ruleSet.id, enabled: ruleSet.enabled)
            }
            if ruleSet.domainSuffixes != original.domainSuffixes || ruleSet.rules != original.rules {
                operations.updateRuleSet(ruleSet.id, domainSuffixes: ruleSet.domainSuffixes, rules: ruleSet.rules)
            }
            for parameter in ruleSet.parameters {
                let value = parameter.effectiveValue(ruleSet.parameterValues[parameter.name])
                if value != parameter.effectiveValue(original.parameterValues[parameter.name]) {
                    operations.setParameterValue(ruleSet.id, name: parameter.name, value: value)
                }
            }
        }

        let order = ruleSets.map(\.id).filter { id in store.ruleSets.contains { $0.id == id } }
        if order != store.ruleSets.map(\.id).filter(ids.contains) {
            for (index, id) in order.enumerated() {
                guard let current = store.ruleSets.firstIndex(where: { $0.id == id }), current != index else { continue }
                operations.moveRuleSets(fromOffsets: IndexSet(integer: current), toOffset: index)
            }
        }
    }
}

extension MITMRuleSet {
    func name(fallback: String) -> String {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return name.isEmpty ? fallback : name
    }

    mutating func setParameterValue(name: String, value: String) {
        guard let definition = parameters.first(where: { $0.name == name }) else { return }
        parameterValues[name] = definition.defaultValue == value ? nil : value
    }
}
