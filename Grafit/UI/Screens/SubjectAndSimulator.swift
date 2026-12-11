import SwiftUI

// MARK: Subject

struct SubjectScreen: View {
    @EnvironmentObject var model: AppModel
    @EnvironmentObject var nav: Nav
    @Environment(\.theme) private var theme
    let subject: String

    var body: some View {
        let c = theme.palette
        let summary = model.data?.gradeSummaries().first { $0.name == subject }
        let grades = summary?.grades ?? []
        let hidden = model.appearance.hideGrades
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(subject).m3(.headlineMedium, .semibold)
                    Text("Tantárgyi átlag: " + (hidden ? "••" : Fmt.avgRounded(average(grades)))).m3(.bodyLarge).foregroundColor(c.onSurfaceVariant)
                }
                SubjectGradeGraph(grades: grades, hidden: hidden).id("\(model.activeAccount ?? "")|\(model.demo)|\(subject)")
                Button { nav.simulatorSubject = subject; nav.simulator = true } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "chart.line.uptrend.xyaxis").font(.system(size: 18))
                        Text("Mi lenne, ha?").m3(.labelLarge)
                    }
                    .frame(maxWidth: .infinity, minHeight: 52)
                    .foregroundColor(c.onSecondaryContainer).background(Capsule().fill(c.secondaryContainer))
                }.buttonStyle(PressScale())
                Text("Jegyeid").m3(.titleLarge, .medium)
                if grades.isEmpty { Text("Ebből a tantárgyból még nincs jegy.").m3(.bodyLarge).foregroundColor(c.onSurfaceVariant) }
                ForEach(grades.sorted { $0.date > $1.date }) { GradeRow(grade: $0, hidden: hidden) }
            }.padding(20)
        }
    }
}

private struct SubjectGradeGraph: View {
    @Environment(\.theme) private var theme
    let grades: [Grade]
    let hidden: Bool
    @State private var revealed = false

    var body: some View {
        let c = theme.palette
        let points = grades.filter { ($0.number.map { (1...5).contains($0) } ?? false) && $0.valueType == "Osztalyzat" }
            .sorted { $0.date != $1.date ? $0.date < $1.date : $0.id < $1.id }
        GrafitCard {
            VStack(alignment: .leading, spacing: 12) {
                Text("Jegyek alakulása").m3(.titleMedium)
                if hidden && !revealed {
                    OutlinePillButton(text: "Grafikon felfedése") { revealed = true }
                } else if points.isEmpty {
                    Text("A grafikon az első számszerű jegy után jelenik meg.").m3(.bodyLarge).foregroundColor(c.onSurfaceVariant)
                } else {
                    HStack(spacing: 8) {
                        VStack {
                            ForEach([5, 4, 3, 2, 1], id: \.self) { n in
                                Text("\(n)").m3(.labelSmall).foregroundColor(c.onSurfaceVariant)
                                if n > 1 { Spacer(minLength: 0) }
                            }
                        }.frame(width: 16)
                        Canvas { ctx, size in
                            let inset: CGFloat = 7
                            for step in 0...4 {
                                let y = size.height * CGFloat(step) / 4
                                var p = Path(); p.move(to: CGPoint(x: inset, y: y)); p.addLine(to: CGPoint(x: size.width - inset, y: y))
                                ctx.stroke(p, with: .color(c.outlineVariant.opacity(0.6)), lineWidth: 1)
                            }
                            func position(_ i: Int) -> CGPoint {
                                let f: CGFloat = points.count == 1 ? 0.5 : CGFloat(i) / CGFloat(points.count - 1)
                                return CGPoint(x: inset + (size.width - 2 * inset) * f, y: size.height * CGFloat(5 - points[i].number!) / 4)
                            }
                            if points.count > 1 {
                                var area = Path()
                                area.move(to: CGPoint(x: position(0).x, y: size.height))
                                for i in points.indices { area.addLine(to: position(i)) }
                                area.addLine(to: CGPoint(x: position(points.count - 1).x, y: size.height)); area.closeSubpath()
                                ctx.fill(area, with: .linearGradient(Gradient(colors: [c.primary.opacity(0.18), c.primary.opacity(0.01)]),
                                                                     startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))
                                var line = Path(); line.move(to: position(0))
                                for i in 1..<points.count { line.addLine(to: position(i)) }
                                ctx.stroke(line, with: .color(c.primary), lineWidth: 2)
                            }
                            for i in points.indices {
                                let p = position(i)
                                ctx.fill(Path(ellipseIn: CGRect(x: p.x - 6, y: p.y - 6, width: 12, height: 12)), with: .color(c.surfaceContainerLow))
                                ctx.fill(Path(ellipseIn: CGRect(x: p.x - 4, y: p.y - 4, width: 8, height: 8)), with: .color(theme.gradeAccent(points[i].number) ?? c.primary))
                            }
                        }
                        .padding(.vertical, 8)
                        .accessibilityLabel("Jegyek időrendben. \(points.count) jegy; első: \(points.first!.number!), legutóbbi: \(points.last!.number!).")
                    }.frame(height: 180)
                    HStack {
                        Text(graphDate(points.first!.date)).m3(.labelSmall)
                        Spacer()
                        if points.count > 1 { Text(graphDate(points.last!.date)).m3(.labelSmall) }
                    }.padding(.leading, 24)
                    Text("\(points.count) számszerű jegy · időrendben").m3(.labelSmall).foregroundColor(c.onSurfaceVariant)
                }
            }.padding(16)
        }
    }

