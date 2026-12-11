import SwiftUI
import PhotosUI

// MARK: Profile menu (ProfileMenu.kt)

struct ProfileMenu: View {
    @EnvironmentObject var model: AppModel
    @EnvironmentObject var nav: Nav
    @EnvironmentObject var dialogs: DialogCenter
    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var editingName = false
    @State private var photo: PhotosPickerItem?

    var body: some View {
        let p = theme.palette
        ScrollView {
            VStack(spacing: 0) {
                Capsule().fill(p.onSurfaceVariant.opacity(0.4)).frame(width: 32, height: 4).padding(.top, 16).padding(.bottom, 20)
                ProfileAvatar(profile: model.profile, name: model.displayName, size: 88)
                Spacer().frame(height: 16)
                HStack(spacing: 0) {
                    Text(model.displayName).m3(.headlineSmall, .semibold).foregroundColor(p.onSurface)
                    if !editingName {
                        IconButtonM3(icon: "pencil", label: "Név szerkesztése", enabled: !model.profileBusy) {
                            name = model.profile.displayName; editingName = true
                        }
                    }
                }
                Text(model.demo ? "Bemutató profil" : (model.data?.school ?? "")).m3(.bodyMedium).foregroundColor(p.onSurfaceVariant)
                HStack(spacing: 8) {
                    PhotosPicker(selection: $photo, matching: .images) {
                        HStack(spacing: 8) {
                            Image(systemName: "photo.badge.plus").font(.system(size: 16))
                            Text("Profilkép cseréje").m3(.labelLarge)
                        }
                        .padding(.horizontal, 20).frame(height: 40)
                        .foregroundColor(p.onSecondaryContainer).background(Capsule().fill(p.secondaryContainer))
                    }
                    .disabled(model.profileBusy).opacity(model.profileBusy ? 0.38 : 1)
                    if model.profile.photo != nil {
                        IconButtonM3(icon: "trash", label: "Profilkép eltávolítása", enabled: !model.profileBusy) { model.updateProfilePhoto(nil) }
                    }
                }.padding(.vertical, 12)
                if editingName {
                    VStack(alignment: .leading, spacing: 4) {
                        OutlinedField(label: "Megjelenített név", text: $name, placeholder: model.data?.student ?? "A neved", limit: 60)
                            .disabled(model.profileBusy)
                        let status = name.trimmingCharacters(in: .whitespaces) == model.profile.displayName ? "Helyben mentve" : "Nem mentett módosítás"
                        Text("\(status) · \(name.count)/60").m3(.bodySmall).foregroundColor(p.onSurfaceVariant).padding(.leading, 16)
                    }
                    PillButton(text: "Név mentése",
                               enabled: !model.profileBusy && name.trimmingCharacters(in: .whitespaces) != model.profile.displayName) {
                        model.saveProfileName(name); editingName = false
                    }.padding(.top, 8)
                }
                if model.profileBusy { IndeterminateBar().padding(.top, 12) }
                if let error = model.profileError {
                    Text(error).m3(.bodyMedium).foregroundColor(p.error).padding(.top, 12).frame(maxWidth: .infinity, alignment: .leading)
                }
                Divider2().padding(.vertical, 20)
                ProfileMenuAction(title: "Eszközök / Egyéb", subtitle: "Tanulási terv, statisztikák, naptár és további eszközök", icon: "square.grid.2x2") {
                    close { nav.openTool(nil) }
                }
                ProfileMenuAction(title: "Beállítások", subtitle: "Megjelenés, értesítések, karácsonyi mód", icon: "slider.horizontal.3") {
                    close { nav.settingsPage = nil; nav.settings = true }
                }
                ProfileMenuAction(title: model.demo ? "Kilépés a bemutatóból" : "Kijelentkezés", subtitle: nil,
                                  icon: "rectangle.portrait.and.arrow.right", enabled: !model.busy && !model.profileBusy) {
                    close { showLogout() }
                }
            }
            .padding(.horizontal, 24).padding(.bottom, 24)
        }
        .background(p.surface.ignoresSafeArea())
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.hidden)
        .onChange(of: photo) { item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self) { model.updateProfilePhoto(data) }
                photo = nil
            }
        }
    }

    /// Hide the sheet first, then run the action (launchAfterHiding).
    private func close(_ action: @escaping () -> Void) {
        nav.profileMenu = false
        dismiss()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3, execute: action)
    }

    private func showLogout() {
        let model = self.model, nav = self.nav, dialogs = self.dialogs
        dialogs.show {
            M3Dialog(title: "Kijelentkezés?", confirm: "Kijelentkezés",
                     onConfirm: { model.logout(); nav.settings = false; dialogs.dismiss() },
                     onDismiss: { dialogs.dismiss() }) {
                Text("A mentett munkamenet és az iskolai adatok törlődnek erről az eszközről.").m3(.bodyMedium)
            }
        }
    }
}

