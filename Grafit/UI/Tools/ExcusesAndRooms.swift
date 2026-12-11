import SwiftUI
import PhotosUI
import QuickLook
import UniformTypeIdentifiers

private func excuseStatus(_ status: String) -> String {
    switch status { case "prepared": return "Előkészítve"; case "submitted": return "Átadtam / beküldtem"; default: return "Intézendő" }
}

// MARK: Excuses

struct ExcusesScreen: View {
    @EnvironmentObject var model: AppModel
    @State private var pendingOnly = true

    private var allDays: [String] {
        let official: [String] = model.data?.absences.map { $0.date } ?? []
        let local: [String] = model.extras.excuses.map { $0.date }
        let combined: [String] = (official + local).distinct()
        return combined.filter { Day(string: $0) != nil && $0.count == 10 }.sorted(by: >)
    }
    private var pendingDays: [String] { allDays.filter { excuseStillNeeded(model.data, $0) } }

    var body: some View {
        let pending = pendingDays
        let days = pendingOnly ? pending : allDays
        ToolPage {
            ToolHero(icon: "doc.text", title: pending.isEmpty ? "Minden rendben" : "\(pending.count) intézendő nap",
                     subtitle: "Határidő, saját állapot, jegyzet és titkosított melléklet a hiányzásaidhoz.") {
                HStack(spacing: 8) {
                    FilterChip(label: "Intézendők", selected: pendingOnly) { pendingOnly = true }
                    FilterChip(label: "Összes", selected: !pendingOnly) { pendingOnly = false }
                }
            }
            if days.isEmpty { ToolEmpty(icon: "checkmark.circle", text: pendingOnly ? "Nincs intézendő mentett hiányzás." : "Nincs mentett hiányzás.") }
            ForEach(days, id: \.self) { day in ExcuseDayRow(day: day) }
            ToolNote("A saját jelölés és a csatolmány nem küld be igazolást a KRÉTA-ba. A határidőt az iskolád szabályai szerint te állítod be.")
        }
    }
}

/// Separate view boundaries keep SwiftUI's generic type checking bounded without changing the layout.
private struct ExcuseDayRow: View {
    @EnvironmentObject var model: AppModel
    @EnvironmentObject var dialogs: DialogCenter
    @Environment(\.theme) private var theme
    let day: String
    private var official: [Absence] { (model.data?.absences ?? []).filter { $0.date == day } }
    private var record: ExcuseRecord { model.extras.excuses.first { $0.date == day } ?? ExcuseRecord(date: day) }
    private var parsed: Day { Day(string: day)! }
    private var overdue: Bool {
        record.status != "submitted" && !record.deadline.isBlank && (Day(string: record.deadline).map { $0 < Day.today } ?? false)
    }
    private var counts: String {
        let groups: [String: [Absence]] = Dictionary(grouping: official, by: { $0.state })
        return groups.map { "\($0.key): \($0.value.count)" }.sorted().joined(separator: ", ")
    }
    var body: some View {
        ToolListItem(title: Fmt.capitalized(parsed.format("MMM d., EEEE")),
                     subtitle: official.isEmpty ? "Nincs mentett KRÉTA-sor" : "KRÉTA: " + counts,
                     onClick: { dialogs.show { ExcuseEditor(initial: record) } },
                     leading: { dateIcon }, trailing: { EmptyView() }, supporting: { supporting })
    }
    private var dateIcon: some View {
        VStack(spacing: 0) {
            Text("\(parsed.day)").m3(.titleMedium, .semibold)
            Text(parsed.format("MMM").trimmingCharacters(in: CharacterSet(charactersIn: "."))).m3(.labelSmall)
        }.foregroundColor(theme.palette.onPrimaryContainer).frame(width: 48, height: 48)
            .background(theme.medium.fill(theme.palette.primaryContainer))
    }
    @ViewBuilder private var supporting: some View {
        HStack(spacing: 6) {
            switch record.status {
            case "submitted": StatusChip(text: excuseStatus(record.status), container: theme.gradeContainer(5), content: theme.palette.onSurface)
            case "prepared": StatusChip(text: excuseStatus(record.status), container: theme.palette.tertiaryContainer, content: theme.palette.onTertiaryContainer)
            default: StatusChip(text: excuseStatus(record.status))
            }
            if !record.attachment.isBlank { Image(systemName: "paperclip").font(.system(size: 14)).foregroundColor(theme.palette.onSurfaceVariant).accessibilityLabel("Melléklet") }
        }.padding(.top, 4)
        if !record.deadline.isBlank {
            Text("Határidő: \(record.deadline)" + (overdue ? " · lejárt" : "")).m3(.bodySmall).foregroundColor(overdue ? theme.palette.error : theme.palette.onSurfaceVariant)
        }
        if !record.notes.isBlank { Text(record.notes).m3(.bodySmall).lineLimit(2) }
    }
}