    private func graphDate(_ d: String) -> String { Day(string: d).map(shortDay) ?? d }
}

// MARK: Simulator ("Mi lenne, ha?")

private let weightPresets = [50, 100, 200, 300]

struct SimulatorScreen: View {
    @EnvironmentObject var model: AppModel
    @EnvironmentObject var dialogs: DialogCenter
    @Environment(\.theme) private var theme
    let initialSubject: String?
    @State private var reveal: Bool?
    @State private var selected: String?
    @State private var number = 5
    @State private var weight = 100
    @State private var customWeight = false
    @State private var target: Double?
    @State private var picker = false

    var body: some View {
        let c = theme.palette
        if let data = model.data {
            if !(reveal ?? !model.appearance.hideGrades) {
                VStack(spacing: 0) {
                    ZStack { Circle().fill(c.secondaryContainer); Image(systemName: "eye.slash").font(.system(size: 28)).foregroundColor(c.onSecondaryContainer) }
                        .frame(width: 72, height: 72)
                    Spacer().frame(height: 16)
                    Text("A jegyeid el vannak rejtve").m3(.titleMedium, .semibold)
                    Text("A szimulátor megmutatja az átlagaidat.").m3(.bodyLarge).foregroundColor(c.onSurfaceVariant).multilineTextAlignment(.center)
                        .padding(.top, 4).padding(.bottom, 20)
                    Button { reveal = true } label: {
                        Text("Jegyszimulátor felfedése").m3(.labelLarge).padding(.horizontal, 24).frame(height: 40)
                            .foregroundColor(c.onPrimary).background(Capsule().fill(c.primary))
                    }.buttonStyle(.plain)
                }.padding(32).frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                content(data)
            }
        }
    }

