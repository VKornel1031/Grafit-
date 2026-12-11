import SwiftUI

struct SettingsGroup<Content: View>: View {
    @Environment(\.theme) private var theme
    @ViewBuilder var content: () -> Content
    var body: some View {
        VStack(alignment: .leading, spacing: 0, content: content)
            .padding(.vertical, 4)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(theme.large.fill(theme.palette.surfaceContainerLow))
            .clipShape(theme.large)
    }
}

struct SettingsLabel: View {
    @Environment(\.theme) private var theme
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View {
        Text(text).m3(.labelLarge, .semibold).foregroundColor(theme.palette.primary).padding(.leading, 8).padding(.top, 4)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct SettingsHint: View {
    @Environment(\.theme) private var theme
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View { Text(text).m3(.bodySmall).foregroundColor(theme.palette.onSurfaceVariant).frame(maxWidth: .infinity, alignment: .leading) }
}

struct SettingToggle: View {
    @Environment(\.theme) private var theme
    let title: String
    let checked: Bool
    var subtitle: String? = nil
    var enabled = true
    let change: (Bool) -> Void
    var body: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).m3(.bodyLarge).foregroundColor(theme.palette.onSurface)
                if let subtitle { Text(subtitle).m3(.bodySmall).foregroundColor(theme.palette.onSurfaceVariant) }
            }.frame(maxWidth: .infinity, alignment: .leading).padding(.trailing, 12)
            FirkaSwitch(isOn: checked) { if enabled { change($0) } }
        }
        .padding(.leading, 16).padding(.trailing, 8).padding(.vertical, 4)
        .opacity(enabled ? 1 : 0.38)
    }
}

struct SettingsLink: View {
    @Environment(\.theme) private var theme
    let title: String
    let subtitle: String?
    let icon: String
    let action: () -> Void
    var body: some View {
        let p = theme.palette
        Button(action: action) {
            HStack(spacing: 16) {
                ZStack { Circle().fill(p.primaryContainer); Image(systemName: icon).font(.system(size: 18)).foregroundColor(p.onPrimaryContainer) }
                    .frame(width: 40, height: 40)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).m3(.bodyLarge).foregroundColor(p.onSurface)
                    if let subtitle { Text(subtitle).m3(.bodyMedium).foregroundColor(p.onSurfaceVariant).multilineTextAlignment(.leading) }
                }.frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right").foregroundColor(p.onSurfaceVariant)
            }
            .padding(.horizontal, 16).padding(.vertical, 12).contentShape(Rectangle())
        }.buttonStyle(.plain)
    }
}

struct ChoiceTile<Preview: View>: View {
    @Environment(\.theme) private var theme
    let label: String
    let selected: Bool
    let action: () -> Void
    @ViewBuilder var preview: () -> Preview
    var body: some View {
        let p = theme.palette
        Button(action: action) {
            VStack(spacing: 8) {
                ZStack(content: preview).frame(maxWidth: .infinity).frame(height: 56)
                HStack(spacing: 4) {
                    if selected { Image(systemName: "checkmark").font(.system(size: 13, weight: .semibold)).foregroundColor(p.primary) }
                    Text(label).m3(.labelLarge).lineLimit(1).foregroundColor(p.onSurface)
                }
            }
            .padding(10)
            .background(theme.large.fill(selected ? p.secondaryContainer : p.surfaceContainerLow))
            .overlay(theme.large.stroke(selected ? p.primary : p.outlineVariant.opacity(0.6), lineWidth: selected ? 2 : 1))
        }.buttonStyle(.plain)
    }
}

struct SettingsSlider<Start: View, End: View>: View {
    @Environment(\.theme) private var theme
    let title: String
    let valueLabel: String
    let value: Double
    let range: ClosedRange<Double>
    let step: Double
    @ViewBuilder var start: () -> Start
    @ViewBuilder var end: () -> End
    let change: (Double) -> Void
    var body: some View {
        let p = theme.palette
        VStack(spacing: 4) {
            HStack {
                Text(title).m3(.bodyLarge).foregroundColor(p.onSurface).frame(maxWidth: .infinity, alignment: .leading)
                Text(valueLabel).m3(.labelLarge, .semibold).foregroundColor(p.onPrimaryContainer)
                    .padding(.horizontal, 10).padding(.vertical, 3).background(Capsule().fill(p.primaryContainer))
            }
            HStack(spacing: 10) {
                start()
                Slider(value: Binding(get: { value }, set: { change(($0 / step).rounded() * step) }), in: range, step: step).tint(p.primary)
                end()
            }
        }.padding(.horizontal, 16).padding(.vertical, 10)
    }
}

// MARK: Tool kit