private struct ExcuseEditor: View {
    @EnvironmentObject var model: AppModel
    @EnvironmentObject var dialogs: DialogCenter
    @Environment(\.theme) private var theme
    let initial: ExcuseRecord
    @State private var draft: ExcuseRecord
    @State private var imported: [String] = []
    @State private var saved = false
    @State private var error: String?
    @State private var files = false
    @State private var photo: PhotosPickerItem?
    @State private var preview: URL?

    init(initial: ExcuseRecord) { self.initial = initial; _draft = State(initialValue: initial) }

    private func dismiss(keep: Bool) {
        guard !model.extrasBusy else { return }
        saved = keep
        for id in imported where !keep || id != draft.attachment { model.discardToolFile(id) }
        dialogs.dismiss()
    }

    private func attach(_ a: ToolAttachment) {
        imported.append(a.id)
        draft.attachment = a.id; draft.fileName = a.name; draft.mime = a.mime
    }

    var body: some View {
        let c = theme.palette
        M3Dialog(title: "Igazolás · \(initial.date)", confirm: "Mentés", confirmEnabled: !model.extrasBusy,
                 onConfirm: { model.saveExcuse(draft); dismiss(keep: true) }, onDismiss: { dismiss(keep: false) }, maxHeight: 520) {
            Text("Saját nyilvántartás · nem hivatalos KRÉTA-állapot").m3(.labelMedium)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(["pending", "prepared", "submitted"], id: \.self) { s in FilterChip(label: excuseStatus(s), selected: draft.status == s) { draft.status = s } }
                }
            }
            ExtraDateButton(label: "Határidő", date: Day(string: draft.deadline) ?? Day.today.adding(days: 7)) { draft.deadline = $0.description }
            if !draft.deadline.isBlank { TextLink(text: "Határidő törlése") { draft.deadline = ""; draft.remind = false } }
            let canRemind = draft.status != "submitted" && excuseStillNeeded(model.data, draft.date)
            HStack {
                Text("Emlékeztető a határidő napján 08:00-kor").m3(.bodyLarge).foregroundColor(c.onSurface).frame(maxWidth: .infinity, alignment: .leading)
                FirkaSwitch(isOn: draft.remind) { enabled in
                    guard canRemind else { return }
                    draft.remind = enabled
                    if enabled && draft.deadline.isBlank { draft.deadline = Day.today.adding(days: 7).description }
                    if enabled { Task { if !(await SchoolNotifications.canNotify()) { _ = await SchoolNotifications.requestPermission() } } }
                }.opacity(canRemind ? 1 : 0.38)
            }
            OutlinedField(label: "Saját jegyzet", text: $draft.notes, limit: 4000)
            Menu {
                Button { files = true } label: { Label("Fájlok (kép vagy PDF)", systemImage: "folder") }
                PhotosPicker(selection: $photo, matching: .images) { Label("Fotók", systemImage: "photo") }
            } label: {
                Text("Kép vagy PDF csatolása · max. 8 MB").m3(.labelLarge).foregroundColor(c.primary)
                    .padding(.horizontal, 20).frame(minHeight: 44).overlay(Capsule().stroke(c.outline, lineWidth: 1))
            }.disabled(model.extrasBusy)
            if model.extrasBusy { IndeterminateBar() }
            if !draft.attachment.isBlank {
                Text(draft.fileName).m3(.bodyMedium).foregroundColor(c.onSurface)
                TextLink(text: "Melléklet megnyitása") {
                    if let url = model.attachmentURL(draft.attachment, mime: draft.mime) { preview = url }
                    else { error = "Nem nyitható meg a melléklet." }
                }
                TextLink(text: "Melléklet eltávolítása") { draft.attachment = ""; draft.fileName = ""; draft.mime = "" }
            }
            if let error { Text(error).m3(.bodyMedium).foregroundColor(c.error) }
        }
        .fileImporter(isPresented: $files, allowedContentTypes: [.pdf, .image]) { result in
            if case .success(let url) = result { model.importToolFile(url: url) { attach($0) } }
        }
        .onChange(of: photo) { item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self) {
                    model.importToolFile(data, name: "igazolas.jpg") { attach($0) }
                } else { error = "A kép nem olvasható." }
                photo = nil
            }
        }
        .quickLookPreview($preview)
        .onDisappear { if !saved { imported.forEach(model.discardToolFile) } }
    }
}