    @ViewBuilder private func content(_ data: SchoolData) -> some View {
        let c = theme.palette
        let subjects = data.gradeSummaries()
        let current = selected ?? (subjects.first { $0.name == initialSubject }?.name ?? subjects.first?.name ?? "")
        let goal = target ?? model.study.goals[current] ?? 4
        let simulations = model.study.simulations
        let simulated = simulatedSubjects(data, simulations)
        let group = simulated.first { $0.name == current }
        let actual = subjects.first { $0.name == current }.flatMap { average($0.grades) }
        let withTrials = group.flatMap { average($0.grades) }
        let preview = average((group?.grades ?? []) + [Grade(id: "preview", subject: current, value: "\(number)", number: number, weight: weight, date: "", topic: "", teacher: "", type: "")])
        let annual = annualAverageOfSubjects(simulated)
        let mine = simulations.enumerated().filter { $0.element.subject == current }
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 14) {
                // Hero: the subject and what the trial grades do to its average.
                VStack(alignment: .leading, spacing: 10) {
                    Button { pickSubject(subjects, current) } label: {
                        HStack(spacing: 0) {
                            SubjectDot(subject: current).padding(.trailing, 8)
                            Text(current.ifBlank("Nincs tantárgy")).m3(.titleSmall, .semibold)
                            Image(systemName: "chevron.down").font(.system(size: 14)).padding(.leading, 4)
                        }
                        .foregroundColor(c.onSurface)
                        .padding(.leading, 12).padding(.trailing, 8).padding(.vertical, 8)
                        .background(Capsule().fill(c.surface.opacity(0.7)))
                    }.buttonStyle(.plain).accessibilityLabel("Tantárgy választása")
                    HStack(alignment: .bottom) {
                        VStack(alignment: .leading, spacing: 0) {
                            Text("Most").m3(.labelMedium).foregroundColor(c.onPrimaryContainer.opacity(0.75))
                            Text(Fmt.avgRounded(actual)).m3(.headlineMedium).foregroundColor(c.onPrimaryContainer)
                        }.frame(maxWidth: .infinity, alignment: .leading)
                        Image(systemName: "arrow.right").foregroundColor(c.onPrimaryContainer).padding(.bottom, 10)
                        VStack(alignment: .trailing, spacing: 0) {
                            Text("Próbajegyekkel").m3(.labelMedium).foregroundColor(c.onPrimaryContainer.opacity(0.75))
                            RollingAverage(value: withTrials).foregroundColor(c.onPrimaryContainer)
                        }.frame(maxWidth: .infinity, alignment: .trailing)
                    }
                    Delta(before: actual, after: withTrials)
                }
                .padding(20).frame(maxWidth: .infinity, alignment: .leading)
                .background(LinearGradient(colors: [c.primaryContainer, c.tertiaryContainer.opacity(0.7)], startPoint: .topLeading, endPoint: .bottomTrailing))
                .clipShape(theme.extraLarge)
                // Summary tiles for the whole year.
                HStack(spacing: 10) {
                    ToolStat(label: "Éves átlag", value: Fmt.avgRounded(annual))
                    ToolStat(label: "Ösztöndíjbecslés", value: technikumScholarshipEstimate(annual).map(Fmt.ft) ?? "—")
                }
                // Pick a grade and a weight, see the result before adding it.
                SimCard {
                    CardTitle(icon: "plus.circle", title: "Próbajegy")
                    HStack(spacing: 8) { ForEach(1...5, id: \.self) { n in GradeChoice(n: n, selected: n == number) { number = n } } }
                    Text("Súly").m3(.labelLarge).foregroundColor(c.onSurfaceVariant)
                    FlowLayout(spacing: 8, lineSpacing: 4) {
                        ForEach(weightPresets, id: \.self) { w in FilterChip(label: "\(w)%", selected: !customWeight && weight == w) { customWeight = false; weight = w } }
                        FilterChip(label: "Egyéni", selected: customWeight) { customWeight = true }
                    }
                    if customWeight {
                        VStack(alignment: .leading) {
                            Text("\(weight)%").m3(.titleMedium, .semibold)
                            Slider(value: Binding(get: { Double(weight) }, set: { weight = Int($0 / 10) * 10 }), in: 10...300, step: 10).tint(c.primary)
                        }.transition(.opacity.combined(with: .move(edge: .top)))
                    }
                    HStack(spacing: 10) {
                        Image(systemName: "chart.line.uptrend.xyaxis").font(.system(size: 18)).foregroundColor(c.onSecondaryContainer)
                        Text("Egy \(number)-ös (\(weight)%) után: \(Fmt.avgRounded(preview))").m3(.bodyMedium).foregroundColor(c.onSecondaryContainer)
                    }.padding(12).frame(maxWidth: .infinity, alignment: .leading).background(theme.medium.fill(c.secondaryContainer.opacity(0.6)))
                    Button {
                        var s = model.study; s.simulations.append(SimulatedGrade(subject: current, value: number, weight: weight)); model.updateStudy(s)
                    } label: {
                        HStack(spacing: 8) { Image(systemName: "plus"); Text("Próbajegy hozzáadása").m3(.labelLarge) }
                            .frame(maxWidth: .infinity, minHeight: 52).foregroundColor(c.onPrimary).background(Capsule().fill(c.primary))
                    }.buttonStyle(PressScale()).disabled(current.isBlank).opacity(current.isBlank ? 0.38 : 1)
                }
                .animation(.easeOut(duration: 0.2), value: customWeight)
                // Trial grades already added for this subject.
                SimCard {
                    HStack {
                        CardTitle(icon: "flask", title: "Hozzáadott próbajegyek").frame(maxWidth: .infinity, alignment: .leading)
                        if !simulations.isEmpty { TextLink(text: "Mind törlése") { var s = model.study; s.simulations = []; model.updateStudy(s) } }
                    }
                    if mine.isEmpty {
                        Text("Még nincs próbajegy ennél a tantárgynál.").m3(.bodyMedium).foregroundColor(c.onSurfaceVariant)
                    } else {
                        FlowLayout {
                            ForEach(mine, id: \.offset) { item in
                                Button {
                                    var s = model.study; s.simulations = simulations.enumerated().filter { $0.offset != item.offset }.map(\.element); model.updateStudy(s)
                                } label: {
                                    HStack(spacing: 8) {
                                        Circle().fill(theme.gradeAccent(item.element.value) ?? c.primary).frame(width: 10, height: 10)
                                        Text("\(item.element.value) · \(item.element.weight)%").m3(.labelLarge)
                                        Image(systemName: "xmark").font(.system(size: 12)).accessibilityLabel("Próbajegy törlése")
                                    }
                                    .foregroundColor(c.onSurfaceVariant).padding(.horizontal, 12).frame(height: 32)
                                    .overlay(Capsule().stroke(c.outline, lineWidth: 1))
                                }.buttonStyle(.plain)
                            }
                        }
                    }
                    let others = simulations.count - mine.count
                    if others > 0 { Text("További \(others) próbajegy más tantárgyaknál.").m3(.bodySmall).foregroundColor(c.onSurfaceVariant) }
                }
                // Target average and how many grades it takes.
                SimCard {
                    CardTitle(icon: "flag", title: "Célátlag")
                    HStack {
                        Text(Fmt.avgRounded(goal)).m3(.headlineSmall, .semibold).frame(width: 76, alignment: .leading)
                        Slider(value: Binding(get: { goal }, set: { target = (($0 * 10).rounded(.down)) / 10 }), in: 1...5, step: 0.1,
                               onEditingChanged: { editing in
                                   if !editing { var s = model.study; s.goals[current] = target ?? goal; model.updateStudy(s) }
                               }).tint(c.primary)
                    }
                    let needed = gradesNeeded(group?.grades ?? [], target: goal, futureGrade: number, weight: weight)
                    HStack(spacing: 10) {
                        if let needed {
                            if needed == 0 {
                                Image(systemName: "checkmark.circle").foregroundColor(theme.gradeAccent(5) ?? c.primary)
                                Text("A célátlagot már eléred.").m3(.bodyLarge)
                            } else {
                                Image(systemName: "chart.line.uptrend.xyaxis").foregroundColor(c.primary)
                                Text("Még \(needed) db \(number)-ös kell (\(weight)% súllyal).").m3(.bodyLarge)
                            }
                        } else {
                            Image(systemName: "exclamationmark.circle").foregroundColor(c.error)
                            Text("\(number)-ös jegyekkel (\(weight)%) ez a cél nem érhető el.").m3(.bodyLarge)
                        }
                    }
                }
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "info.circle").font(.system(size: 14)).foregroundColor(c.onSurfaceVariant).padding(.top, 2)
                    Text("A próbajegyek csak ezen a készüléken látszanak, a KRÉTA-t nem módosítják. A hivatalos ösztöndíj az előző tanév év végi átlagától függ.")
                        .m3(.bodySmall).foregroundColor(c.onSurfaceVariant)
                }.padding(.horizontal, 8)
            }
            .padding(.horizontal, 16).padding(.top, 12).padding(.bottom, 32)
        }
        .onChange(of: selected) { _ in target = nil }
    }

    private func pickSubject(_ subjects: [SubjectGrades], _ current: String) {
        dialogs.show {
            M3Dialog(title: "Tantárgy", dismissLabel: "Bezárás", onDismiss: { dialogs.dismiss() }) {
                ForEach(subjects, id: \.name) { subject in
                    let active = subject.name == current
                    Button { selected = subject.name; dialogs.dismiss() } label: {
                        HStack(spacing: 0) {
                            SubjectDot(subject: subject.name).padding(.trailing, 12)
                            Text(subject.name).m3(.bodyLarge).foregroundColor(theme.palette.onSurface).frame(maxWidth: .infinity, alignment: .leading)
                            Text(Fmt.avgRounded(average(subject.grades))).m3(.titleSmall).foregroundColor(theme.palette.onSurfaceVariant)
                            if active { Image(systemName: "checkmark").foregroundColor(theme.palette.primary).padding(.leading, 12) }
                        }
                        .padding(.horizontal, 12).padding(.vertical, 14)
                        .background(theme.medium.fill(active ? theme.palette.secondaryContainer.opacity(0.6) : .clear))
                        .contentShape(Rectangle())
                    }.buttonStyle(.plain)
                }
            }
        }
    }
}

