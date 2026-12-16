import SwiftUI

/// The eight adult forms: the ones already raised, and a hint for the rest.
struct FormsGrid: View {
    @Environment(AppModel.self) private var model
    @Environment(\.palette) private var palette

    var body: some View {
        let found = model.save.forms
        VStack(spacing: 14) {
            Text(model.t("album.formsFound", AdultForm.allCases.filter { found[$0.rawValue] != nil }.count, AdultForm.allCases.count))
                .font(.rounded(15, .bold))
                .foregroundStyle(palette.primary)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 14, alignment: .top)], spacing: 14) {
                ForEach(AdultForm.allCases) { card($0, known: found[$0.rawValue] != nil) }
            }
        }
        .transition(.opacity)
    }

    private func card(_ form: AdultForm, known: Bool) -> some View {
        VStack(spacing: 8) {
            Canvas { ctx, size in
                PetRenderer.draw(&ctx, in: size, look: .of(stage: .adult, form: form), pose: .still(for: .happy), hat: nil)
            }
            // Undiscovered forms only show their outline.
            .colorMultiply(known ? .white : .black)
            .brightness(!known && palette.isDark ? 1 : 0)
            .opacity(known ? 1 : (palette.isDark ? 0.2 : 0.3))
            .frame(height: 110)
            .frame(maxWidth: .infinity)
            .background(palette.surfaceRaised, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(alignment: .topTrailing) {
                if form.isRare {
                    Image(systemName: "sparkles").font(.system(size: 17, weight: .semibold)).foregroundStyle(palette.primary).padding(8)
                        .accessibilityLabel(Text(model.t("evolution.rare")))
                }
            }
            Text(model.t(known ? "form.\(form.rawValue)" : "album.unknownForm"))
                .font(.rounded(16, .heavy))
                .foregroundStyle(known ? palette.text : palette.textDim)
            Text(model.t("form.\(form.rawValue).\(known ? "trait" : "hint")"))
                .font(.rounded(12, .medium))
                .foregroundStyle(palette.textDim)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
        .card(padding: 12)
        .accessibilityElement(children: .combine)
    }
}