private struct ProfileMenuAction: View {
    @Environment(\.theme) private var theme
    let title: String
    let subtitle: String?
    let icon: String
    var enabled = true
    let action: () -> Void
    var body: some View {
        let p = theme.palette
        Button(action: action) {
            HStack(spacing: 0) {
                Image(systemName: icon).font(.system(size: 20)).foregroundColor(p.primary).frame(width: 24)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).m3(.bodyLarge, .medium).foregroundColor(p.onSurface)
                    if let subtitle { Text(subtitle).m3(.bodySmall).foregroundColor(p.onSurfaceVariant) }
                }.frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 16)
                Image(systemName: "chevron.right").font(.system(size: 14, weight: .semibold)).foregroundColor(p.onSurface)
            }
            .padding(16)
            .background(theme.large.fill(p.surfaceContainerLow))
            .contentShape(theme.large)
        }
        .buttonStyle(PressScale()).disabled(!enabled).opacity(enabled ? 1 : 0.38)
        .padding(.bottom, 8)
    }
}

// MARK: About (AboutScreen.kt)

struct AboutScreen: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.theme) private var theme
    @Environment(\.openURL) private var openURL
    @State private var licence = false

    var body: some View {
        AboutContent(updates: model.updates, licence: $licence)
            .fullScreenCover(isPresented: $licence) {
                OpenSourceLicenses { licence = false }.environment(\.theme, theme)
            }
    }
}

private struct AboutContent: View {
    @ObservedObject var updates: UpdateController
    @Binding var licence: Bool
    @Environment(\.theme) private var theme
    @Environment(\.openURL) private var openURL

    var body: some View {
        let p = theme.palette
        ScrollView {
            VStack(spacing: 24) {
                VStack(spacing: 12) {
                    Image("GrafitIcon").resizable().frame(width: 112, height: 112)
                        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                        .shadow(color: .black.opacity(0.2), radius: 6, y: 3)
                        .accessibilityLabel("Grafit alkalmazásikon")
                    Text("Grafit").m3(.displaySmall, .bold).foregroundColor(p.onSurface)
                    Text("\(BuildInfo.version) · build \(BuildInfo.build)").m3(.bodyLarge).foregroundColor(p.onSurfaceVariant)
                    HStack(spacing: 8) {
                        Image(systemName: BuildInfo.developerBeta ? "flask" : "checkmark.circle").font(.system(size: 16))
                        Text(BuildInfo.channelLabel).m3(.labelLarge)
                    }
                    .padding(.horizontal, 16).padding(.vertical, 8)
                    .foregroundColor(p.onSecondaryContainer).background(Capsule().fill(p.secondaryContainer))
                    Text("Made By Kodi ❤️").m3(.titleMedium).foregroundColor(p.onSurface)
                }
                .frame(maxWidth: .infinity).padding(.vertical, 16)

                SettingsGroup {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Alkalmazásfrissítések").m3(.titleMedium).foregroundColor(p.onSurface)
                        OutlinePillButton(text: updates.checking ? "Ellenőrzés…" : "GitHub-frissítés keresése",
                                          icon: "arrow.down.app", enabled: !updates.checking) { updates.check(manual: true) }
                        if let message = updates.message { Text(message).m3(.bodySmall).foregroundColor(p.onSurface) }
                        SettingsHint("Indításkor egyszer ellenőrizzük a stabil kiadásokat.")
                    }.padding(16)
                }

                SettingsGroup {
                    SettingsLink(title: "Weboldal", subtitle: "grafitnaplo.hu", icon: "globe") {
                        openURL(URL(string: "https://grafitnaplo.hu/")!)
                    }
                    Divider2().padding(.horizontal, 16)
                    SettingsLink(title: "GitHub", subtitle: "VKornel1031/Grafit-", icon: "chevron.left.forwardslash.chevron.right") {
                        openURL(URL(string: "https://github.com/VKornel1031/Grafit-")!)
                    }
                    Divider2().padding(.horizontal, 16)
                    SettingsLink(title: "Licenc és közreműködők", subtitle: "Könyvtárak, eszközök és teljes licencszövegek", icon: "info.circle") {
                        licence = true
                    }
                }
            }
            .padding(24)
        }
    }
}