struct ToolPage<Content: View>: View {
    @ViewBuilder var content: () -> Content
    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 12, content: content)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 16).padding(.top, 12).padding(.bottom, 32)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct ToolHero<Extra: View>: View {
    @Environment(\.theme) private var theme
    let icon: String
    let title: String
    var subtitle: String? = nil
    @ViewBuilder var extra: () -> Extra
    var body: some View {
        let p = theme.palette
        VStack(alignment: .leading, spacing: 8) {
            ZStack { Circle().fill(p.surface.opacity(0.7)); Image(systemName: icon).font(.system(size: 20)).foregroundColor(p.primary) }
                .frame(width: 44, height: 44)
            Text(title).m3(.headlineSmall, .semibold).foregroundColor(p.onPrimaryContainer)
            if let subtitle { Text(subtitle).m3(.bodyMedium).foregroundColor(p.onPrimaryContainer.opacity(0.8)) }
            extra()
        }
        .padding(20).frame(maxWidth: .infinity, alignment: .leading)
        .background(Gradient2()).clipShape(theme.extraLarge)
    }
}
extension ToolHero where Extra == EmptyView {
    init(icon: String, title: String, subtitle: String? = nil) { self.init(icon: icon, title: title, subtitle: subtitle) { EmptyView() } }
}

struct ToolCard<Content: View>: View {
    var onClick: (() -> Void)? = nil
    @ViewBuilder var content: () -> Content
    var body: some View {
        GrafitCard(onClick: onClick) { VStack(alignment: .leading, spacing: 10, content: content).padding(16) }
    }
}

struct ToolCardTitle<Action: View>: View {
    @Environment(\.theme) private var theme
    let icon: String
    let title: String
    @ViewBuilder var action: () -> Action
    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: icon).font(.system(size: 17)).foregroundColor(theme.palette.primary)
            Text(title).m3(.titleMedium, .semibold).frame(maxWidth: .infinity, alignment: .leading)
            action()
        }
    }
}
extension ToolCardTitle where Action == EmptyView {
    init(icon: String, title: String) { self.init(icon: icon, title: title) { EmptyView() } }
}

struct ToolLabel: View {
    @Environment(\.theme) private var theme
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View { Text(text).m3(.labelLarge, .semibold).foregroundColor(theme.palette.primary).padding(.leading, 4).padding(.top, 6) }
}

struct ToolEmpty: View {
    @Environment(\.theme) private var theme
    let icon: String
    let text: String
    var body: some View {
        let p = theme.palette
        VStack(spacing: 12) {
            ZStack { Circle().fill(p.secondaryContainer); Image(systemName: icon).font(.system(size: 22)).foregroundColor(p.onSecondaryContainer) }
                .frame(width: 56, height: 56)
            Text(text).multilineTextAlignment(.center).foregroundColor(p.onSurfaceVariant).m3(.bodyMedium)
        }.frame(maxWidth: .infinity).padding(.vertical, 28).padding(.horizontal, 24)
    }
}

struct ToolNote: View {
    @Environment(\.theme) private var theme
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "info.circle").font(.system(size: 14)).padding(.top, 2)
            Text(text).m3(.bodySmall)
        }.foregroundColor(theme.palette.onSurfaceVariant).padding(.horizontal, 8).frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct ToolIconBadge: View {
    @Environment(\.theme) private var theme
    let icon: String
    var container: Color? = nil
    var content: Color? = nil
    var body: some View {
        ZStack {
            Circle().fill(container ?? theme.palette.secondaryContainer)
            Image(systemName: icon).font(.system(size: 17)).foregroundColor(content ?? theme.palette.onSecondaryContainer)
        }.frame(width: 40, height: 40)
    }
}

struct ToolListItem<Leading: View, Trailing: View, Supporting: View>: View {
    @Environment(\.theme) private var theme
    let title: String
    var subtitle: String? = nil
    var onClick: (() -> Void)? = nil
    @ViewBuilder var leading: () -> Leading
    @ViewBuilder var trailing: () -> Trailing
    @ViewBuilder var supporting: () -> Supporting
    var hasLeading = true
    var hasTrailing = false

    var body: some View {
        let p = theme.palette
        GrafitCard(onClick: onClick) {
            HStack(spacing: 0) {
                leading()
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).m3(.titleSmall, .semibold).lineLimit(2).multilineTextAlignment(.leading)
                    if let subtitle { Text(subtitle).m3(.bodySmall).foregroundColor(p.onSurfaceVariant).lineLimit(2).multilineTextAlignment(.leading) }
                    supporting()
                }.frame(maxWidth: .infinity, alignment: .leading).padding(.leading, hasLeading ? 14 : 2)
                if hasTrailing { trailing() } else if onClick != nil { Image(systemName: "chevron.right").foregroundColor(p.onSurfaceVariant) }
            }.padding(.horizontal, 14).padding(.vertical, 12)
        }
    }
}
extension ToolListItem where Leading == ToolIconBadge, Trailing == EmptyView, Supporting == EmptyView {
    init(title: String, subtitle: String? = nil, icon: String, onClick: (() -> Void)? = nil) {
        self.init(title: title, subtitle: subtitle, onClick: onClick, leading: { ToolIconBadge(icon: icon) }, trailing: { EmptyView() }, supporting: { EmptyView() })
    }
}