private struct SimCard<Content: View>: View {
    @ViewBuilder var content: () -> Content
    var body: some View { GrafitCard { VStack(alignment: .leading, spacing: 12, content: content).padding(16) } }
}

private struct CardTitle: View {
    @Environment(\.theme) private var theme
    let icon: String, title: String
    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: icon).font(.system(size: 18)).foregroundColor(theme.palette.primary)
            Text(title).m3(.titleMedium, .semibold)
        }
    }
}

/// One of the five grade buttons, tinted with the grade's own colour.
private struct GradeChoice: View {
    @Environment(\.theme) private var theme
    let n: Int
    let selected: Bool
    let action: () -> Void
    var body: some View {
        let accent = theme.gradeAccent(n) ?? theme.palette.primary
        let container = selected ? accent : theme.gradeContainer(n)
        Button(action: action) {
            Text("\(n)").m3(.headlineSmall, .semibold).foregroundColor(container.contrast)
                .frame(maxWidth: .infinity).aspectRatio(1, contentMode: .fit)
                .background(theme.medium.fill(container))
                .overlay(theme.medium.stroke(selected ? .clear : accent.opacity(0.5), lineWidth: 1))
        }
        .buttonStyle(.plain)
        .scaleEffect(selected ? 1.06 : 1)
        .animation(.spring(response: 0.3, dampingFraction: 0.5), value: selected)
        .accessibilityLabel("\(n)-es jegy")
    }
}

