import Foundation
import CoreML

// Host only. Probe the linear model with disjoint feature groups at the
// original normalization, so their effects sum to the full logit minus bias.
struct FeatureEffects {
    struct Effect: Identifiable {
        let id: SMSFeatures.Family
        let delta: Double
    }
    let intercept: Double
    let effects: [Effect]
    var reconstructed: Double {
        1 / (1 + exp(-(intercept + effects.reduce(0) { $0 + $1.delta })))
    }

    static func measure(_ message: String, expected: Double) -> FeatureEffects? {
        guard let model = SpamModel.bundled else { return nil }
        var owners = [Int: SMSFeatures.Family]()
        for family in SMSFeatures.Family.allCases where family != .shared {
            for index in SMSFeatures.indices(message, family: family) {
                owners[index] = owners[index] == nil ? family : .shared
            }
        }
        let total = owners.count
        guard let bias = SpamModel.logit(model, indices: [], total: total) else { return nil }
        var effects = [Effect]()
        for family in SMSFeatures.Family.allCases {
            let indices = owners.compactMap { $0.value == family ? $0.key : nil }
            if indices.isEmpty { continue }
            guard let value = SpamModel.logit(model, indices: indices, total: total) else { return nil }
            effects.append(Effect(id: family, delta: value - bias))
        }
        let result = FeatureEffects(intercept: bias, effects: effects.sorted { abs($0.delta) > abs($1.delta) })
        return abs(result.reconstructed - expected) < 0.000001 ? result : nil
    }
}
