import SwiftUI

/// Today's three goals, with what each one pays.
struct DailyGoalsView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.palette) private var palette

    var body: some View {
        let daily = model.today
        VStack(spacing: 12) {
            HStack {
                Text(model.t("daily.title")).font(.rounded(18, .heavy)).foregroundStyle(palette.text)
                Spacer()
                if daily.streak > 0 {
                    Label(model.t("daily.streak", daily.streak), systemImage: "flame.fill")
                        .font(.rounded(13, .bold))
                        .foregroundStyle(palette.primary)
                }
            }
            ForEach(daily.goals) { goal in row(goal, daily) }
            Text(model.t(daily.isFull ? "daily.done" : "daily.bonus"))
                .font(.rounded(14, .medium))
                .foregroundStyle(palette.textDim)
                .multilineTextAlignment(.center)
                .padding(.top, 4)
        }
    }

    private func row(_ goal: DailyGoal, _ daily: DailyProgress) -> some View {
        let done = daily.isDone(goal)
        return HStack(spacing: 14) {
            Image(systemName: goal.symbol)
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(done ? .white : palette.primary)
                .frame(width: 48, height: 48)
                .background(done ? AnyShapeStyle(palette.warmGradient) : AnyShapeStyle(palette.surfaceRaised),
                            in: RoundedRectangle(cornerRadius: 15, style: .continuous))
            VStack(alignment: .leading, spacing: 6) {
                Text(model.t("goal.\(goal.rawValue)")).font(.rounded(16, .bold)).foregroundStyle(palette.text)
                ProgressView(value: Double(daily.count(goal)), total: Double(goal.target))
                    .tint(done ? palette.success : palette.primary)
                    .accessibilityHidden(true)
                HStack {
                    Text(model.t("daily.progress", daily.count(goal), goal.target))
                    Spacer()
                    Text(model.t("daily.reward", DailyGoal.reward))
                }
                .font(.rounded(12, .semibold))
                .foregroundStyle(palette.textDim)
            }
            if done { Image(systemName: "checkmark.seal.fill").foregroundStyle(palette.success) }
        }
        .card(padding: 12)
        .accessibilityElement(children: .combine)
    }
}