// MARK: Open-source licences (OpenSourceLicenses.kt + LicenseCatalog.kt)

struct LicensedComponent: Identifiable {
    struct Document { let title: String; let file: String }
    let id: String, name: String, version: String, license: String
    let scopes: [String]
    let website: String, note: String
    let documents: [Document]

    /// The iOS build links only Apple system frameworks, so its catalogue lists Grafit and the Firka attribution.
    static let catalog: [LicensedComponent] = [
        LicensedComponent(id: "project:grafit", name: "Grafit", version: BuildInfo.version, license: "CC BY-NC-SA 4.0",
                          scopes: ["runtime"], website: "https://github.com/VKornel1031/Grafit-",
                          note: "Made By Kodi ❤️. A Grafit és adaptációi licence nem írja felül az egyes könyvtárak saját licencét.",
                          documents: [Document(title: "Grafit – teljes licenc", file: "cc-by-nc-sa-4.0"),
                                      Document(title: "Névfeltüntetés és módosítások", file: "grafit-attribution")]),
        LicensedComponent(id: "reference:firka", name: "Firka · QwIT Development és közreműködők",
                          version: "8645e7d4c74c8d0dc051e04d33ca1c8dd5f2ec0b", license: "CC BY-NC-SA 4.0",
                          scopes: ["runtime"], website: "https://github.com/QwIT-Development/firka",
                          note: "A KRÉTA-integráció, navigáció és animációk adaptációjának forrása.",
                          documents: [Document(title: "CC BY-NC-SA 4.0", file: "cc-by-nc-sa-4.0"),
                                      Document(title: "Firka névfeltüntetés", file: "grafit-attribution")]),
        LicensedComponent(id: "platform:apple", name: "Apple iOS SDK (SwiftUI, WidgetKit, ActivityKit, EventKit, CryptoKit, WebKit)",
                          version: "iOS 16+", license: "Apple SDK Agreement", scopes: ["runtime"],
                          website: "https://developer.apple.com/terms/",
                          note: "A rendszerkeretrendszerek az iOS részei; az alkalmazás nem csomagol harmadik féltől származó könyvtárat.",
                          documents: []),
    ]
}

struct OpenSourceLicenses: View {
    let onClose: () -> Void
    @Environment(\.theme) private var theme
    @State private var selectedId: String?
    @State private var query = ""
    @State private var category = "all"

    private func back() { if selectedId != nil { selectedId = nil } else { onClose() } }

