/// Cómo se salta entre secciones sin perder lo que hay en cada una.
///
/// Cada sección conserva su pantalla, su posición y lo escrito al cambiar a otra
/// (ver router.dart). Aquí están los saltos que necesitan algo más que una ruta y los
/// editores que preguntan antes de perder cambios.
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/nutrition/models.dart';
import '../l10n/l10n.dart';
import '../ui/widgets.dart';

extension SectionNavigation on BuildContext {
  /// Abre el detalle de algo de Fuerza (una sesión, un ejercicio) y volver regresa aquí:
  /// dentro del marco se apila en la sección, y desde una pantalla completa se abre sobre
  /// ella. Así se puede consultar un ejercicio sin salir de la sesión en curso.
  void openDetail(String route) => detailOpener(route);

  /// Lo mismo, para usar más tarde: al cerrar una hoja, lo que se tocó para abrirla puede haber
  /// cambiado y su contexto ya no sirve para saltar.
  void Function(String route) get detailOpener {
    final router = GoRouter.of(this);
    final framed = StatefulNavigationShell.maybeOf(this) != null;
    return (route) => router.push(framed ? route : '/ver$route');
  }

  /// Vuelve a la pantalla de abajo. Si no hay (se llegó por un aviso o un acceso directo), abre
  /// `route`.
  void backOr(String route) => canPop() ? pop() : go(route);

  /// Muestra el diario en ese día.
  void openDiary(String date) => go('/diario?d=$date', extra: newRequest());

  /// Abre Registrar en ese día y, si se indica, en esa comida. Lo que ya estaba escrito
  /// en la lista se conserva. `returnTo`: pantalla a la que se vuelve al guardar (si no,
  /// se ve el diario de ese día).
  void openLog({required String date, MealSlot? meal, String? returnTo}) => go(
        Uri(path: '/registrar', queryParameters: {'d': date, 'm': ?meal?.name, 'volver': ?returnTo}).toString(),
        extra: newRequest(),
      );
}

/// Marca de cada salto. Pedir dos veces el mismo día es la misma ruta: con la marca, la
/// pantalla (que sigue viva y pudo quedar en otro día) sabe que se lo pidieron de nuevo.
int newRequest() => DateTime.now().microsecondsSinceEpoch;

// ---------------------------------------------------------------------------
// Cambios sin guardar
// ---------------------------------------------------------------------------

/// Editores abiertos con cambios sin guardar. El marco lo consulta antes de volver al
/// inicio de una sección, que cierra lo que tenga abierto encima.
class OpenEditors {
  final _dirty = <Object, String>{};

  bool dirtyIn(String section) => _dirty.containsValue(section);
}

final openEditorsProvider = Provider<OpenEditors>((ref) => OpenEditors());

/// Pregunta antes de perder lo que no se guardó. true = salir igual.
Future<bool> confirmLeave(BuildContext context) =>
    confirm(context, l10n.common.unsavedChanges, accept: l10n.common.leaveUnsaved, destructive: true);

/// Envuelve un editor: con cambios sin guardar, volver atrás (botón o gesto) pregunta
/// primero. `section` es la sección a la que se vuelve.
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
