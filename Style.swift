// Settings building blocks.
import SwiftUI
import AppKit

// MARK: Settings window
//
// Custom building blocks instead of the system form, so the window looks the same on every
// macOS version: gray surface, on it cards with rows and
// thin separator lines, short headings, elongated switches, plain
// selection menus with ⌃⌄. 

enum SettingsTheme {
    // Dark: own colors. Light: macOS system colors, so contrasts,
    // surfaces and lines look like in Apple's own windows. Sidebar and content
    // sit slightly translucent over the desktop, cards and selection lists too,
    // but clearly less so (see `cardOpacity`).
    /// Opacity of sidebar and content over the desktop (dark). Translucent, but text and
    /// cards stay calm on any background.
    static let backdropOpacity = 0.48
    /// Sidebar and content over the desktop . Dark as before at 64 % opaque;
    /// light as in Apple's apps: sidebar slightly translucent, content almost opaque, so
    /// a dark desktop does not dull the light surface to gray
    /// Resolve light only at draw time: `withAlphaComponent` on a system color otherwise
    /// pins it to the appearance at launch, and in light mode the background stayed dark.
    /// Light is about as translucent as dark.
    static let sidebarBackdrop = dynamic(dark: rgb(0.161, 0.165, 0.169, backdropOpacity),
                                         light: systemColor(.windowBackgroundColor, alpha: 0.58))
    static let contentBackdrop = dynamic(dark: rgb(0.192, 0.196, 0.2, backdropOpacity),
                                         light: systemColor(.windowBackgroundColor, alpha: 0.66))
    /// Opacity of the cards. They sit on the content, which itself is 64 % opaque: at 50 %
    /// about 18 % of the desktop shows through a card, 36 % next to it. Visibly
    /// translucent, but clearly less than the background.
    static let cardOpacity = 0.40
    /// Selection lists sit directly over the (blurred) desktop: somewhat more see-through
    /// than the cards, but less than the background
    static let menuOpacity = 0.72
    /// Cards. Dark is lighter than the content beneath, (content 85, card 94 of 255).
    /// Light (content 230, card 244): slightly gray instead of pure white, same see-through
    /// Dark is a hint of white instead of a fixed gray: over a light desktop a fixed gray
    /// was as light as the background and the card edges disappeared. White on top is
    /// lighter than its surroundings on any background
    static let card = dynamic(dark: NSColor.white.withAlphaComponent(0.075),
                              light: rgb(0.97, 0.97, 0.97, 0.78))
    /// Surface of the selection lists
    static let menu = dynamic(dark: rgb(0.184, 0.188, 0.188, menuOpacity),
                              light: systemColor(.controlBackgroundColor, alpha: 0.9))
    /// Opaque, for surfaces above other content (raised row while reordering)
    static let cardSolid = dynamic(dark: rgb(0.227, 0.231, 0.231), light: rgb(0.96, 0.96, 0.96))
    /// Highlighted row of the selection lists
    static let selectedRow = dynamic(dark: rgb(0.212, 0.212, 0.216), light: .unemphasizedSelectedContentBackgroundColor)
    /// Selected sidebar entry: a hint of white (light: black) instead of a fixed
    /// gray. The fixed gray was as light as the translucent sidebar on some desktops
    /// and barely visible; this way the selection is lighter (light: darker)
    /// than its surroundings on any background
    static let sidebarSelection = dynamic(dark: NSColor.white.withAlphaComponent(0.13),
                                          light: NSColor.black.withAlphaComponent(0.09))
    /// Border of the cards
    static let cardBorder = dynamic(dark: NSColor.white.withAlphaComponent(0.11), light: .separatorColor)
    /// Separator lines between rows, track of the sliders
    static let separator = dynamic(dark: NSColor.white.withAlphaComponent(0.09), light: .separatorColor)
    /// Vertical line between sidebar and content
    static let divider = dynamic(dark: rgb(0.247, 0.251, 0.255), light: .separatorColor)
    /// Switched-off switch, well of the sliders
    static let switchOff = dynamic(dark: rgb(0.255, 0.259, 0.259), light: .quaternaryLabelColor)
    /// Grid dots under the sliders
    static let tick = dynamic(dark: rgb(0.388, 0.388, 0.392), light: .tertiaryLabelColor)

