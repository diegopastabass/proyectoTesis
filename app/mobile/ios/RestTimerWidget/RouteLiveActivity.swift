// La ruta en curso fuera de la app: pantalla bloqueada e isla dinámica. Tiempo
// (lo hace avanzar el sistema), distancia y cuándo toca comer, con el botón "Comí".
// Poca información a propósito: se mira de reojo mientras se entrena.

import ActivityKit
import AppIntents
import SwiftUI
import WidgetKit

struct RouteLiveActivity: Widget {
  var body: some WidgetConfiguration {
    ActivityConfiguration(for: RouteActivityAttributes.self) { context in
      RouteLockScreenView(context: context)
        .activityBackgroundTint(Color.black.opacity(0.55))
        .activitySystemActionForegroundColor(RestTimerStyle.tint)
    } dynamicIsland: { context in
      let tint = RestTimerStyle.tint
      let state = context.state
      return DynamicIsland {
        DynamicIslandExpandedRegion(.leading) {
          Label {
            RouteElapsed(state: state)
          } icon: {
            Image(systemName: RouteActivityStyle.icon(context.attributes.discipline))
          }
          .font(.title3.weight(.semibold))
          .monospacedDigit()
          .foregroundStyle(tint)
          .padding(.leading, 4)
        }
        DynamicIslandExpandedRegion(.trailing) {
          Text(RouteActivityStyle.distance(state.distanceM))
            .font(.title3.weight(.semibold))
            .monospacedDigit()
            .padding(.trailing, 4)
        }
        DynamicIslandExpandedRegion(.bottom) {
          if state.nextFuelAt != nil {
            RouteFuelRow(state: state, tint: tint).padding(.top, 4)
          }
        }
      } compactLeading: {
        Image(systemName: RouteActivityStyle.icon(context.attributes.discipline)).foregroundStyle(tint)
      } compactTrailing: {
        RouteElapsed(state: state)
          .monospacedDigit()
          .foregroundStyle(tint)
          .frame(maxWidth: 56)
      } minimal: {
        Image(systemName: RouteActivityStyle.icon(context.attributes.discipline)).foregroundStyle(tint)
      }
      .keylineTint(tint)
    }
  }
}

/// Tiempo activo: corre solo, o fijo en pausa.
struct RouteElapsed: View {
  let state: RouteActivityAttributes.ContentState

  var body: some View {
    if state.paused {
      Text(Duration.seconds(state.elapsedS).formatted(.time(pattern: state.elapsedS >= 3600 ? .hourMinuteSecond : .minuteSecond)))
    } else {
      Text(timerInterval: state.elapsedFrom...Date.distantFuture, countsDown: false)
    }
  }
}

/// "Comer en 12:30 · 20 g de carbohidratos" con el botón "Comí".
struct RouteFuelRow: View {
  let state: RouteActivityAttributes.ContentState
  let tint: Color

  var body: some View {
    HStack(spacing: 10) {
      Image(systemName: "fork.knife").foregroundStyle(tint)
      VStack(alignment: .leading, spacing: 1) {
        if let at = state.nextFuelAt, !state.paused {
          if at > Date() {
            HStack(spacing: 4) {
              Text(appText("Comer en"))
              Text(timerInterval: Date()...at, countsDown: true).monospacedDigit()
            }
            .font(.subheadline.weight(.semibold))
          } else {
            Text(appText("Hora de comer")).font(.subheadline.weight(.semibold))
          }
        } else {
          Text(appText("En pausa")).font(.subheadline.weight(.semibold))
        }
        if let dose = state.dose {
          Text(dose).font(.caption).foregroundStyle(.secondary).lineLimit(1)
        }
      }
      Spacer(minLength: 4)
      if #available(iOS 17.0, *) {
        Button(intent: RouteFuelEatIntent()) {
          Text(appText("Comí")).font(.subheadline.weight(.semibold))
        }
        .buttonStyle(.borderedProminent)
        .tint(tint)
      }
    }
  }
}

struct RouteLockScreenView: View {
  let context: ActivityViewContext<RouteActivityAttributes>

  var body: some View {
    let state = context.state
    let tint = RestTimerStyle.tint
    VStack(alignment: .leading, spacing: 10) {
      HStack {
        Label(context.attributes.title, systemImage: RouteActivityStyle.icon(context.attributes.discipline))
          .font(.subheadline.weight(.semibold))
          .foregroundStyle(tint)
          .lineLimit(1)
        Spacer()
        if state.paused {
          Text(appText("EN PAUSA")).font(.caption2.weight(.bold)).foregroundStyle(.orange)
        }
      }
      HStack(alignment: .firstTextBaseline) {
        RouteElapsed(state: state)
          .font(.system(size: 34, weight: .bold, design: .rounded))
          .monospacedDigit()
        Spacer()
        Text(RouteActivityStyle.distance(state.distanceM))
          .font(.system(size: 24, weight: .semibold, design: .rounded))
          .monospacedDigit()
      }
      .foregroundStyle(.white)
      if state.nextFuelAt != nil {
        RouteFuelRow(state: state, tint: tint).foregroundStyle(.white)
      }
    }
    .padding(16)
  }
}
