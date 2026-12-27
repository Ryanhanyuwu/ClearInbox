import SwiftUI

struct Notice: View {
    @ScaledMetric(relativeTo: .title3) private var iconSize: CGFloat = 42
    @Environment(\.dynamicTypeSize) private var typeSize
    let symbol: String
    let title: String
    let detail: String
    var color: Color = .blue

    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 14))
        layout {
            Image(systemName: symbol)
                .font(.title3.weight(.semibold))
                .foregroundStyle(color)
                .frame(width: iconSize, height: iconSize)
                .background(color.opacity(0.12), in: RoundedRectangle(cornerRadius: 13))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 5) {
                Text(title).font(.headline)
                Text(detail).font(.subheadline).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 6)
        .accessibilityElement(children: .combine)
    }
}

struct PrimaryAction: View {
    let title: String
    let symbol: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label(title, systemImage: symbol)
                .font(.headline).fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, minHeight: 44)
        }
        .buttonStyle(.borderedProminent).controlSize(.large)
    }
}

struct EmptyPanel: View {
    let symbol: String
    let title: String
    let detail: String
    var body: some View {
        ContentUnavailableView(title, systemImage: symbol, description: Text(detail))
            .padding(.vertical, 8)
    }
}

struct Working: View {
    let title: String
    var body: some View {
        ProgressView { Text(title) }.frame(maxWidth: .infinity).padding()
    }
}

struct PhishingDetails: View {
    let assessment: PhishingAssessment

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Phishing risk · \(assessment.level.rawValue) (\(assessment.score)/100)",
                  systemImage: assessment.level == .high ? "exclamationmark.shield" : "shield")
                .font(.headline)
            Text("Risk guidance · " + assessment.recommendation.rawValue)
                .font(.subheadline)
            if assessment.indicators.isEmpty {
                Text("No recognized warning signs.").font(.footnote)
            }
            ForEach(assessment.indicators, id: \.self) { indicator in
                Text("• " + indicator.explanation).font(.footnote)
            }
            if assessment.truncated {
                Text("Some text or links exceeded the scan limit.").font(.footnote.bold())
            }
            Text("These signals don’t confirm fraud or prove safety. No links were opened.")
                .font(.footnote).foregroundStyle(.secondary)
        }.padding(.vertical, 5)
    }
}