    // Controls (dark unchanged, light with system colors)
    /// Knob of the switches and sliders: white in light, as in macOS
    static let knob = dynamic(dark: rgb(0.9, 0.9, 0.9), light: .white)
    static let knobOn = dynamic(dark: rgb(0.86, 0.91, 0.99), light: .white)
    static let sliderKnob = dynamic(dark: rgb(0.92, 0.92, 0.92), light: .white)
    /// Well of the segmented controls
    static let segmentTrough = dynamic(dark: NSColor.black.withAlphaComponent(0.18), light: .quaternaryLabelColor)
    /// Selected capsule of the segmented controls from macOS 26: dark in the color of the content on the right
    /// (a darker gray looked too heavy), white in light
    /// Dark clearly lighter than the well (`segmentWell`), otherwise the selection was not recognizable
    static let segmentChosen = dynamic(dark: NSColor.white.withAlphaComponent(0.24), light: .white)
    /// Well of the segmented controls from macOS 26: dark recessed, light gray as in Apple's apps
    static let segmentWell = dynamic(dark: NSColor.black.withAlphaComponent(0.16), light: NSColor.black.withAlphaComponent(0.06))
    /// Selected option of a segmented control: white in light, as in macOS
    static let segmentKnob = dynamic(dark: rgb(0.255, 0.259, 0.259), light: .controlColor)
    /// Gray buttons in light: white with a thin border like macOS buttons (for dark see GrayButtonStyle)
    static let buttonLight = Color(nsColor: .controlColor)
    static let buttonLightHover = Color(nsColor: rgb(0.96, 0.96, 0.96))
    static let buttonLightPressed = Color(nsColor: rgb(0.9, 0.9, 0.9))
    /// Border of the buttons: light only (dark without border as before)
    static let buttonBorder = dynamic(dark: .clear, light: .separatorColor)
    /// Keys (shortcut, key combination): dark recessed, light as a white key
    static let keyActive = dynamic(dark: NSColor.black.withAlphaComponent(0.42), light: .controlColor)
    static let keyInactive = dynamic(dark: NSColor.black.withAlphaComponent(0.24), light: .quaternaryLabelColor)
    static let keyHover = dynamic(dark: NSColor.black.withAlphaComponent(0.2),
                                  light: NSColor.black.withAlphaComponent(0.06))
    static let keyBorder = dynamic(dark: NSColor.white.withAlphaComponent(0.06), light: .separatorColor)
    static let keyBorderInactive = dynamic(dark: NSColor.white.withAlphaComponent(0.04), light: .clear)
    /// Shadow of the buttons: light only, as in macOS
    static let controlShadow = dynamic(dark: .clear, light: NSColor.black.withAlphaComponent(0.12))

    static let rowHeight: CGFloat = 45
    static let cardRadius: CGFloat = 11
    static let rowPadding: CGFloat = 12

    private static func rgb(_ r: Double, _ g: Double, _ b: Double, _ a: Double = 1) -> NSColor {
        NSColor(srgbRed: r, green: g, blue: b, alpha: a)
    }

    /// System color with its own opacity, resolved in the light appearance
    private static func systemColor(_ color: NSColor, alpha: CGFloat) -> NSColor {
        var resolved = color
        NSAppearance(named: .aqua)?.performAsCurrentDrawingAppearance {
            resolved = color.usingColorSpace(.sRGB) ?? color
        }
        return resolved.withAlphaComponent(alpha)
    }

    private static func dynamic(dark: NSColor, light: NSColor) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? dark : light
        })
    }
}