// MARK: Room finder

struct RoomFinderScreen: View {
    @EnvironmentObject var model: AppModel
    @EnvironmentObject var nav: Nav
    @EnvironmentObject var dialogs: DialogCenter
    @Environment(\.theme) private var theme
    @State private var floorId: String?
    @State private var query = ""
    @State private var message: String?
    @State private var files = false
    @State private var photo: PhotosPickerItem?

    private func addFloor(_ file: ToolAttachment) {
        guard file.mime.hasPrefix("image/") else { model.discardToolFile(file.id); message = "Alaprajzhoz válassz képet."; return }
        let item = SchoolFloor(id: UUID().uuidString, name: "Alaprajz \(model.extras.floors.count + 1)", attachment: file.id, mime: file.mime)
        var e = model.extras; e.floors.append(item); model.updateExtras(e); floorId = item.id
    }

    private func updatePins(_ planId: String, _ pins: [RoomPin]) {
        var e = model.extras
        e.floors = e.floors.map { var f = $0; if f.id == planId { f.pins = pins }; return f }
        model.updateExtras(e)
    }

    var body: some View {
        let c = theme.palette
        let floors = model.extras.floors
        let floor = floors.first { $0.id == floorId } ?? floors.first
        ToolPage {
            ToolHero(icon: "mappin.and.ellipse", title: "Teremkereső", subtitle: "Add hozzá az iskolád alaprajzát, majd hosszan érintsd meg a termek helyét.") {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass").foregroundColor(c.onSurfaceVariant)
                    TextField("Terem keresése", text: $query).font(.system(size: 16)).autocorrectionDisabled().foregroundColor(c.onSurface)
                    if !query.isEmpty { IconButtonM3(icon: "xmark", label: "Keresés törlése") { query = "" } }
                }
                .padding(.leading, 16).frame(minHeight: 56)
                .background(Capsule().fill(c.surface)).overlay(Capsule().stroke(c.outline, lineWidth: 1))
            }
            VStack(spacing: 8) {
                Menu {
                    Button { files = true } label: { Label("Fájlok", systemImage: "folder") }
                    PhotosPicker(selection: $photo, matching: .images) { Label("Fotók", systemImage: "photo") }
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "photo.badge.plus").font(.system(size: 16, weight: .medium))
                        Text("Alaprajz hozzáadása · max. 8 MB").m3(.labelLarge).lineLimit(1)
                    }
                    .padding(.horizontal, 20).frame(maxWidth: .infinity, minHeight: 48)
                    .foregroundColor(floors.isEmpty ? c.onPrimary : c.onSecondaryContainer)
                    .background(Capsule().fill(floors.isEmpty ? c.primary : c.secondaryContainer))
                }
                .disabled(model.extrasBusy || floors.count >= 10).opacity(model.extrasBusy || floors.count >= 10 ? 0.38 : 1)
                if model.extrasBusy { IndeterminateBar() }
                if let message { Text(message).m3(.bodyMedium).foregroundColor(c.error).frame(maxWidth: .infinity, alignment: .leading) }
            }
            if !floors.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(floors) { item in FilterChip(label: item.name, selected: item.id == floor?.id) { floorId = item.id } }
                    }
                }
            }
            if floors.isEmpty { ToolEmpty(icon: "map", text: "Még nincs alaprajz. Fotózd le vagy töltsd fel az iskolád alaprajzát, és jelöld meg rajta a termeket.") }
            if let plan = floor {
                ToolCard {
                    ToolCardTitle(icon: "map", title: plan.name) {
                        IconButtonM3(icon: "pencil", label: "Alaprajz átnevezése") { dialogs.show { RenameFloorDialog(floor: plan) } }
                        IconButtonM3(icon: "trash", label: "Alaprajz törlése") {
                            dialogs.show {
                                M3Dialog(title: "Alaprajz törlése?", confirm: "Törlés", onConfirm: {
                                    var e = model.extras; e.floors.removeAll { $0.id == plan.id }; model.updateExtras(e); dialogs.dismiss()
                                }, onDismiss: { dialogs.dismiss() }) { Text("Az alaprajz és a hozzá tartozó teremjelölések törlődnek.").m3(.bodyMedium) }
                            }
                        }
                    }
                    FloorCanvas(floor: plan, query: query) { updatePins(plan.id, $0) }.id("\(model.activeAccount ?? "")|\(plan.id)")
                }
                let pins = plan.pins.filter { searchKey($0.room).contains(searchKey(query)) }
                if !pins.isEmpty { ToolLabel("Megjelölt termek") }
                if pins.isEmpty {
                    ToolEmpty(icon: "hand.tap", text: query.isBlank ? "Még nincs megjelölt terem. Hosszan érintsd meg a helyét a képen." : "Ezen az alaprajzon nincs ilyen megjelölt terem.")
                }
                ForEach(pins, id: \.room) { pin in
                    ToolListItem(title: pin.room, onClick: { query = pin.room },
                                 leading: {
                                     Text("\((plan.pins.firstIndex(of: pin) ?? 0) + 1)").m3(.bodyLarge, .semibold).foregroundColor(c.onPrimary)
                                         .frame(width: 36, height: 36).background(Circle().fill(c.primary))
                                 },
                                 trailing: { IconButtonM3(icon: "xmark", label: "Jelölés törlése") { updatePins(plan.id, plan.pins.filter { $0 != pin }) } },
                                 supporting: { EmptyView() }, hasTrailing: true)
                }
            }
        }
        .onAppear { if let room = nav.room { query = room; nav.room = nil } }
        .onChange(of: query) { _ in focusFloor() }
        .onChange(of: model.extras.floors) { _ in focusFloor() }
        .fileImporter(isPresented: $files, allowedContentTypes: [.image]) { result in
            if case .success(let url) = result { model.importToolFile(url: url) { addFloor($0) } }
        }
        .onChange(of: photo) { item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self) { model.importToolFile(data, name: "alaprajz.jpg") { addFloor($0) } }
                else { message = "A kép nem olvasható." }
                photo = nil
            }
        }
    }

    private func focusFloor() {
        guard !query.isBlank else { return }
        let key = searchKey(query).trimmingCharacters(in: .whitespaces)
        if let f = model.extras.floors.first(where: { $0.pins.contains { searchKey($0.room).trimmingCharacters(in: .whitespaces) == key } }) { floorId = f.id }
    }
}

