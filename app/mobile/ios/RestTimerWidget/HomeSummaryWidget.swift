// Widget de la pantalla de inicio (y de la pantalla bloqueada): racha, calorías,
// dos métricas a elección y la rutina que toca hoy. Los datos los deja la app en el
// grupo de apps (HomeWidgetStore); al tocarlo se abre la app.
//
// Las dos métricas se eligen manteniendo presionado el widget › Editar widget
// (AppIntentConfiguration). Cada copia del widget guarda su propia combinación.

import AppIntents
import SwiftUI
import WidgetKit

/// Lo que puede mostrar cada barra del widget mediano.
enum SummaryMetric: String, AppEnum {
  case protein, carbs, fat, fiber, water, steps

  static let typeDisplayRepresentation: TypeDisplayRepresentation = "Métrica"
  static let caseDisplayRepresentations: [SummaryMetric: DisplayRepresentation] = [
    .protein: "Proteína",
    .carbs: "Carbohidratos",
    .fat: "Grasa",
    .fiber: "Fibra",
    .water: "Agua",
    .steps: "Pasos",
  ]
}

struct HomeSummaryConfig: WidgetConfigurationIntent {
  static let title: LocalizedStringResource = "Resumen de hoy"
  static let description = IntentDescription("Elige qué mostrar bajo la racha.")

  @Parameter(title: "Primera métrica", default: .protein)
  var first: SummaryMetric

  @Parameter(title: "Segunda métrica", default: .water)
  var second: SummaryMetric

  init() {}

  init(first: SummaryMetric, second: SummaryMetric) {
    self.first = first
    self.second = second
  }
}

struct HomeSummaryEntry: TimelineEntry {
  let date: Date
  let summary: HomeSummary?
  var config = HomeSummaryConfig()
}

struct HomeSummaryProvider: AppIntentTimelineProvider {
  func placeholder(in context: Context) -> HomeSummaryEntry {
    HomeSummaryEntry(date: Date(), summary: .example)
  }

  func snapshot(for configuration: HomeSummaryConfig, in context: Context) async -> HomeSummaryEntry {
    HomeSummaryEntry(date: Date(), summary: context.isPreview ? .example : HomeWidgetStore.load()?.forToday(), config: configuration)
  }

  func timeline(for configuration: HomeSummaryConfig, in context: Context) async -> Timeline<HomeSummaryEntry> {
    let now = Date()
    let summary = HomeWidgetStore.load()
    // Ahora y a la medianoche (cuando lo de hoy pasa a ser de ayer). La app pide
    // redibujar cada vez que cambia algo.
    let midnight = Calendar.current.startOfDay(for: now.addingTimeInterval(86_400))
    let entries = [
      HomeSummaryEntry(date: now, summary: summary?.forToday(now), config: configuration),
      HomeSummaryEntry(date: midnight, summary: summary?.forToday(midnight), config: configuration),
    ]
    return Timeline(entries: entries, policy: .after(midnight))
  }
}

struct HomeSummaryWidget: Widget {
  var body: some WidgetConfiguration {
    AppIntentConfiguration(kind: "HomeSummaryWidget", intent: HomeSummaryConfig.self, provider: HomeSummaryProvider()) { entry in
      HomeSummaryView(entry: entry)
        .containerBackground(.fill.tertiary, for: .widget)
    }
    .configurationDisplayName("Resumen de hoy")
    .description("Tu racha, calorías, dos métricas a elección y la rutina que toca.")
    .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryCircular])
  }
}

private let summaryTint = RestTimerStyle.tint

/// Valor, meta y forma de mostrar una métrica.
struct MetricValue {
  let title: String
  let icon: String
  let value: Int
  let goal: Int
  let unit: String
  /// Nota corta (pasos viejos o sin Apple Salud).
  var note: String?

  static func of(_ m: SummaryMetric, _ s: HomeSummary, now: Date = Date()) -> MetricValue {
    switch m {
    case .protein: return MetricValue(title: appText("Proteína"), icon: "fork.knife", value: s.protein, goal: s.proteinMin, unit: "g")
    case .carbs: return MetricValue(title: appText("Carbos"), icon: "leaf.fill", value: s.carbs ?? 0, goal: s.carbsMin ?? 0, unit: "g")
    case .fat: return MetricValue(title: appText("Grasa"), icon: "drop.triangle.fill", value: s.fat ?? 0, goal: s.fatMax ?? 0, unit: "g")
    case .fiber: return MetricValue(title: appText("Fibra"), icon: "carrot.fill", value: s.fiber ?? 0, goal: s.fiberMin ?? 0, unit: "g")
    case .water: return MetricValue(title: appText("Agua"), icon: "drop.fill", value: s.waterMl, goal: s.waterGoalMl, unit: "ml")
    case .steps:
      var note: String?
      if s.steps == nil {
        note = appText("abre la app")
      } else if let at = s.updatedAt {
        let hours = Int(now.timeIntervalSince1970 - Double(at) / 1000) / 3600
        if hours >= 1 { note = appText("hace %d h", hours) }
      }
      return MetricValue(title: appText("Pasos"), icon: "figure.walk", value: s.steps ?? 0, goal: s.stepsGoal ?? 0, unit: "", note: note)
    }
  }
}

struct HomeSummaryView: View {
  @Environment(\.widgetFamily) private var family
  let entry: HomeSummaryEntry

