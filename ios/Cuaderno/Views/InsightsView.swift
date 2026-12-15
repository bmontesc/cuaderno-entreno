import SwiftUI

/// Insights: tarjetas automáticas (rules.json) y los textos del coach.
struct InsightsView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        Text("Insights").font(Theme.display(30))
        let cards = Insights.all(model.data, today: model.today)
        if cards.isEmpty {
            Text("Nada que destacar por ahora. Las tarjetas salen solas cuando algo se sale de tus reglas (rules.json).")
                .foregroundStyle(Theme.muted)
        }
        ForEach(cards) { InsightCard(insight: $0) }
        let coach = model.data.coachTexts
        if !coach.isEmpty {
            Text("Del coach").font(Theme.display(24)).padding(.top, 8)
            ForEach(coach) { MarkdownText(text: $0.text).card() }
        }
    }
}

private struct InsightCard: View {
    var insight: Insight

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: symbol).font(.title2).foregroundStyle(color).frame(width: 30)
            VStack(alignment: .leading, spacing: 4) {
                Text(insight.title).font(Theme.display(20))
                Text(insight.text).font(.subheadline)
            }
        }
        .card()
        .overlay(alignment: .leading) { Rectangle().fill(color).frame(width: 4).clipShape(.rect(cornerRadius: 2)) }
    }

    private var symbol: String {
        switch insight.level {
        case .good: "star.fill"
        case .info: "info.circle.fill"
        case .warn: "exclamationmark.triangle.fill"
        }
    }

    private var color: Color {
        switch insight.level {
        case .good: Theme.done
        case .info: Theme.accent
        case .warn: Theme.warn
        }
    }
}
