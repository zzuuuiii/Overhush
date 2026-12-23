import SwiftUI

struct SettingsView: View {
    @ObservedObject var model: Model
    /// The window follows the height of the content, which grows while a hint is showing.
    var onHeightChange: (CGFloat) -> Void = { _ in }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Color.clear.frame(height: 46)
            Text("Overhush")
                .font(.system(size: 17, weight: .semibold))
                .padding(.leading, 20)
                .padding(.bottom, 14)
            VStack(alignment: .leading, spacing: 22) {
                if !model.isAllowed { permissions }
                indicator
                SettingsSection {
                    ToggleRow(L("Bei der Anmeldung starten", "Start at Login"),
                              isOn: Binding(get: { model.opensAtLogin }, set: { model.setOpensAtLogin($0) }))
                    ToggleRow(L("Automatisch aktualisieren", "Update Automatically"), isOn: $model.updatesAutomatically)
                }
                if model.isAllowed { permissions }
            }
            .padding(.top, 4)
            .padding(.horizontal, 20)
            .padding(.bottom, 24)
        }
        .fixedSize(horizontal: false, vertical: true)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { onHeightChange($0) }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(SettingsTheme.contentBackdrop)
        .background(SettingsBackdrop().ignoresSafeArea())
        .ignoresSafeArea()
    }

    private var indicator: some View {
        SettingsSection(
            L("In der Menüleiste anzeigen", "Show in Menu Bar"),
            info: L("macOS zeigt hier, welche Apps gerade deinen Mac steuern. Blendest du das aus, siehst du auch nicht mehr, wenn eine App es tut, der du nicht vertraust. Welche Apps es dürfen, steht unter „Datenschutz & Sicherheit“ in den Systemeinstellungen.",
                    "macOS shows which apps are controlling your Mac. If you hide it, you also won’t notice when an app you don’t trust does. System Settings lists the allowed apps under Privacy & Security."),
            note: model.failed ? L("macOS hat die Änderung nicht übernommen. Vielleicht unterstützt Overhush diese Version noch nicht.",
                                   "macOS didn’t accept the change. Overhush may not support this version yet.") : nil
        ) {
            ChoiceRow(L("Nichts", "Nothing"), value: .nothing, model: model) { EmptyView() }
            ChoiceRow(L("Nur das Symbol", "Icon Only"), value: .icon, model: model) {
                IndicatorGlyph().foregroundStyle(.primary)
            }
            ChoiceRow(L("Live-Aktivität", "Live Activity"), value: .liveActivity, model: model) {
                IndicatorPill()
            }
        }
        .disabled(!model.isAllowed)
    }

    private var permissions: some View {
        SettingsSection(
            L("Berechtigungen", "Permissions"),
            note: model.isAllowed ? nil : L("Overhush ändert nur diese zwei Einstellungen von macOS.",
                                            "Overhush changes only these two macOS settings.")
        ) {
            PermissionRow(title: L("Menüleiste", "Menu Bar"), isAllowed: model.menuBarAllowed) { model.requestAccess() }
            PermissionRow(title: L("Live-Aktivitäten", "Live Activities"), isAllowed: model.liveActivitiesAllowed) {
                model.requestAccess()
            }
        }
    }
}

private struct PermissionRow: View {
    let title: String
    let isAllowed: Bool
    let allow: () -> Void

    var body: some View {
        SettingsRow(title) {
            if isAllowed {
                Text(L("Erlaubt", "Allowed")).font(.system(size: 13)).foregroundStyle(.secondary)
            } else {
                Button(L("Erlauben …", "Allow…"), action: allow).buttonStyle(GrayButtonStyle())
            }
        }
    }
}

/// One of the three choices, with a sample of what the menu bar then shows.
private struct ChoiceRow<Sample: View>: View {
    let title: String
    let value: Indicator
    @ObservedObject var model: Model
    let sample: Sample
    @State private var isHovering = false

    init(_ title: String, value: Indicator, model: Model, @ViewBuilder sample: () -> Sample) {
        self.title = title
        self.value = value
        self.model = model
        self.sample = sample()
    }

    var body: some View {
        let isSelected = model.indicator == value
        Button { model.indicator = value } label: {
            HStack(spacing: 9) {
                Image(systemName: "checkmark")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Color.accentColor)
                    .opacity(isSelected ? 1 : 0)
                    .frame(width: 14)
                Text(title).font(.system(size: 13.5))
                Spacer(minLength: 8)
                sample.accessibilityHidden(true)
            }
            .padding(.horizontal, SettingsTheme.rowPadding)
            .frame(height: SettingsTheme.rowHeight)
            .background(Color.primary.opacity(isHovering ? 0.04 : 0))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isHovering = $0 }
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// The Live Activity as macOS draws it.
struct IndicatorPill: View {
    var body: some View {
        HStack(spacing: 14) {
            IndicatorGlyph().foregroundStyle(Color(red: 0.2, green: 0.5, blue: 0.98))
            Text(verbatim: "3").font(.system(size: 13, weight: .medium)).foregroundStyle(.white)
        }
        .padding(.horizontal, 10)
        .frame(height: 24)
        .background(Capsule().fill(.black))
    }
}

/// Stacked layers with a pointer, like the symbol macOS uses for the indicator.
struct IndicatorGlyph: View {
    private var pointer: some View {
        Image(systemName: "cursorarrow").font(.system(size: 9.5, weight: .bold)).offset(x: 0.5, y: 1.5)
    }

    var body: some View {
        Image(systemName: "square.stack.3d.up.fill")
            .font(.system(size: 14))
            .mask {
                ZStack(alignment: .bottomTrailing) {
                    Rectangle()
                    // The pointer in eight directions cuts an even gap around it.
                    ForEach(0..<8) { step in
                        let angle = Double(step) * .pi / 4
                        pointer.offset(x: 1.1 * cos(angle), y: 1.1 * sin(angle)).blendMode(.destinationOut)
                    }
                }
                .compositingGroup()
            }
            .overlay(alignment: .bottomTrailing) { pointer }
            // The pointer sticks out at the bottom: center what is visible, not the layers alone.
            .offset(y: -1.5)
    }
}
