import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/cardio_providers.dart';
import '../../app/providers.dart';
import '../../app/sim_providers.dart';
import '../../app/theme.dart';
import '../../core/common/units.dart';
import '../../data/repositories.dart';
import '../../platform/capability.dart';
import '../../platform/platform_providers.dart';
import '../../ui/widgets.dart';
import '../../data/ai/ai_service.dart';

class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final user = ref.watch(sessionUserProvider);
    final backend = ref.watch(backendProvider).kind;
    final theme = ref.watch(themeModeProvider);
    final weightUnit = ref.watch(weightUnitProvider);
    final ai = ref.watch(aiServiceProvider);
    final capabilities = ref.watch(capabilitiesProvider);
    final preview = ref.watch(previewEnabledProvider);
    final plan = ref.watch(simProvider).plan;

    return Scaffold(
      appBar: AppBar(title: const Text('Ajustes')),
      body: PageBody(children: [
        if (user != null)
          AppCard(
            padding: const EdgeInsets.all(12),
            child: Row(children: [
              CircleAvatar(
                backgroundColor: c.primarySoft,
                foregroundImage: user.photoUrl != null ? NetworkImage(user.photoUrl!) : null,
                child: Text(user.initial, style: TextStyle(color: c.primary, fontWeight: FontWeight.w600)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(user.label, style: TextStyle(fontWeight: FontWeight.w600, color: c.fgStrong)),
                  if (user.email != null) Text(user.email!, style: TextStyle(fontSize: 12, color: c.muted)),
                ]),
              ),
              TextButton.icon(
                onPressed: () async {
                  if (await confirm(context, '¿Cerrar sesión?', accept: 'Cerrar sesión')) {
                    await ref.read(backendProvider).auth.signOut();
                  }
                },
                icon: const Icon(Icons.logout, size: 18),
                label: const Text('Salir'),
              ),
            ]),
          ),
        CardList(children: [
          ListTile(
            onTap: () => context.push('/perfil'),
            leading: const Icon(Icons.accessibility_new),
            title: Text('Perfil corporal', style: TextStyle(fontSize: 14, color: c.fgStrong)),
            subtitle: Text('Estatura, edad y actividad para estimar tu gasto calórico', style: TextStyle(fontSize: 12, color: c.muted)),
            trailing: Icon(Icons.chevron_right, color: c.faint),
          ),
          ListTile(
            onTap: () => context.push('/bienvenida/plan'),
            leading: const Icon(Icons.insights),
            title: Text('Mi plan semanal', style: TextStyle(fontSize: 14, color: c.fgStrong)),
            subtitle: Text('Cuestionario inicial y semana sugerida de fuerza y cardio', style: TextStyle(fontSize: 12, color: c.muted)),
            trailing: Icon(Icons.chevron_right, color: c.faint),
          ),
          ListTile(
            onTap: () => context.push('/notificaciones'),
            leading: const Icon(Icons.notifications_none),
            title: Text('Notificaciones', style: TextStyle(fontSize: 14, color: c.fgStrong)),
            subtitle: Text('Recordatorios de comidas, entrenamientos y racha', style: TextStyle(fontSize: 12, color: c.muted)),
            trailing: Icon(Icons.chevron_right, color: c.faint),
          ),
          ListTile(
            onTap: () => context.push('/actividad'),
            leading: const Icon(Icons.local_fire_department_outlined),
            title: Text('Racha y calendario', style: TextStyle(fontSize: 14, color: c.fgStrong)),
            subtitle: Text('Días con comidas o entrenamientos registrados', style: TextStyle(fontSize: 12, color: c.muted)),
            trailing: Icon(Icons.chevron_right, color: c.faint),
          ),
        ]),
        if (preview)
          CardList(children: [
            ListTile(
              onTap: () => context.push(plan == SimPlan.free ? '/premium' : '/premium/suscripcion'),
              leading: const Icon(Icons.workspace_premium_outlined),
              title: Text(plan == SimPlan.free ? 'Plan premium' : 'Mi suscripción', style: TextStyle(fontSize: 14, color: c.fgStrong)),
              subtitle: Text(plan == SimPlan.free ? 'Qué incluye y cuánto cuesta' : 'Plan, próximo cobro y cancelación', style: TextStyle(fontSize: 12, color: c.muted)),
              trailing: Icon(Icons.chevron_right, color: c.faint),
            ),
            ListTile(
              onTap: () => context.push('/ajustes/datos'),
              leading: const Icon(Icons.shield_outlined),
              title: Text('Mis datos y privacidad', style: TextStyle(fontSize: 14, color: c.fgStrong)),
              subtitle: Text('Permisos, corrección de datos y eliminación de la cuenta', style: TextStyle(fontSize: 12, color: c.muted)),
              trailing: Icon(Icons.chevron_right, color: c.faint),
            ),
            ListTile(
              onTap: () => context.push('/bienvenida/terminos'),
              leading: const Icon(Icons.flag_outlined),
              title: Text('Términos de uso', style: TextStyle(fontSize: 14, color: c.fgStrong)),
              subtitle: Text('El recorrido al crear una cuenta nueva: términos, cuestionario y plan', style: TextStyle(fontSize: 12, color: c.muted)),
              trailing: Icon(Icons.chevron_right, color: c.faint),
            ),
          ]),
        const SectionTitle('Apariencia'),
        AppSegmented<ThemeMode>(
          value: theme,
          segments: const {
            ThemeMode.system: Row(mainAxisSize: MainAxisSize.min, children: [Icon(Icons.brightness_auto), SizedBox(width: 6), Text('Sistema')]),
            ThemeMode.light: Row(mainAxisSize: MainAxisSize.min, children: [Icon(Icons.light_mode), SizedBox(width: 6), Text('Claro')]),
            ThemeMode.dark: Row(mainAxisSize: MainAxisSize.min, children: [Icon(Icons.dark_mode), SizedBox(width: 6), Text('Oscuro')]),
          },
          onChanged: (m) => ref.read(themeModeProvider.notifier).set(m),
        ),
        const SectionTitle('Unidades'),
        AppSegmented<WeightUnit>(
          value: weightUnit,
          segments: const {
            WeightUnit.kg: Text('Kilos (kg)'),
            WeightUnit.lb: Text('Libras (lb)'),
          },
          onChanged: (u) => ref.read(weightUnitProvider.notifier).set(u),
        ),
        Text(
          'Unidad para los ejercicios nuevos y los totales de Fuerza. Si una máquina está en la otra unidad, cámbiala en el '
          'menú del ejercicio (⋮) durante el entrenamiento: la app la recuerda para la próxima vez. Todo se guarda en kg, '
          'así que cambiar de unidad no altera tu historial.',
          style: TextStyle(fontSize: 11, color: c.faint, height: 1.4),
        ),
        const SectionTitle('Rutas'),
        CardList(children: [
          SwitchListTile.adaptive(
            value: ref.watch(routeBonusEnabledProvider),
            onChanged: (on) => ref.read(routeBonusEnabledProvider.notifier).set(on),
            secondary: Icon(Icons.bolt, color: c.primary),
            title: Text('Sumar las rutas a la meta del día', style: TextStyle(fontSize: 14, color: c.fgStrong)),
            subtitle: Text('El gasto de cada ruta sube tus calorías y carbohidratos de ese día', style: TextStyle(fontSize: 12, color: c.muted)),
          ),
          SwitchListTile.adaptive(
            value: ref.watch(routeLiveActivityEnabledProvider),
            onChanged: (on) => ref.read(routeLiveActivityEnabledProvider.notifier).set(on),
            secondary: Icon(Icons.lock_clock, color: c.primary),
            title: Text('Ruta en la pantalla bloqueada', style: TextStyle(fontSize: 14, color: c.fgStrong)),
            subtitle: Text('Tiempo, distancia y cuándo comer, también en la isla dinámica', style: TextStyle(fontSize: 12, color: c.muted)),
          ),
        ]),
        Text(
          'Si sumas las rutas, elige tu nivel de actividad en Perfil corporal sin contarlas, para no sumar dos veces el mismo gasto.',
          style: TextStyle(fontSize: 11, color: c.faint, height: 1.4),
        ),
        const SectionTitle('Asistente de IA'),
        AppCard(
          padding: const EdgeInsets.all(12),
          child: Row(children: [
            Icon(Icons.auto_awesome, color: ai.mode == AiMode.off ? c.faint : c.primary),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                switch (ai.mode) {
                  AiMode.gemini => 'Activo, con Gemini de Google. Lee comidas en fotos o palabras, etiquetas y sesiones contadas, y traduce instrucciones. Solo envía algo cuando se lo pides.',
                  AiMode.demo => 'Modo demostración: el asistente responde con ejemplos, sin enviar nada.',
                  AiMode.off => 'No está disponible en esta versión. Puedes registrar tus comidas y tus sesiones a mano.',
                },
                style: TextStyle(fontSize: 13, color: c.fg),
              ),
            ),
          ]),
        ),
        const SectionTitle('Integraciones del sistema'),
        AsyncView(
          capabilities,
          builder: (map) => CardList(children: [
            // Lo que la app todavía no hace no se anuncia.
            for (final entry in map.entries)
              if (entry.value != CapabilityStatus.notImplemented) _CapabilityRow(capability: entry.key, status: entry.value),
          ]),
        ),
        Text(
          'Apple Salud entrega los pasos del Diario. Los permisos se cambian en la app Salud › tu perfil › Apps › NutriApp, '
          'o en Ajustes de iOS.',
          style: TextStyle(fontSize: 11, color: c.faint, height: 1.4),
        ),
        const SectionTitle('Datos'),
        AppCard(
          padding: const EdgeInsets.all(12),
          child: Row(children: [
            Icon(backend == BackendKind.firebase ? Icons.cloud_done_outlined : Icons.science_outlined, color: c.muted),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                switch (backend) {
                  BackendKind.firebase => 'Tus registros se guardan en tu cuenta. Sin internet quedan en el teléfono y se envían al volver la conexión.',
                  BackendKind.emulator => 'Conectado al emulador local de Firebase (los datos se borran al detenerlo).',
                  BackendKind.memory => 'Modo demostración: los datos viven en memoria y se borran al cerrar la app.',
                },
                style: TextStyle(fontSize: 13, color: c.fg),
              ),
            ),
          ]),
        ),
      ]),
    );
  }
}