    var body: some View {
        let p = theme.palette
        let components = LicensedComponent.catalog
        let selected = components.first { $0.id == selectedId }
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                IconButtonM3(icon: "arrow.left", label: selected == nil ? "Licencek bezárása" : "Vissza a licencekhez", tint: p.onSurface) { back() }
                Text(selected?.name ?? "Licencek és közreműködők").m3(.titleLarge).foregroundColor(p.onSurface)
                    .lineLimit(2).padding(12).frame(maxWidth: .infinity, alignment: .leading)
            }.padding(8)
            if let selected {
                ComponentLicenseDetails(component: selected)
            } else {
                OutlinedField(label: "Keresés név, verzió vagy licenc alapján", text: $query).padding(.horizontal, 16)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach([("all", "Mind"), ("runtime", "Alkalmazás"), ("test", "Teszt és fejlesztés"), ("build-tool", "Eszközök")], id: \.0) { key, title in
                            FilterChip(label: title, selected: category == key) { category = key }
                        }
                    }.padding(.horizontal, 16).padding(.vertical, 8)
                }
                let q = query.trimmingCharacters(in: .whitespaces)
                let visible = components.filter { item in
                    (category == "all" || item.scopes.contains(category)) &&
                    (q.isEmpty || [item.name, item.id, item.license, item.version].contains { $0.localizedCaseInsensitiveContains(q) })
                }
                ScrollView {
                    LazyVStack(spacing: 8) {
                        Text("\(visible.count) komponens · teljes licencszövegek internet nélkül. Az iOS-változat csak az Apple rendszerkeretrendszereit használja.")
                            .m3(.bodySmall).foregroundColor(p.onSurfaceVariant).frame(maxWidth: .infinity, alignment: .leading)
                        ForEach(visible) { item in
                            Button { selectedId = item.id } label: {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(item.name).m3(.bodyLarge, .semibold).foregroundColor(p.onSurface)
                                    Text(item.version).m3(.labelMedium).foregroundColor(p.onSurfaceVariant)
                                    Text(item.license).m3(.bodySmall).foregroundColor(p.onSurfaceVariant)
                                }
                                .padding(16).frame(maxWidth: .infinity, alignment: .leading)
                                .overlay(theme.medium.stroke(p.outlineVariant, lineWidth: 1))
                                .contentShape(theme.medium)
                            }.buttonStyle(PressScale())
                        }
                        if visible.isEmpty { Text("Nincs találat.").m3(.bodyMedium).frame(maxWidth: .infinity, alignment: .leading) }
                    }.padding(16)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(p.background.ignoresSafeArea())
        .gesture(DragGesture().onEnded { if $0.startLocation.x < 30 && $0.translation.width > 80 { back() } })
    }
}

private struct ComponentLicenseDetails: View {
    let component: LicensedComponent
    @Environment(\.theme) private var theme
    @State private var sections: [(String, String)]?

    var body: some View {
        let p = theme.palette
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 12) {
                Text("\(component.id)\n\(component.license)\n\(component.website)").m3(.bodySmall).textSelection(.enabled)
                if !component.note.isEmpty { Text(component.note).m3(.bodyMedium) }
                if let sections {
                    ForEach(Array(sections.enumerated()), id: \.offset) { _, section in
                        VStack(alignment: .leading, spacing: 8) {
                            if !section.0.isEmpty { Text(section.0).m3(.titleMedium) }
                            Text(section.1).m3(.bodySmall).textSelection(.enabled)
                        }
                    }
                } else {
                    ProgressView().tint(p.primary)
                }
            }
            .foregroundColor(p.onSurface)
            .padding(20).frame(maxWidth: .infinity, alignment: .leading)
        }
        .task(id: component.id) {
            sections = component.documents.flatMap { doc -> [(String, String)] in
                let url = Bundle.main.url(forResource: doc.file, withExtension: "txt")
                let text = url.flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? "A licencszöveg nem olvasható."
                var parts: [(String, String)] = []
                var rest = Substring(text)
                while !rest.isEmpty {
                    parts.append((parts.isEmpty ? doc.title : "", String(rest.prefix(4000))))
                    rest = rest.dropFirst(4000)
                }
                return parts
            }
        }
    }
}

// MARK: Update prompt (UpdatePrompt.kt)

/// Android downloads and installs the APK itself; iOS cannot sideload, so the prompt opens the GitHub release page.
struct UpdatePrompt: View {
    @EnvironmentObject var model: AppModel
    var body: some View { UpdatePromptContent(updates: model.updates) }
}

private struct UpdatePromptContent: View {
    @ObservedObject var updates: UpdateController
    @Environment(\.openURL) private var openURL
    @Environment(\.theme) private var theme

    var body: some View {
        if let release = updates.release, !updates.dismissed {
            ZStack {
                Color.black.opacity(0.32).ignoresSafeArea().onTapGesture { updates.dismissed = true }
                M3Dialog(title: "Elérhető a Grafit \(release.version)", confirm: "GitHub-oldal", dismissLabel: "Később",
                         onConfirm: { openURL(release.page); updates.dismissed = true },
                         onDismiss: { updates.dismissed = true }, maxHeight: 380) {
                    Text("Telepített változat: \(updates.version)").m3(.bodyMedium)
                    if !release.notes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        Text(release.notes).m3(.bodySmall)
                    }
                    Text("Az iOS-változatot a GitHub-kiadás forrásából kell újrafordítani és telepíteni (Xcode). Az adataid megmaradnak.")
                        .m3(.bodySmall)
                }
                .padding(.horizontal, 24)
            }
            .transition(.opacity)
        }
    }
}