  var body: some View {
    if let s = entry.summary {
      switch family {
      case .systemMedium: medium(s)
      case .accessoryRectangular: rectangular(s)
      case .accessoryCircular: circular(s)
      default: small(s)
      }
    } else {
      VStack(spacing: 6) {
        Image(systemName: "figure.strengthtraining.traditional").font(.title2).foregroundStyle(summaryTint)
        Text(appText("Abre la app para ver tu resumen")).font(.caption).multilineTextAlignment(.center).foregroundStyle(.secondary)
      }
    }
  }

  private func progress(_ value: Int, _ goal: Int) -> Double { goal <= 0 ? 0 : min(1, Double(value) / Double(goal)) }

  /// Nada si la persona ocultó la racha (la app manda -1).
  @ViewBuilder private func streakLabel(_ s: HomeSummary) -> some View {
    if s.streak >= 0 {
      Label(appText(s.streak == 1 ? "%d día" : "%d días", s.streak), systemImage: "flame.fill")
        .font(.caption.weight(.semibold))
        .foregroundStyle(s.activeToday ? .orange : .secondary)
    }
  }

  /// Lo que va en el anillo: las calorías o, si la persona las ocultó (la app manda -1), la proteína.
  private func main(_ s: HomeSummary) -> (value: Int, goal: Int, unit: String) {
    s.kcal >= 0 ? (s.kcal, s.kcalMin, "kcal") : (s.protein, s.proteinMin, "g")
  }

  private func mainRing(_ s: HomeSummary, size: CGFloat) -> some View {
    let m = main(s)
    return ZStack {
      Circle().stroke(summaryTint.opacity(0.2), lineWidth: size * 0.11)
      Circle()
        .trim(from: 0, to: progress(m.value, m.goal))
        .stroke(summaryTint, style: StrokeStyle(lineWidth: size * 0.11, lineCap: .round))
        .rotationEffect(.degrees(-90))
      VStack(spacing: 0) {
        Text(appNumber(m.value)).font(.system(size: size * 0.24, weight: .bold, design: .rounded)).minimumScaleFactor(0.6)
        Text(appText("de %@", appNumber(m.goal))).font(.system(size: size * 0.11)).foregroundStyle(.secondary)
      }
    }
    .frame(width: size, height: size)
  }

  private func bar(_ m: MetricValue) -> some View {
    VStack(alignment: .leading, spacing: 3) {
      HStack {
        Label(m.title, systemImage: m.icon).font(.caption2).foregroundStyle(.secondary)
        Spacer()
        Text(verbatim: m.note.map { "\(appNumber(m.value)) · \($0)" } ?? "\(appNumber(m.value))/\(appNumber(m.goal))\(m.unit.isEmpty ? "" : " \(m.unit)")")
          .font(.caption2.monospacedDigit())
          .lineLimit(1)
          .minimumScaleFactor(0.8)
      }
      ProgressView(value: progress(m.value, m.goal)).tint(summaryTint)
    }
  }

  private func small(_ s: HomeSummary) -> some View {
    VStack(alignment: .leading, spacing: 6) {
      streakLabel(s)
      Spacer(minLength: 0)
      HStack { Spacer(); mainRing(s, size: 78); Spacer() }
      Spacer(minLength: 0)
      Text(s.kcal >= 0 ? appText("kcal de hoy") : appText("Proteína")).font(.caption2).foregroundStyle(.secondary).frame(maxWidth: .infinity)
    }
  }

  private func medium(_ s: HomeSummary) -> some View {
    HStack(spacing: 14) {
      VStack(spacing: 6) {
        mainRing(s, size: 84)
        if let bonus = s.routeBonusKcal, bonus > 0 {
          Label(appText("+%@ ruta", appNumber(bonus)), systemImage: "bolt.fill").font(.caption2).foregroundStyle(.secondary).lineLimit(1)
        } else {
          Text(s.kcal >= 0 ? "kcal" : appText("Proteína")).font(.caption2).foregroundStyle(.secondary)
        }
      }
      VStack(alignment: .leading, spacing: 7) {
        streakLabel(s)
        bar(MetricValue.of(entry.config.first, s, now: entry.date))
        bar(MetricValue.of(entry.config.second, s, now: entry.date))
        if let routine = s.nextRoutine {
          Label(appText("Hoy: %@", routine), systemImage: "dumbbell.fill").font(.caption2.weight(.medium)).lineLimit(1)
        }
      }
    }
  }

  private func rectangular(_ s: HomeSummary) -> some View {
    let m = MetricValue.of(entry.config.first, s, now: entry.date)
    return VStack(alignment: .leading, spacing: 2) {
      if s.streak >= 0 { Label(appText("%d días de racha", s.streak), systemImage: "flame.fill").font(.caption.weight(.semibold)) }
      Text(verbatim: "\(s.kcal >= 0 ? "\(appText("%@ de %@ kcal", appNumber(s.kcal), appNumber(s.kcalMin))) · " : "")\(appNumber(m.value))\(m.unit.isEmpty ? "" : " \(m.unit)") \(m.title.lowercased())").font(.caption2)
      if let routine = s.nextRoutine { Text(appText("Hoy: %@", routine)).font(.caption2).lineLimit(1) }
    }
  }

  private func circular(_ s: HomeSummary) -> some View {
    Gauge(value: progress(main(s).value, main(s).goal)) {
      Image(systemName: "flame.fill")
    } currentValueLabel: {
      Text(s.streak >= 0 ? "\(s.streak)" : appNumber(main(s).value)).minimumScaleFactor(0.5)
    }
    .gaugeStyle(.accessoryCircularCapacity)
  }
}
