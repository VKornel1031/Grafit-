import SwiftUI

// MARK: Cards

/// The app card: filled, outlined or elevated, with a soft press-in when tappable.
struct GrafitCard<Content: View>: View {
    @Environment(\.theme) private var theme
    var color: Color? = nil
    var onClick: (() -> Void)? = nil
    @ViewBuilder var content: () -> Content

    var body: some View {
        let p = theme.palette
        let bg = color ?? p.surfaceContainerLow
        let style = theme.appearance.cardStyle
        let fg: Color = color == nil ? p.onSurface : (theme.tokens["on-surface"] != nil ? p.onSurface : bg.contrast)
        let shape = theme.large
        let card = VStack(alignment: .leading, spacing: 0, content: content)
            .frame(maxWidth: .infinity, alignment: .leading)
            .foregroundColor(fg)
            .background(shape.fill(bg))
            .overlay(style == "outlined" ? shape.stroke(p.outlineVariant.opacity(0.6), lineWidth: 1) : nil)
            .clipShape(shape)
            .shadow(color: .black.opacity(style == "elevated" ? 0.18 : 0), radius: style == "elevated" ? 5 : 0, y: style == "elevated" ? 2 : 0)
        if let onClick {
            Button(action: onClick) { card }.buttonStyle(PressScale())
        } else { card }
    }
}

struct PressScale: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduce
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduce ? 0.97 : 1)
            .animation(.spring(response: 0.3, dampingFraction: 0.6), value: configuration.isPressed)
    }
}

struct Gradient2: View {
    @Environment(\.theme) private var theme
    var colors: [Color]? = nil
    var body: some View {
        let p = theme.palette
        LinearGradient(colors: colors ?? [p.primaryContainer, p.tertiaryContainer.opacity(0.7)], startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}

// MARK: Small pieces

struct SubjectDot: View {
    @Environment(\.theme) private var theme
    let subject: String
    var size: CGFloat = 10
    var body: some View {
        if let c = theme.subjectColor(subject) { Circle().fill(c).frame(width: size, height: size) }
    }
}

struct StatusChip: View {
    @Environment(\.theme) private var theme
    let text: String
    var container: Color? = nil
    var content: Color? = nil
    var body: some View {
        Text(text).m3(.labelMedium, .semibold).lineLimit(1)
            .padding(.horizontal, 10).padding(.vertical, 3)
            .foregroundColor(content ?? theme.palette.onSecondaryContainer)
            .background(Capsule().fill(container ?? theme.palette.secondaryContainer))
    }
}

struct M3Progress: View {
    @Environment(\.theme) private var theme
    var value: Double
    var color: Color? = nil
    var track: Color? = nil
    var height: CGFloat = 4
    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(track ?? theme.palette.primary.opacity(0.2))
                Capsule().fill(color ?? theme.palette.primary).frame(width: g.size.width * CGFloat(min(max(value, 0), 1)))
            }
        }.frame(height: height)
    }
}

/// Indeterminate top-edge progress bar shown while syncing.
struct IndeterminateBar: View {
    @Environment(\.theme) private var theme
    @State private var phase: CGFloat = -0.4
    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Rectangle().fill(theme.palette.primary.opacity(0.2))
                Rectangle().fill(theme.palette.primary).frame(width: g.size.width * 0.4).offset(x: g.size.width * phase)
            }
        }
        .frame(height: 4).clipped()
        .onAppear { withAnimation(.linear(duration: 1.2).repeatForever(autoreverses: false)) { phase = 1 } }
    }
}

/// Material filter chip.
struct FilterChip: View {
    @Environment(\.theme) private var theme
    let label: String
    let selected: Bool
    var expand = false
    let action: () -> Void
    var body: some View {
        let p = theme.palette
        Button(action: action) {
            HStack(spacing: 6) {
                if selected { Image(systemName: "checkmark").font(.system(size: 13, weight: .semibold)) }
                Text(label).m3(.labelLarge).lineLimit(1)
            }
            .padding(.horizontal, 14).frame(height: 32)
            .frame(maxWidth: expand ? .infinity : nil)
            .foregroundColor(selected ? p.onSecondaryContainer : p.onSurfaceVariant)
            .background(Capsule().fill(selected ? p.secondaryContainer : .clear))
            .overlay(Capsule().stroke(selected ? .clear : p.outline, lineWidth: 1))
        }.buttonStyle(.plain)
    }
}