/// Section: heading (optionally with info and buttons), card, a hint below.
struct SettingsSection<Content: View, Trailing: View>: View {
    let title: String?
    var info: String?
    var note: String?
    var noteColor: Color = .secondary
    let trailing: () -> Trailing
    let content: Content

    init(_ title: String? = nil, info: String? = nil, note: String? = nil, noteColor: Color = .secondary,
         @ViewBuilder trailing: @escaping () -> Trailing,
         @ViewBuilder content: () -> Content) {
        self.title = title
        self.info = info
        self.note = note
        self.noteColor = noteColor
        self.trailing = trailing
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if title != nil || info != nil {
                SettingsHeader(title ?? "", info: info, trailing: trailing)
                    .padding(.horizontal, 8)
            }
            SettingsCard { content }
            if let note, !note.isEmpty {
                SectionNote(note, color: noteColor)
                    .padding(.horizontal, 8)
            }
        }
    }
}

extension SettingsSection where Trailing == EmptyView {
    init(_ title: String? = nil, info: String? = nil, note: String? = nil, noteColor: Color = .secondary,
         @ViewBuilder content: () -> Content) {
        self.init(title, info: info, note: note, noteColor: noteColor,
                  trailing: { EmptyView() }, content: content)
    }
}

/// Card with thin lines between the rows.
struct SettingsCard<Content: View>: View {
    let content: Content
    init(@ViewBuilder content: () -> Content) { self.content = content() }

    var body: some View {
        _VariadicView.Tree(DividedRows()) { content }
            .background(
                RoundedRectangle(cornerRadius: SettingsTheme.cardRadius, style: .continuous)
                    .fill(SettingsTheme.card)
            )
            .overlay(
                RoundedRectangle(cornerRadius: SettingsTheme.cardRadius, style: .continuous)
                    .strokeBorder(SettingsTheme.cardBorder, lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: SettingsTheme.cardRadius, style: .continuous))
    }
}

/// Puts a thin line between the rows of a card.
private struct DividedRows: _VariadicView_MultiViewRoot {
    func body(children: _VariadicView.Children) -> some View {
        let last = children.last?.id
        VStack(spacing: 0) {
            ForEach(children) { child in
                child
                if child.id != last {
                    Rectangle()
                        .fill(SettingsTheme.separator)
                        .frame(height: 1)
                }
            }
        }
    }
}

/// Row: label on the left (optionally with info), control on the right.
struct SettingsRow<Control: View>: View {
    let title: String
    var subtitle: String?
    var info: String?
    let control: Control

    init(_ title: String, subtitle: String? = nil, info: String? = nil, @ViewBuilder control: () -> Control) {
        self.title = title
        self.subtitle = subtitle
        self.info = info
        self.control = control()
    }

    var body: some View {
        HStack(spacing: 10) {
            HStack(spacing: 6) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                        .font(.system(size: 13.5))
                    if let subtitle {
                        Text(subtitle)
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                }
                if let info { InfoButton(info) }
            }
            Spacer(minLength: 8)
            control
        }
        .padding(.horizontal, SettingsTheme.rowPadding)
        .frame(minHeight: SettingsTheme.rowHeight)
    }
}

/// Row with switch.
struct ToggleRow: View {
    let title: String
    var info: String?
    @Binding var isOn: Bool

    init(_ title: String, info: String? = nil, isOn: Binding<Bool>) {
        self.title = title
        self.info = info
        self._isOn = isOn
    }

    var body: some View {
        SettingsRow(title, info: info) {
            // The switch itself has no text: otherwise VoiceOver reads only "Switch, on"
            SystemSwitch(isOn: $isOn)
                .accessibilityLabel(title)
        }
        .contentShape(Rectangle())
    }
}

/// The system switch, whose knob turns into Liquid Glass when dragged.
struct SystemSwitch: View {
    @Binding var isOn: Bool

    var body: some View {
        Toggle("", isOn: $isOn)
            .toggleStyle(.switch)
            .labelsHidden()
    }
}

/// Gray button.
struct GrayButtonStyle: ButtonStyle {
    var prominent = false
    var destructive = false

