// Extensión de widgets: las actividades en vivo del temporizador del descanso y de
// la ruta en curso, y el resumen del día para la pantalla de inicio.

import SwiftUI
import WidgetKit

@main
struct RestTimerWidgetBundle: WidgetBundle {
  var body: some Widget {
    RestTimerLiveActivity()
    RouteLiveActivity()
    HomeSummaryWidget()
  }
}
