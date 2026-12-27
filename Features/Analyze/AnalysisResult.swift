import SwiftUI

struct AnalysisResult: View {
    let report: ClassificationEngine.Report
    let message: String
    @State private var expanded = false
    private var decision: Decision { report.decision }

    var body: some View {
        Notice(symbol: decision.reason == .unwanted ? "line.3.horizontal.decrease.circle" : decision.junk ? "exclamationmark.triangle.fill" : "info.circle",
               title: decision.title, detail: decision.explanation,
               color: decision.junk ? .orange : .blue)
        VStack(alignment: .leading, spacing: 5) {
            Text("Recommended action").font(.headline)
            Text(decision.recommendation)
            Text("Manual checks don’t move or delete messages.").font(.footnote).foregroundStyle(.secondary)
        }
        if let probability = report.spamProbability {
            LabeledContent("Estimated spam", value: probability.formatted(.percent.precision(.fractionLength(1))))
            Text("Based on a historical SMS dataset. This estimate is separate from personal rules and phishing risk.")
                .font(.footnote).foregroundStyle(.secondary)
        } else {
            Text("Spam estimate unavailable. Only rules and safety checks apply.").font(.footnote)
        }
        if let risk = decision.phishing { PhishingDetails(assessment: risk) }
        VStack(alignment: .leading, spacing: 10) {
            Text("Matched rules").font(.headline)
            if report.matches.isEmpty && report.listMatches.isEmpty {
                Text("No personal rules matched.").foregroundStyle(.secondary)
            }
            ForEach(report.listMatches, id: \.self) { kind in
                let used = (kind == .trust && decision.reason == .trustedSender) ||
                    (kind == .block && decision.reason == .blockedSender) ||
                    (kind == .phrase && decision.reason == .phrase)
                LabeledContent(kind.title, value: used ? "Applied" : "Overridden")
            }
            ForEach(report.matches) { rule in
                VStack(alignment: .leading, spacing: 4) {
                    LabeledContent(rule.name, value: rule.id == decision.ruleID ? "Applied" : "Overridden")
                    Text(rule.action.rawValue).font(.subheadline)
                    if rule.id == decision.ruleID {
                        ForEach(rule.conditions.filter { decision.conditionIDs.contains($0.id) }) { item in
                            Text("• " + item.field.rawValue + (item.value.isEmpty ? "" : " · " + item.value))
                                .font(.footnote).privacySensitive()
                        }
                    }
                }
            }
        }.privacySensitive()
        DisclosureGroup("Technical details", isExpanded: $expanded) {
            if expanded { TechnicalDetails(report: report, message: message) }
        }
    }
}

private struct TechnicalDetails: View {
    let report: ClassificationEngine.Report
    let message: String
    @State private var effects: FeatureEffects?
    @State private var finished = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(report.reasonCodes, id: \.self) { code in
                VStack(alignment: .leading, spacing: 3) {
                    Text(code.source.rawValue + " · " + code.rawValue).font(.caption.monospaced())
                    Text(code.summary)
                }
            }
            if let cutoff = report.modelCutoff {
                LabeledContent("Applied spam cutoff", value: cutoff.formatted(.percent))
            }
            if report.spamProbability != nil {
                LabeledContent("Model", value: report.modelVersion)
                Text("Model contributions").font(.headline)
                Text("Positive values raise the spam estimate. Negative values lower it. These are changes in log odds, not percentage points. A rule can override the model.")
                if let effects {
                    LabeledContent("Starting value", value: effects.intercept.formatted(.number.precision(.fractionLength(3))))
                    ForEach(effects.effects) { effect in
                        LabeledContent(effect.id.rawValue, value: String(format: "%+.3f", effect.delta))
                    }
                    Text("Shared buckets contain several kinds of patterns. Individual words can’t be identified reliably.")
                } else if finished {
                    Text("Feature contributions unavailable.")
                } else { ProgressView("Measuring feature contributions…") }
                if message.utf8.count > 2048 { Text("The model used the first 2,048 bytes.") }
            }
        }.font(.subheadline).padding(.vertical, 8)
        .task {
            guard let probability = report.spamProbability else { return }
            let measured = await Task.detached(priority: .userInitiated) { [message] in
                FeatureEffects.measure(message, expected: probability)
            }.value
            guard !Task.isCancelled else { return }
            effects = measured
            finished = true
        }
    }
}