private struct RollingAverage: View {
    let value: Double?
    @State private var shown: Double = 0
    var body: some View {
        Group {
            if let value {
                AnimatedAverage(value: shown).onAppear { shown = value }
                    .onChange(of: value) { v in withAnimation(.spring(response: 0.8, dampingFraction: 1)) { shown = v } }
            } else { Text("—").m3(.headlineMedium) }
        }
    }
}
private struct AnimatedAverage: View, Animatable {
    var value: Double
    var animatableData: Double { get { value } set { value = newValue } }
    var body: some View { Text(Fmt.avgRounded(value)).m3(.headlineMedium, .semibold) }
}

private struct Delta: View {
    @Environment(\.theme) private var theme
    let before: Double?
    let after: Double?
    var body: some View {
        if let before, let after {
            let diff = roundedGradeAverage(after) - roundedGradeAverage(before)
            if abs(diff) >= 0.005 {
                let up = diff > 0
                let color = (up ? theme.gradeAccent(5) : theme.gradeAccent(1)) ?? theme.palette.primary
                HStack(spacing: 4) {
                    Image(systemName: up ? "chart.line.uptrend.xyaxis" : "chart.line.downtrend.xyaxis").font(.system(size: 14))
                    Text((up ? "+" : "") + Fmt.avg(diff)).m3(.labelLarge, .semibold)
                }
                .foregroundColor(color).padding(.horizontal, 10).padding(.vertical, 4)
                .background(Capsule().fill(theme.palette.surface.opacity(0.8)))
            }
        }
    }
}