private struct RenameFloorDialog: View {
    @EnvironmentObject var model: AppModel
    @EnvironmentObject var dialogs: DialogCenter
    let floor: SchoolFloor
    @State private var name: String
    init(floor: SchoolFloor) { self.floor = floor; _name = State(initialValue: floor.name) }
    var body: some View {
        M3Dialog(title: "Alaprajz neve", confirm: "Mentés", confirmEnabled: !name.isBlank, onConfirm: {
            var e = model.extras
            e.floors = e.floors.map { var f = $0; if f.id == floor.id { f.name = name.trimmingCharacters(in: .whitespaces) }; return f }
            model.updateExtras(e); dialogs.dismiss()
        }, onDismiss: { dialogs.dismiss() }) {
            OutlinedField(label: "Például: Földszint", text: $name, limit: 60)
        }
    }
}

/// The floor plan with pinch zoom, drag and long-press pinning.
private struct FloorCanvas: View {
    @EnvironmentObject var model: AppModel
    @EnvironmentObject var dialogs: DialogCenter
    @Environment(\.theme) private var theme
    let floor: SchoolFloor
    let query: String
    let onPins: ([RoomPin]) -> Void
    @State private var image: UIImage?
    @State private var error: String?
    @State private var zoom: CGFloat = 1
    @State private var baseZoom: CGFloat = 1
    @State private var pan: CGSize = .zero
    @State private var basePan: CGSize = .zero

