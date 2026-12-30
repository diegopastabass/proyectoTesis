/// Cómo se salta entre pestañas sin perder lo que hay en cada una.
///
/// Cada pestaña conserva su pantalla, su posición y lo escrito al cambiar a otra
/// (ver router.dart). Aquí están los saltos que necesitan algo más que una ruta y los
/// editores que preguntan antes de perder cambios.
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/nutrition/models.dart';
import '../ui/widgets.dart';

extension SectionNavigation on BuildContext {
  /// Abre una pantalla de una pestaña (una sesión, un ejercicio…). Dentro de las pestañas
  /// se apila, y volver regresa aquí; desde una pantalla completa se cambia a su pestaña.
  void openSection(String route) => StatefulNavigationShell.maybeOf(this) == null ? go(route) : push(route);

  /// Muestra el diario en ese día.
  void openDiary(String date) => go('/?d=$date', extra: newRequest());

  /// Abre Registrar en ese día y, si se indica, en esa comida. Lo que ya estaba escrito
  /// en la lista se conserva.
  void openLog({required String date, MealSlot? meal}) => go('/registrar?d=$date${meal == null ? '' : '&m=${meal.name}'}', extra: newRequest());
}

/// Marca de cada salto. Pedir dos veces el mismo día es la misma ruta: con la marca, la
/// pantalla (que sigue viva y pudo quedar en otro día) sabe que se lo pidieron de nuevo.
int newRequest() => DateTime.now().microsecondsSinceEpoch;

// ---------------------------------------------------------------------------
// Cambios sin guardar
// ---------------------------------------------------------------------------

/// Editores abiertos con cambios sin guardar. La barra de pestañas lo consulta antes de
/// volver al inicio de una pestaña, que cierra lo que tenga abierto encima.
class OpenEditors {
  final _dirty = <Object, String>{};

  bool dirtyIn(String section) => _dirty.containsValue(section);
}

final openEditorsProvider = Provider<OpenEditors>((ref) => OpenEditors());

/// Pregunta antes de perder lo que no se guardó. true = salir igual.
Future<bool> confirmLeave(BuildContext context) =>
    confirm(context, 'Tienes cambios sin guardar. Si sales, se pierden.', accept: 'Salir sin guardar', destructive: true);

/// Envuelve un editor: con cambios sin guardar, volver atrás (botón o gesto) pregunta
/// primero. `section` es la pestaña a la que se vuelve.
class UnsavedGuard extends ConsumerStatefulWidget {
  const UnsavedGuard({super.key, required this.section, required this.dirty, required this.child});

  final String section;
  final bool dirty;
  final Widget child;

  @override
  ConsumerState<UnsavedGuard> createState() => _UnsavedGuardState();
}

class _UnsavedGuardState extends ConsumerState<UnsavedGuard> {
  late final OpenEditors _editors = ref.read(openEditorsProvider);

  void _sync() => widget.dirty ? _editors._dirty[this] = widget.section : _editors._dirty.remove(this);

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(UnsavedGuard old) {
    super.didUpdateWidget(old);
    _sync();
  }

  @override
  void dispose() {
    _editors._dirty.remove(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: !widget.dirty,
        onPopInvokedWithResult: (didPop, _) async {
          if (didPop || !await confirmLeave(context) || !context.mounted) return;
          context.go(widget.section);
        },
        child: widget.child,
      );
}