/// Material segmented buttons.
struct Segmented<T: Hashable>: View {
    @Environment(\.theme) private var theme
    let options: [(T, String)]
    let selected: T
    var enabled: (T) -> Bool = { _ in true }
    let change: (T) -> Void
    var body: some View {
        let p = theme.palette
        HStack(spacing: 0) {
            ForEach(Array(options.enumerated()), id: \.offset) { i, option in
                let on = option.0 == selected
                Button { change(option.0) } label: {
                    HStack(spacing: 6) {
                        if on { Image(systemName: "checkmark").font(.system(size: 13, weight: .semibold)) }
                        Text(option.1).m3(.labelLarge).lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, minHeight: 40)
                    .foregroundColor(on ? p.onSecondaryContainer : p.onSurface)
                    .background(on ? p.secondaryContainer : .clear)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain).disabled(!enabled(option.0)).opacity(enabled(option.0) ? 1 : 0.38)
                if i < options.count - 1 { Rectangle().fill(p.outline).frame(width: 1) }
            }
        }
        .frame(height: 40)
        .clipShape(Capsule()).overlay(Capsule().stroke(p.outline, lineWidth: 1))
    }
}

/// Firka-style switch: 40×24 track, 20 pt thumb.
struct FirkaSwitch: View {
    @Environment(\.theme) private var theme
    let isOn: Bool
    let change: (Bool) -> Void
    var body: some View {
        let p = theme.palette
        Button { change(!isOn) } label: {
            ZStack(alignment: .leading) {
                Capsule().fill(isOn ? p.primary : p.primary.opacity(0.15)).frame(width: 40, height: 24)
                Circle().fill(isOn ? p.surface : p.primary).frame(width: 20, height: 20).offset(x: isOn ? 18 : 2)
            }
            .frame(width: 52, height: 48).contentShape(Rectangle())
            .animation(.easeOut(duration: 0.15), value: isOn)
        }.buttonStyle(.plain)
        .accessibilityAddTraits(.isButton).accessibilityValue(isOn ? "Be" : "Ki")
    }
}

struct PillButton: View {
    @Environment(\.theme) private var theme
    let text: String
    var icon: String? = nil
    var enabled = true
    var tonal = false
    var destructive = false
    let action: () -> Void
    var body: some View {
        let p = theme.palette
        Button(action: action) {
            HStack(spacing: 8) {
                if let icon { Image(systemName: icon).font(.system(size: 16, weight: .medium)) }
                Text(text).m3(.labelLarge).lineLimit(1)
            }
            .padding(.horizontal, 20).frame(maxWidth: .infinity, minHeight: 48)
            .foregroundColor(tonal ? p.onSecondaryContainer : p.onPrimary)
            .background(Capsule().fill(tonal ? p.secondaryContainer : p.primary))
        }
        .buttonStyle(PressScale()).disabled(!enabled).opacity(enabled ? 1 : 0.38)
    }
}

struct OutlinePillButton: View {
    @Environment(\.theme) private var theme
    let text: String
    var icon: String? = nil
    var enabled = true
    var color: Color? = nil
    let action: () -> Void
    var body: some View {
        let p = theme.palette
        Button(action: action) {
            HStack(spacing: 8) {
                if let icon { Image(systemName: icon).font(.system(size: 16, weight: .medium)) }
                Text(text).m3(.labelLarge).lineLimit(1)
            }
            .padding(.horizontal, 20).frame(maxWidth: .infinity, minHeight: 44)
            .foregroundColor(color ?? p.primary)
            .overlay(Capsule().stroke(p.outline, lineWidth: 1))
            .contentShape(Capsule())
        }.buttonStyle(.plain).disabled(!enabled).opacity(enabled ? 1 : 0.38)
    }
}

struct TextLink: View {
    @Environment(\.theme) private var theme
    let text: String
    var icon: String? = nil
    var enabled = true
    var color: Color? = nil
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if let icon { Image(systemName: icon).font(.system(size: 15)) }
                Text(text).m3(.labelLarge)
            }
            .padding(.horizontal, 12).frame(minHeight: 40)
            .foregroundColor(color ?? theme.palette.primary)
        }.buttonStyle(.plain).disabled(!enabled).opacity(enabled ? 1 : 0.38)
    }
}