struct PeriodSwitcher: View {
    @Environment(\.theme) private var theme
    let label: String
    let previous: () -> Void
    let next: () -> Void
    var today: (() -> Void)? = nil
    var previousEnabled = true
    var nextEnabled = true
    var body: some View {
        let p = theme.palette
        HStack(spacing: 0) {
            IconButtonM3(icon: "chevron.left", label: "Előző", enabled: previousEnabled, action: previous)
            Button { today?() } label: {
                Text(label).m3(.titleSmall, .semibold).foregroundColor(p.onSurface).lineLimit(1).frame(maxWidth: .infinity)
            }.buttonStyle(.plain).disabled(today == nil)
            IconButtonM3(icon: "chevron.right", label: "Következő", enabled: nextEnabled, action: next)
        }.padding(4).background(Capsule().fill(p.surfaceContainer))
    }
}

struct ToolStat: View {
    @Environment(\.theme) private var theme
    let label: String
    let value: String
    var body: some View {
        GrafitCard {
            VStack(alignment: .leading, spacing: 4) {
                Text(label).m3(.labelMedium).foregroundColor(theme.palette.onSurfaceVariant).lineLimit(1)
                Text(value).m3(.titleLarge, .semibold).lineLimit(1)
            }.padding(14)
        }
    }
}

// MARK: Dialogs

/// Centre-screen Material dialogs, rendered above everything by `DialogHost`.
final class DialogCenter: ObservableObject {
    struct Entry: Identifiable { let id = UUID(); let view: AnyView }
    @Published var stack: [Entry] = []
    func show<V: View>(@ViewBuilder _ view: () -> V) { stack.append(Entry(view: AnyView(view()))) }
    func dismiss() { if !stack.isEmpty { stack.removeLast() } }
}

struct DialogHost: View {
    @EnvironmentObject var dialogs: DialogCenter
    var body: some View {
        ZStack {
            ForEach(dialogs.stack) { entry in
                ZStack {
                    Color.black.opacity(0.32).ignoresSafeArea().onTapGesture { dialogs.dismiss() }
                    entry.view.padding(.horizontal, 24)
                }.transition(.opacity)
            }
        }.animation(.easeOut(duration: 0.2), value: dialogs.stack.count)
    }
}

/// The Material AlertDialog look: optional icon, title, scrollable content, text buttons.
struct M3Dialog<Content: View>: View {
    @Environment(\.theme) private var theme
    var icon: String? = nil
    let title: String
    var confirm: String? = nil
    var confirmEnabled = true
    var confirmPill = false
    var dismissLabel: String? = "Mégse"
    var onConfirm: () -> Void = {}
    var onDismiss: () -> Void = {}
    var maxHeight: CGFloat = 460
    @ViewBuilder var content: () -> Content

    var body: some View {
        let p = theme.palette
        VStack(alignment: icon == nil ? .leading : .center, spacing: 16) {
            if let icon { Image(systemName: icon).font(.system(size: 24)).foregroundColor(p.secondary) }
            Text(title).m3(.headlineSmall).foregroundColor(p.onSurface).multilineTextAlignment(icon == nil ? .leading : .center)
            ScrollView { VStack(alignment: .leading, spacing: 12, content: content).frame(maxWidth: .infinity, alignment: .leading) }
                .frame(maxHeight: maxHeight).fixedSize(horizontal: false, vertical: true)
                .foregroundColor(p.onSurfaceVariant)
            HStack(spacing: 8) {
                Spacer()
                if let dismissLabel { TextLink(text: dismissLabel, action: onDismiss) }
                if let confirm {
                    if confirmPill {
                        Button(action: onConfirm) {
                            Text(confirm).m3(.labelLarge).padding(.horizontal, 24).frame(height: 40)
                                .foregroundColor(p.onPrimary).background(Capsule().fill(p.primary))
                        }.buttonStyle(.plain).disabled(!confirmEnabled).opacity(confirmEnabled ? 1 : 0.38)
                    } else {
                        TextLink(text: confirm, enabled: confirmEnabled, action: onConfirm)
                    }
                }
            }
        }
        .padding(24)
        .frame(maxWidth: 560)
        .background(RoundedRectangle(cornerRadius: 28, style: .continuous).fill(p.surfaceContainerHigh))
    }
}