class _CapabilityRow extends ConsumerWidget {
  const _CapabilityRow({required this.capability, required this.status});

  final Capability capability;
  final CapabilityStatus status;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final icon = switch (capability) {
      Capability.health => Icons.favorite_border,
      Capability.pedometer => Icons.directions_walk,
      Capability.location => Icons.location_on_outlined,
      Capability.camera => Icons.qr_code_scanner,
      Capability.notifications => Icons.notifications_none,
    };
    final connectable = capability == Capability.health || capability == Capability.notifications;
    final (text, color) = switch (status) {
      CapabilityStatus.granted => (capability == Capability.health ? 'Conectado' : 'Activo', c.success),
      CapabilityStatus.denied => ('Sin permiso', c.danger),
      CapabilityStatus.notDetermined => (connectable ? 'Conectar' : 'Se pide al usarla', connectable ? c.primary : c.muted),
      CapabilityStatus.notImplemented || CapabilityStatus.unsupported => ('No disponible aquí', c.faint),
    };
    final canConnect = connectable && status == CapabilityStatus.notDetermined;
    return ListTile(
      onTap: canConnect
          ? () => runGuarded(context, () => capability == Capability.health ? connectHealth(ref) : requestNotifications(ref))
          : null,
      leading: Icon(icon),
      title: Text(capability.label, style: TextStyle(fontSize: 14, color: c.fgStrong)),
      subtitle: Text(capability.purpose, style: TextStyle(fontSize: 12, color: c.muted)),
      trailing: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(color: color.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(6)),
        child: Text(text, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: c.fgStrong)),
      ),
    );
  }
}