    func makeBody(configuration: Configuration) -> some View {
        GrayButtonBody(configuration: configuration, prominent: prominent, destructive: destructive)
    }

    private struct GrayButtonBody: View {
        let configuration: ButtonStyleConfiguration
        let prominent: Bool
        let destructive: Bool
        @Environment(\.isEnabled) private var isEnabled
        @Environment(\.colorScheme) private var colorScheme
        @State private var hovering = false

        /// Dark (unchanged), light like the macOS buttons
        private var background: Color {
            if colorScheme == .dark {
                return Color.primary.opacity(configuration.isPressed ? 0.2 : hovering ? 0.15 : 0.11)
            }
            return configuration.isPressed ? SettingsTheme.buttonLightPressed
                : hovering ? SettingsTheme.buttonLightHover : SettingsTheme.buttonLight
        }

        var body: some View {
            configuration.label
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(prominent ? Color.white : destructive ? Color.red : Color.primary)
                .padding(.horizontal, 12)
                .frame(height: 26)
                .background(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(prominent ? Color(nsColor: .controlAccentColor) : background)
                        .shadow(color: prominent ? .clear : SettingsTheme.controlShadow, radius: 0.5, y: 0.5)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .strokeBorder(prominent ? Color.clear : SettingsTheme.buttonBorder, lineWidth: 0.5)
                )
                .opacity(isEnabled ? (configuration.isPressed && prominent ? 0.85 : 1) : 0.45)
                .onHover { hovering = $0 }
        }
    }
}


/// Heading of a section: title on the left, optionally info and further buttons on the right.
struct SettingsHeader<Trailing: View>: View {
    let title: String
    var info: String?
    let trailing: () -> Trailing

    init(_ title: String, info: String? = nil, @ViewBuilder trailing: @escaping () -> Trailing) {
        self.title = title
        self.info = info
        self.trailing = trailing
    }

    var body: some View {
        HStack(spacing: 6) {
            Text(title)
                .font(.system(size: 13.5, weight: .semibold))
                .foregroundStyle(.secondary)
            Spacer(minLength: 0)
            if let info { InfoButton(info) }
            trailing()
        }
    }
}

/// Small round info symbol; a click shows the explanation.
struct InfoButton: View {
    let text: String
    @State private var shown = false
    @State private var hovering = false

    init(_ text: String) { self.text = text }

    var body: some View {
        Button {
            shown.toggle()
        } label: {
            Image(systemName: "info.circle.fill")
                .font(.system(size: 13))
                .foregroundStyle(Color.secondary.opacity(hovering ? 0.95 : 0.6))
                .frame(width: 16, height: 16)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .popover(isPresented: $shown, arrowEdge: .bottom) {
            Text(text)
                .font(.callout)
                .fixedSize(horizontal: false, vertical: true)
                .frame(width: 280, alignment: .leading)
                .padding(12)
        }
        .accessibilityLabel("Info")
    }
}

/// Explanatory text below a card: always left-aligned.
struct SectionNote: View {
    let text: String
    var color: Color = .secondary
    init(_ text: String, color: Color = .secondary) {
        self.text = text
        self.color = color
    }
    var body: some View {
        Text(text)
            .font(.system(size: 12))
            .foregroundStyle(color)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Blur of the desktop behind the window; the colors of sidebar and content
/// lie slightly translucent over it.
struct SettingsBackdrop: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .underWindowBackground
        view.blendingMode = .behindWindow
        view.state = .active
        return view
    }

    func updateNSView(_ view: NSVisualEffectView, context: Context) {}
}

// MARK: Small helpers

/// German if the app's language (system language or per-app setting) is German, otherwise English
let german: Bool = {
    let b = Bundle.main
    if b.localizations.contains("de") { return b.preferredLocalizations.first == "de" }
    return Locale.preferredLanguages.first?.hasPrefix("de") ?? false
}()

/// Picks the German or English text
func L(_ de: String, _ en: String) -> String { german ? de : en }
