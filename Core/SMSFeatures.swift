import Foundation
import CoreML

enum SMSFeatures {
    static let width = 8192

    // FNV-1a with wrapping UInt32 matches MLTraining/features.py exactly.
    private static func bucket<S: Sequence>(_ prefix: UInt8, _ bytes: S) -> Int where S.Element == UInt8 {
        var hash = (UInt32(2166136261) ^ UInt32(prefix)) &* 16777619
        for byte in bytes { hash = (hash ^ UInt32(byte)) &* 16777619 }
        return Int(hash % UInt32(width - 4))
    }

    enum Family: String, CaseIterable {
        case word = "Words", pair = "Word pairs", character = "Character sequences"
        case url = "Web address markers", shared = "Shared hash buckets"
    }

    static func indices(_ text: String, family: Family? = nil) -> [Int] {
        let raw: [UInt8] = text.utf8.prefix(2048).map { (65...90).contains($0) ? $0 + 32 : $0 }
        var clean = [UInt8]()
        for byte in raw {
            if (97...122).contains(byte) { clean.append(byte) }
            else if (48...57).contains(byte) {
                if clean.last != 48 { clean.append(48) }
            } else if !clean.isEmpty && clean.last != 32 { clean.append(32) }
        }
        if clean.last == 32 { clean.removeLast() }
        var active = Set<Int>()
        let words = clean.split(separator: 32)
        if family == nil || family == .word {
            for word in words { active.insert(bucket(119, word)) }
        }
        for (first, second) in zip(words, words.dropFirst()) where family == nil || family == .pair {
            active.insert(bucket(98, clean[first.startIndex..<second.endIndex]))
        }
        for n in [3, 4] where clean.count >= n && (family == nil || family == .character) {
            for i in 0...(clean.count - n) { active.insert(bucket(99, clean[i..<(i+n)])) }
        }
        let ascii = String(decoding: raw, as: UTF8.self)
        for (i, marker) in ["http://", "https://", "www.", ".com"].enumerated() where (family == nil || family == .url) && ascii.contains(marker) {
            active.insert(width - 4 + i)
        }
        return active.sorted()
    }
}

struct SpamPrediction {
    let probability: Double
    var confidence: Double { max(probability, 1 - probability) }
    var predicted: MessageCategory { probability >= 0.5 ? .junk : .legitimate }
}

enum SpamModel {
    static let bundled: MLModel? = {
        guard let url = Bundle.main.url(forResource: "Risk", withExtension: "mlmodelc"),
              let model = try? MLModel(contentsOf: url),
              model.modelDescription.metadata[.versionString] as? String == ModelDefaults.version else { return nil }
        return model
    }()

    static func predict(_ text: String, model: MLModel? = bundled) -> SpamPrediction? {
        guard let model else { return nil }
        let active = SMSFeatures.indices(text)
        guard !active.isEmpty,
              let value = logit(model, indices: active, total: active.count) else { return nil }
        return SpamPrediction(probability: 1 / (1 + exp(-value)))
    }

    static func logit(_ model: MLModel, indices: [Int], total: Int) -> Double? {
        guard total > 0 else { return nil }
        do {
            let vector = try MLMultiArray(shape: [NSNumber(value: SMSFeatures.width)], dataType: .double)
            vector.withUnsafeMutableBufferPointer(ofType: Double.self) { buffer, _ in
                buffer.initialize(repeating: 0)
                let weight = 1 / sqrt(Double(total))
                for index in indices { buffer[index] = weight }
            }
            let input = try MLDictionaryFeatureProvider(dictionary: ["features": MLFeatureValue(multiArray: vector)])
            let result = try model.prediction(from: input)
            guard let output = result.featureValue(for: "logit"), output.type == .double,
                  output.doubleValue.isFinite else { return nil }
            return output.doubleValue
        } catch { return nil }
    }
}
