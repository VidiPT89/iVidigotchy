import SwiftUI

/// A picture of the pet to send to friends. Drawn on the device, and only
/// shared when the player picks where.
struct ShareCard: View {
    let pet: PetState
    let hat: String?
    let title: String
    let subtitle: String

    var body: some View {
        VStack(spacing: 14) {
            Canvas { ctx, size in
                PetRenderer.draw(&ctx, in: size, look: .of(stage: pet.stage, form: pet.form, heritage: pet.heritage),
                                 pose: .still(for: .happy), hat: hat)
            }
            .frame(width: 300, height: 300)
            Text(pet.name).font(.system(size: 44, weight: .heavy, design: .rounded))
            Text(title).font(.system(size: 22, weight: .bold, design: .rounded))
            Text(subtitle).font(.system(size: 17, weight: .semibold, design: .rounded)).opacity(0.8)
            Text("iVidigotchy").font(.system(size: 15, weight: .heavy, design: .rounded)).opacity(0.65).padding(.top, 8)
        }
        .foregroundStyle(Color(hex: 0x3A2205))
        .lineLimit(1)
        .minimumScaleFactor(0.6)
        .padding(28)
        .frame(width: 400, height: 540)
        .background(LinearGradient(colors: [Color(hex: 0xFFF1C9), Color(hex: 0xFFC65A)], startPoint: .top, endPoint: .bottom))
    }
}

/// Renders the card once, then offers the system share sheet.
struct SharePetButton: View {
    @Environment(AppModel.self) private var model
    @Environment(\.palette) private var palette
    @State private var image: Image?

    var body: some View {
        let pet = model.pet
        // A stack, not a Group: an empty Group would never start the task.
        ZStack {
            Color.clear.frame(width: 1, height: 44)
            if let image {
                ShareLink(item: image, preview: SharePreview(pet.name, image: image)) {
                    Label(model.t("share.button"), systemImage: "square.and.arrow.up")
                        .font(.rounded(16, .bold))
                        .foregroundStyle(palette.primary)
                        .padding(.horizontal, 22)
                        .padding(.vertical, 12)
                        .background(palette.primary.opacity(0.14), in: Capsule())
                }
                .buttonStyle(.pressable)
            }
        }
        .task(id: "\(pet.name)-\(pet.stage.rawValue)-\(model.language.rawValue)") { render() }
    }

    private func render() {
        let pet = model.pet
        let title = pet.form.map { model.t("form.\($0.rawValue)") } ?? model.t("stage.\(pet.stage.rawValue)")
        let renderer = ImageRenderer(content: ShareCard(pet: pet, hat: model.household.hat, title: title,
                                                        subtitle: model.t("share.age", model.duration(pet.age))))
        renderer.scale = 3
        image = renderer.uiImage.map(Image.init(uiImage:))
    }
}