    var body: some View {
        let c = theme.palette
        Group {
            if let image {
                Text("Két ujjal nagyíthatsz; húzással mozgathatod. Új teremhez tartsd nyomva a helyét.").m3(.bodySmall)
                GeometryReader { g in
                    let size = g.size
                    let scale = min(size.width / image.size.width, size.height / image.size.height) * zoom
                    let w = image.size.width * scale, h = image.size.height * scale
                    let origin = CGPoint(x: (size.width - w) / 2 + pan.width, y: (size.height - h) / 2 + pan.height)
                    Canvas { ctx, _ in
                        ctx.draw(Image(uiImage: image), in: CGRect(x: origin.x, y: origin.y, width: max(w, 1), height: max(h, 1)))
                        for (i, pin) in floor.pins.enumerated() {
                            let point = CGPoint(x: origin.x + pin.x * w, y: origin.y + pin.y * h)
                            let selected = !query.isBlank && searchKey(pin.room) == searchKey(query)
                            let r: CGFloat = selected ? 18 : 13
                            ctx.fill(Path(ellipseIn: CGRect(x: point.x - r, y: point.y - r, width: r * 2, height: r * 2)), with: .color(c.primary))
                            ctx.draw(Text("\(i + 1)").font(.system(size: 12, weight: .bold)).foregroundColor(c.onPrimary), at: point)
                        }
                    }
                    .clipped()
                    .contentShape(Rectangle())
                    .gesture(MagnificationGesture().onChanged { zoom = min(max(baseZoom * $0, 1), 5) }.onEnded { _ in baseZoom = zoom }
                        .simultaneously(with: DragGesture(minimumDistance: 8).onChanged { v in
                            pan = CGSize(width: min(max(basePan.width + v.translation.width, -size.width * 2), size.width * 2),
                                         height: min(max(basePan.height + v.translation.height, -size.height * 2), size.height * 2))
                        }.onEnded { _ in basePan = pan }))
                    .simultaneousGesture(LongPressGesture(minimumDuration: 0.5).sequenced(before: DragGesture(minimumDistance: 0)).onEnded { value in
                        guard case .second(true, let drag?) = value else { return }
                        let tap = drag.location
                        let point = CGPoint(x: (tap.x - origin.x) / w, y: (tap.y - origin.y) / h)
                        if (0...1).contains(point.x) && (0...1).contains(point.y) { mark(point) }
                    })
                    .accessibilityLabel("\(floor.name), \(floor.pins.count) teremjelölés. A megjelölt termek a kép alatti listából is kiválaszthatók.")
                }
                .frame(height: 340)
                HStack(spacing: 0) {
                    TextLink(text: "Alaphelyzet") { zoom = 1; baseZoom = 1; pan = .zero; basePan = .zero }
                    TextLink(text: "Teremjelölés hozzáadása") { mark(CGPoint(x: 0.5, y: 0.5)) }
                }
            } else {
                Text(error ?? "Alaprajz betöltése…").m3(.bodyLarge)
            }
        }
        .task(id: floor.attachment) {
            if let data = model.attachmentData(floor.attachment), let img = UIImage(data: data) { image = img }
            else { error = "Nem olvasható az alaprajz. Töltsd be újra a képet." }
        }
    }

    private func mark(_ point: CGPoint) {
        let pins = floor.pins
        dialogs.show {
            PinDialog(room: query, point: point) { room, p in
                onPins(pins.filter { searchKey($0.room) != searchKey(room) } + [RoomPin(room: room, x: p.x, y: p.y)])
                dialogs.dismiss()
            } onDismiss: { dialogs.dismiss() }
        }
    }
}

private struct PinDialog: View {
    @State var room: String
    @State var point: CGPoint
    let onSave: (String, CGPoint) -> Void
    let onDismiss: () -> Void
    var body: some View {
        M3Dialog(title: "Terem megjelölése", confirm: "Mentés", confirmEnabled: !room.isBlank,
                 onConfirm: { onSave(room.trimmingCharacters(in: .whitespaces), point) }, onDismiss: onDismiss) {
            OutlinedField(label: "Terem neve / száma", text: $room, limit: 40)
            Text("Vízszintes helyzet").m3(.bodyMedium)
            Slider(value: Binding(get: { point.x }, set: { point.x = $0 }), in: 0...1)
            Text("Függőleges helyzet").m3(.bodyMedium)
            Slider(value: Binding(get: { point.y }, set: { point.y = $0 }), in: 0...1)
        }
    }
}