struct IconButtonM3: View {
    @Environment(\.theme) private var theme
    let icon: String
    let label: String
    var enabled = true
    var tint: Color? = nil
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Image(systemName: icon).font(.system(size: 20)).frame(width: 48, height: 48)
                .foregroundColor(tint ?? theme.palette.onSurfaceVariant).contentShape(Rectangle())
        }.buttonStyle(.plain).disabled(!enabled).opacity(enabled ? 1 : 0.38).accessibilityLabel(label)
    }
}

/// Outlined text field with a floating label, like Material's OutlinedTextField.
struct OutlinedField: View {
    @Environment(\.theme) private var theme
    let label: String
    @Binding var text: String
    var placeholder: String = ""
    var lines: Int = 1
    var error = false
    var mono = false
    var keyboard: UIKeyboardType = .default
    var limit: Int = 100_000
    var body: some View {
        let p = theme.palette
        VStack(alignment: .leading, spacing: 4) {
            if !label.isEmpty { Text(label).m3(.labelMedium).foregroundColor(error ? p.error : p.onSurfaceVariant) }
            Group {
                if lines > 1 {
                    TextEditor(text: $text).frame(minHeight: CGFloat(lines) * 22 + 12).scrollContentBackgroundHidden()
                } else {
                    TextField(placeholder, text: $text).keyboardType(keyboard)
                }
            }
            .font(mono ? .system(size: 13, design: .monospaced) : .system(size: 16))
            .autocorrectionDisabled(mono || keyboard != .default)
            .textInputAutocapitalization(mono ? .never : .sentences)
            .padding(.horizontal, 14).padding(.vertical, lines > 1 ? 6 : 14)
            .overlay(theme.medium.stroke(error ? p.error : p.outline, lineWidth: 1))
            .onChange(of: text) { v in if v.count > limit { text = String(v.prefix(limit)) } }
        }
    }
}

extension View {
    @ViewBuilder func scrollContentBackgroundHidden() -> some View {
        if #available(iOS 16.0, *) { self.scrollContentBackground(.hidden) } else { self }
    }
}

struct Divider2: View {
    @Environment(\.theme) private var theme
    var leading: CGFloat = 0
    var body: some View { Rectangle().fill(theme.palette.outlineVariant.opacity(0.5)).frame(height: 1).padding(.leading, leading) }
}

// MARK: Profile avatar

struct ProfileAvatar: View {
    @Environment(\.theme) private var theme
    let profile: LocalProfile
    let name: String
    let size: CGFloat
    var body: some View {
        let p = theme.palette
        let initials = name.split(whereSeparator: { $0.isWhitespace }).prefix(2).map { $0.prefix(1).uppercased() }.joined()
        ZStack {
            LinearGradient(colors: [p.primaryContainer, p.tertiaryContainer], startPoint: .topLeading, endPoint: .bottomTrailing)
            if let b64 = profile.photo, let data = Data(base64Encoded: b64), let image = UIImage(data: data) {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                Text(initials).m3(size > 60 ? .headlineMedium : .labelLarge, .semibold).foregroundColor(p.onPrimaryContainer)
            }
        }
        .frame(width: size, height: size).clipShape(Circle())
    }
}

/// Wrapping row layout for chips (FlowRow).
struct FlowLayout: Layout {
    var spacing: CGFloat = 8
    var lineSpacing: CGFloat = 8
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, line: CGFloat = 0, maxX: CGFloat = 0
        for v in subviews {
            let s = v.sizeThatFits(.unspecified)
            if x > 0 && x + s.width > width { x = 0; y += line + lineSpacing; line = 0 }
            x += s.width + spacing; line = max(line, s.height); maxX = max(maxX, x - spacing)
        }
        return CGSize(width: min(maxX, width), height: y + line)
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, line: CGFloat = 0
        for v in subviews {
            let s = v.sizeThatFits(.unspecified)
            if x > bounds.minX && x + s.width > bounds.maxX { x = bounds.minX; y += line + lineSpacing; line = 0 }
            v.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(s))
            x += s.width + spacing; line = max(line, s.height)
        }
    }
}
