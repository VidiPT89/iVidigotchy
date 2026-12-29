import SwiftData
import SwiftUI

/// iPad and landscape companion: detailed needs, the pet's card and the
/// latest journal lines, so the extra space tells you more.
struct SidePanel: View {
    @Environment(AppModel.self) private var model
    @Environment(\.palette) private var palette
    @Query(sort: \JournalEntry.date, order: .reverse) private var journal: [JournalEntry]

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                VStack(spacing: 12) {
                    ForEach(NeedKind.allCases) { kind in
                        NeedBar(kind: kind, value: model.pet.needs[kind])
                    }
                }
                .card()

                StatusDetails().card()

                VStack(alignment: .leading, spacing: 10) {
                    Label(model.t("album.journal"), systemImage: "book.closed.fill")
                        .font(.rounded(16, .bold))
                        .foregroundStyle(palette.text)
                    let recent = journal.filter { $0.petID == model.pet.id }.prefix(5)
                    if recent.isEmpty {
                        Text(model.t("album.emptyJournal"))
                            .font(.rounded(13, .regular))
                            .foregroundStyle(palette.textDim)
                    }
                    ForEach(Array(recent)) { entry in
                        HStack(alignment: .top, spacing: 8) {
                            Image(systemName: entry.symbol).foregroundStyle(palette.primary).frame(width: 20)
                                .accessibilityHidden(true)
                            Text(model.journalText(entry))
                                .font(.rounded(13, .medium))
                                .foregroundStyle(palette.text)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .card()
            }
            .padding(.vertical, 8)
        }
        .scrollIndicators(.hidden)
    }
}

struct NeedBar: View {
    let kind: NeedKind
    let value: Double
    @Environment(AppModel.self) private var model
    @Environment(\.palette) private var palette

    var body: some View {
        let color = kind == .discipline ? palette.accent : palette.needColor(value)
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Image(systemName: kind.symbol).foregroundStyle(color).frame(width: 20)
                Text(model.t("need.\(kind.rawValue)")).font(.rounded(14, .semibold)).foregroundStyle(palette.text)
                Spacer()
                Text("\(Int(value))").font(.rounded(14, .bold)).monospacedDigit().foregroundStyle(palette.textDim)
                    .contentTransition(.numericText(value: value))
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(palette.text.opacity(0.08))
                    Capsule().fill(LinearGradient(colors: [color.opacity(0.7), color], startPoint: .leading, endPoint: .trailing))
                        .frame(width: max(8, geo.size.width * value / 100))
                }
            }
            .frame(height: 8)
            .animation(.spring(response: 0.6, dampingFraction: 0.8), value: value)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(model.t("a11y.need", model.t("need.\(kind.rawValue)"), Int(value))))
    }
}

/// Age, weight, form and upbringing at a glance.
struct StatusDetails: View {
    @Environment(AppModel.self) private var model
    @Environment(\.palette) private var palette

    var body: some View {
        let pet = model.pet
        VStack(alignment: .leading, spacing: 10) {
            row("status.age", model.duration(pet.age), "clock.fill")
            row("status.stage", model.t("stage.\(pet.stage.rawValue)"), "leaf.fill")
            row("status.form", pet.form.map { model.t("form.\($0.rawValue)") } ?? model.t("status.unknownForm"), "sparkles")
            row("status.weight", model.t("status.weightValue", Int(pet.upbringing.weight)), "scalemass.fill")
            if pet.stage != .egg {
                row("status.favorite", "\(pet.favoriteFood.emoji) \(model.t("food.\(pet.favoriteFood.rawValue)"))", "heart.fill")
            }
            if pet.generation > 1 { row("status.generation", "\(pet.generation)", "figure.2.and.child.holdinghands") }
            if let heritage = pet.heritage {
                row("status.heritage", model.t("form.\(heritage.rawValue)"), "paintpalette.fill")
            }
            row("status.mistakes", "\(pet.upbringing.careMistakes)", "exclamationmark.triangle.fill")
            row("need.discipline", "\(Int(pet.needs.discipline))", "star.fill")
            if let note {
                Text(note)
                    .font(.rounded(13, .medium))
                    .foregroundStyle(palette.textDim)
                    .padding(.top, 4)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// What its form is like or, while growing up, how the upbringing is
    /// going, in the same words as the hints in the album.
    private var note: String? {
        let pet = model.pet
        if let form = pet.form { return model.t("form.\(form.rawValue).trait") }
        guard pet.stage == .child || pet.stage == .teen else { return nil }
        return model.t("status.path", model.t("form.\(pet.upbringing.adultForm().rawValue).hint"))
    }

    private func row(_ key: String, _ value: String, _ symbol: String) -> some View {
        HStack {
            Image(systemName: symbol).foregroundStyle(palette.primary).frame(width: 22)
                .accessibilityHidden(true)
            Text(model.t(key)).font(.rounded(14, .medium)).foregroundStyle(palette.textDim)
            Spacer()
            Text(value).font(.rounded(15, .bold)).foregroundStyle(palette.text)
        }
        .accessibilityElement(children: .combine)
    }
}

struct StatusCardView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.palette) private var palette
    @Environment(\.dismiss) private var dismiss
    @State private var renaming = false
    @State private var newName = ""

    var body: some View {
        let pet = model.pet
        ZStack {
            palette.backdrop
            ScrollView {
                VStack(spacing: 8) {
                    SheetHeader(title: model.t("status.title")) { dismiss() }
                    HStack(spacing: 16) {
                        PetView(stage: pet.stage, form: pet.form, mood: pet.mood, heritage: pet.heritage, hat: model.household.hat)
                            .frame(width: 110, height: 110)
                            .background(palette.surfaceRaised, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 8) {
                                Text(pet.name).font(.rounded(26, .heavy)).foregroundStyle(palette.text)
                                    .lineLimit(1).minimumScaleFactor(0.6)
                                Button {
                                    newName = pet.name
                                    renaming = true
                                } label: {
                                    Image(systemName: "pencil.circle.fill")
                                        .font(.system(size: 24))
                                        .foregroundStyle(palette.primary)
                                }
                                .buttonStyle(.pressable)
                                .accessibilityLabel(Text(model.t("status.rename")))
                            }
                            Text(model.t("mood.\(pet.mood.rawValue)"))
                                .font(.rounded(15, .semibold)).foregroundStyle(palette.primary)
                        }
                        Spacer()
                    }
                    .padding(.horizontal, 20)
                    StatusDetails().card().padding(.horizontal, 20)
                    SharePetButton().padding(.top, 8)
                }
                .padding(.bottom, 20)
            }
        }
        .alert(model.t("status.rename"), isPresented: $renaming) {
            TextField(model.t("onboarding.namePlaceholder"), text: $newName)
                .textInputAutocapitalization(.words)
            Button(model.t("common.cancel"), role: .cancel) {}
            Button(model.t("common.save")) { model.rename(to: newName) }
        }
    }
}
