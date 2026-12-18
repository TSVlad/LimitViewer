import SwiftUI

/// One limit window: the share left, a bar, the credits and the reset time.
struct LimitWindowCard: View {
    @Environment(\.locale) private var locale
    @Environment(\.strings) private var strings
    let window: LimitWindow
    let now: Date

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text(window.kind.title(bundle: strings))
                    .font(.subheadline.weight(.semibold))
                Spacer()
                Text(verbatim: "\(window.remainingPercent)%")
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(levelColor)
            }
            ProgressView(value: window.remainingFraction)
                .tint(levelColor)
            HStack {
                Text(leftText)
                Spacer()
                Text(usedText)
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            if let resetAt = window.resetAt {
                Text(resetText(resetAt))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.quaternary, in: .rect(cornerRadius: 10))
    }

    /// Yellow at 20% left and less, red at 5% and less.
    private var levelColor: Color {
        switch window.remainingPercent {
        case ...5: .red
        case ...20: .yellow
        default: .accentColor
        }
    }

    private var leftText: String {
        String(
            format: String(localized: "Left %1$@ of %2$@", bundle: strings),
            window.remaining.formatted(.number.locale(locale)),
            window.limit.formatted(.number.locale(locale))
        )
    }

    private var usedText: String {
        String(format: String(localized: "Used %@", bundle: strings), window.used.formatted(.number.locale(locale)))
    }

    private func resetText(_ resetAt: Date) -> String {
        let countdown = LimitTimeText.countdown(until: resetAt, now: now, bundle: strings, locale: locale)
        // A snapshot can outlive its reset time while the app was not running.
        guard resetAt > now else { return countdown }
        return String(
            format: String(localized: "Resets in %1$@ · %2$@", bundle: strings),
            countdown,
            LimitTimeText.absolute(resetAt, locale: locale)
        )
    }
}

#Preview("Five hours") {
    LimitWindowCard(window: PreviewSamples.snapshot.window(.fiveHour)!, now: .now)
        .padding()
}

#Preview("Week") {
    LimitWindowCard(window: PreviewSamples.snapshot.window(.weekly)!, now: .now)
        .padding()
}

#Preview("Low") {
    LimitWindowCard(window: PreviewSamples.lowSnapshot.window(.fiveHour)!, now: .now)
        .padding()
}
