/// Fotos de progreso (R25.5): siempre la misma pose, con una silueta como guía, y una
/// comparación que se desliza. Viven solo en el teléfono y se pueden proteger con Face ID.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../app/pages.dart';
import '../../app/privacy.dart';
import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/body/energy.dart';
import '../../core/body/photos.dart';
import '../../core/common/date.dart';
import '../../data/local/photo_store.dart';
import '../../l10n/l10n.dart';
import '../../platform/platform_providers.dart';
import '../../ui/body_map.dart';
import '../../ui/format.dart';
import '../../ui/macros.dart' show DateNav;
import '../../ui/pose_guide.dart';
import '../../ui/sim_widgets.dart' show BottomActions;
import '../../ui/widgets.dart';

/// Elegir una foto de la galería (en las pruebas se reemplaza).
final galleryProvider = Provider<Future<Uint8List?> Function()>((ref) => () async {
      final file = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1440, maxHeight: 1440, imageQuality: 85, requestFullMetadata: false);
      return file?.readAsBytes();
    });

void _push(BuildContext context, Widget page) => Navigator.of(context, rootNavigator: true).push(AppPageRoute<void>(page));

class ProgressPhotosCard extends ConsumerWidget {
  const ProgressPhotosCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final photos = ref.watch(progressPhotosProvider).value ?? const <ProgressPhoto>[];
    final pair = defaultPair([for (final p in photos) p.pose]);
    return AppCard(
      padding: const EdgeInsets.fromLTRB(14, 6, 6, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(Icons.photo_library_outlined, size: 20, color: c.primary),
          const SizedBox(width: 10),
          Expanded(
            child: SideBySide(
              Text(l10n.body.progressPhotos, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, letterSpacing: -0.2, color: c.fgStrong)),
              TextButton.icon(onPressed: () => _push(context, const NewPhotoPage()), icon: const Icon(Icons.add_a_photo_outlined, size: 18), label: Text(l10n.body.add)),
            ),
          ),
        ]),
        Padding(
          padding: const EdgeInsets.only(right: 8),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(photos.isEmpty ? l10n.body.photosHint : l10n.body.photosPrivate, style: TextStyle(fontSize: 13, color: c.muted, height: 1.35)),
            if (photos.isNotEmpty) ...[
              const SizedBox(height: 10),
              SizedBox(
                height: 168,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: photos.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  // La más reciente primero.
                  itemBuilder: (_, i) => _Thumb(photo: photos[photos.length - 1 - i], onTap: () => _push(context, PhotoViewer(initial: photos.length - 1 - i))),
                ),
              ),
              if (pair != null) ...[
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () => _push(context, ComparePhotosPage(before: pair.before, after: pair.after)),
                  icon: const Icon(Icons.compare, size: 18),
                  label: Text(l10n.body.compare),
                ),
              ] else ...[
                const SizedBox(height: 8),
                Text(l10n.tracking.needTwo, style: TextStyle(fontSize: 12.5, color: c.muted)),
              ],
            ],
          ]),
        ),
      ]),
    );
  }
}

class _Thumb extends StatelessWidget {
  const _Thumb({required this.photo, required this.onTap});

  final ProgressPhoto photo;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final pose = photo.pose;
    return Semantics(
      container: true,
      button: true,
      excludeSemantics: true,
      label: [l10n.body.photoFrom(shortDate(photo.date)), if (pose != null) l10n.tracking.pose(pose)].join(', '),
      onTap: onTap,
      child: GestureDetector(
        onTap: onTap,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: SizedBox(
            width: 126,
            child: Stack(fit: StackFit.expand, children: [
              Image(image: ResizeImage(photo.image, width: 380), fit: BoxFit.cover),
              Align(
                alignment: Alignment.bottomCenter,
                child: Container(
                  width: double.infinity,
                  color: Colors.black54,
                  padding: const EdgeInsets.symmetric(vertical: 3, horizontal: 4),
                  child: Text(
                    [shortDate(photo.date), if (pose != null) l10n.tracking.pose(pose)].join(' · '),
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11.5, color: Colors.white),
                  ),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Sacar o elegir una foto, con la silueta de la pose y la última de esa pose como guía.
class NewPhotoPage extends ConsumerStatefulWidget {
  const NewPhotoPage({super.key});

  @override
  ConsumerState<NewPhotoPage> createState() => _NewPhotoPageState();
}

class _NewPhotoPageState extends ConsumerState<NewPhotoPage> {
  PhotoPose _pose = PhotoPose.front;
  String _date = todayKey();
  Uint8List? _photo;
  bool _busy = false;

  BodyFigure get _figure => (ref.read(bodyProfileProvider).value ?? const BodyProfile()).figure;

  ProgressPhoto? get _last => (ref.read(progressPhotosProvider).value ?? const <ProgressPhoto>[]).where((p) => p.pose == _pose).lastOrNull;

  Future<void> _take() async {
    final device = ref.read(deviceServiceProvider);
    setState(() => _busy = true);
    Uint8List? photo;
    await runGuarded(context, () async {
      final art = await ref.read(bodyArtProvider.future);
      final guide = await poseGuidePng(art, _pose, _figure);
      final last = _last;
      final previous = last == null ? null : last.bytes ?? await ref.read(progressPhotosProvider.notifier).read(last.id);
      if (guide == null) return;
      photo = await device.posePhoto(
        guide: guide,
        ghost: previous,
        labels: {
          'cancel': l10n.tracking.cancel,
          'shoot': l10n.tracking.takePhoto,
          'timer': l10n.tracking.timer,
          'flip': l10n.tracking.flipCamera,
          'previous': l10n.tracking.previousPhoto,
        },
      );
    });
    if (!mounted) return;
    setState(() {
      _busy = false;
      _photo = photo ?? _photo;
    });
  }

  Future<void> _pick() async {
    Uint8List? photo;
    await runGuarded(context, () async => photo = await ref.read(galleryProvider)());
    if (mounted && photo != null) setState(() => _photo = photo);
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    final ok = await runGuarded(context, () => ref.read(progressPhotosProvider.notifier).add(_date, _photo!, pose: _pose), success: l10n.body.photoSaved);
    if (!mounted) return;
    ok ? Navigator.pop(context) : setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = l10n.tracking;
    final camera = ref.watch(guidedCameraProvider).value ?? false;
    final last = _last;
    final photo = _photo;
    return Scaffold(
      appBar: AppBar(title: BarTitle(l10n.body.progressPhoto)),
      bottomNavigationBar: BottomActions(children: [
        if (photo != null) ...[
          FilledButton(onPressed: _busy ? null : _save, child: Text(t.savePhoto)),
          OutlinedButton(onPressed: _busy ? null : () => setState(() => _photo = null), child: Text(t.retake)),
        ] else ...[
          if (camera) FilledButton.icon(onPressed: _busy ? null : _take, icon: const Icon(Icons.photo_camera_outlined), label: Text(t.takePhoto)),
          if (camera)
            OutlinedButton.icon(onPressed: _busy ? null : _pick, icon: const Icon(Icons.photo_library_outlined), label: Text(t.fromLibrary))
          else
            FilledButton.icon(onPressed: _busy ? null : _pick, icon: const Icon(Icons.photo_library_outlined), label: Text(t.fromLibrary)),
        ],
      ]),
      body: PageBody(gap: 14, children: [
        AppSegmented<PhotoPose>(value: _pose, segments: {for (final p in PhotoPose.values) p: Text(t.pose(p))}, onChanged: (p) => setState(() => _pose = p)),
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 330),
            child: AspectRatio(
              aspectRatio: 3 / 4,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: ColoredBox(
                  color: c.surface2,
                  child: Stack(fit: StackFit.expand, children: [
                    if (photo != null)
                      Image.memory(photo, fit: BoxFit.cover, semanticLabel: l10n.body.progressPhoto)
                    else if (last != null)
                      Opacity(opacity: 0.45, child: Image(image: last.image, fit: BoxFit.cover, excludeFromSemantics: true)),
                    PoseGuide(pose: _pose, figure: _figure, onPhoto: photo != null || last != null),
                  ]),
                ),
              ),
            ),
          ),
        ),
        Text(
          [t.photoTips, if (photo == null && last != null) t.lastPose].join(' '),
          style: TextStyle(fontSize: 13.5, height: 1.45, color: c.fg),
        ),
        SideBySide(
          Text(t.measuredOn, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.fgStrong)),
          DateNav(date: _date, past: true, onChanged: (d) => setState(() => _date = d)),
        ),
      ]),
    );
  }
}

/// Hay una cámara que pueda mostrar la silueta encima (un iPhone de verdad).
final guidedCameraProvider = FutureProvider<bool>((ref) => ref.watch(deviceServiceProvider).hasCamera());

/// Tapa las fotos en el selector de apps y cuando la app deja de estar a la vista.
class _Curtain extends StatefulWidget {
  const _Curtain({required this.child});

  final Widget child;

  @override
  State<_Curtain> createState() => _CurtainState();
}

class _CurtainState extends State<_Curtain> with WidgetsBindingObserver {
  bool _away = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) => setState(() => _away = state != AppLifecycleState.resumed);

  @override
  Widget build(BuildContext context) => Stack(fit: StackFit.expand, children: [
        widget.child,
        if (_away) const ColoredBox(color: Colors.black),
      ]);
}

/// Cierra la pantalla si se vuelve a bloquear mientras estaba abierta.
void _closeWhenLocked(BuildContext context, WidgetRef ref) => ref.listen(bodyLockProvider, (_, locked) {
      if (locked) Navigator.of(context).popUntil((r) => r.isFirst || r is! AppPageRoute<void>);
    });

/// Fotos a pantalla completa (deslizar para pasar), con la pose, borrar y «Deshacer».
class PhotoViewer extends ConsumerStatefulWidget {
  const PhotoViewer({super.key, required this.initial});

  final int initial;

  @override
  ConsumerState<PhotoViewer> createState() => _PhotoViewerState();
}

class _PhotoViewerState extends ConsumerState<PhotoViewer> {
  late final _pages = PageController(initialPage: widget.initial);
  late int _index = widget.initial;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  Future<void> _delete(ProgressPhoto photo) async {
    final notifier = ref.read(progressPhotosProvider.notifier);
    final messenger = ScaffoldMessenger.of(context);
    final colors = context.colors;
    final bytes = await notifier.remove(photo.id);
    if (!mounted) return;
    Navigator.pop(context);
    if (bytes != null) {
      showUndoOn(messenger, colors, l10n.body.photoDeleted(shortDate(photo.date)), () => notifier.add(photo.date, bytes, pose: photo.pose).ignore());
    }
  }

  @override
  Widget build(BuildContext context) {
    _closeWhenLocked(context, ref);
    final photos = ref.watch(progressPhotosProvider).value ?? const <ProgressPhoto>[];
    if (photos.isEmpty) return const Scaffold(backgroundColor: Colors.black);
    final i = _index.clamp(0, photos.length - 1);
    final photo = photos[i];
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(capitalize(weekdayDateYear(photo.date)), style: const TextStyle(fontSize: 16, color: Colors.white)),
        actions: [
          Semantics(container: true, button: true, child: PopupMenuButton<PhotoPose>(
            tooltip: l10n.tracking.choosePose,
            initialValue: photo.pose,
            onSelected: (p) => ref.read(progressPhotosProvider.notifier).setPose(photo.id, p).ignore(),
            itemBuilder: (_) => [for (final p in PhotoPose.values) PopupMenuItem(value: p, child: Text(l10n.tracking.pose(p)))],
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
              child: Row(children: [
                Text(photo.pose == null ? l10n.tracking.noPose : l10n.tracking.pose(photo.pose!), style: const TextStyle(color: Colors.white, fontSize: 14)),
                const Icon(Icons.expand_more, color: Colors.white, size: 18),
              ]),
            ),
          )),
          IconButton(tooltip: l10n.body.deletePhoto, icon: const Icon(Icons.delete_outline), onPressed: () => _delete(photo)),
        ],
      ),
      body: _Curtain(
        child: PageView.builder(
          controller: _pages,
          itemCount: photos.length,
          onPageChanged: (p) => setState(() => _index = p),
          itemBuilder: (_, p) => InteractiveViewer(
            child: Center(child: Image(image: photos[p].image, fit: BoxFit.contain, semanticLabel: l10n.body.photoFrom(shortDate(photos[p].date)))),
          ),
        ),
      ),
    );
  }
}

/// Dos fotos, una sobre la otra: al deslizar el divisor se ve el cambio en el mismo lugar.
class ComparePhotosPage extends ConsumerStatefulWidget {
  const ComparePhotosPage({super.key, required this.before, required this.after});

  final int before;
  final int after;

  @override
  ConsumerState<ComparePhotosPage> createState() => _ComparePhotosPageState();
}

class _ComparePhotosPageState extends ConsumerState<ComparePhotosPage> {
  late int _before = widget.before;
  late int _after = widget.after;

  @override
  Widget build(BuildContext context) {
    _closeWhenLocked(context, ref);
    final photos = ref.watch(progressPhotosProvider).value ?? const <ProgressPhoto>[];
    if (photos.length < 2) return const Scaffold(backgroundColor: Colors.black);
    final before = _before.clamp(0, photos.length - 1);
    final after = _after.clamp(0, photos.length - 1);
    final days = daysBetween(photos[before].date, photos[after].date);

    Widget choose(String label, int index, ValueChanged<int> onPick) => Expanded(
          child: Column(children: [
            Text(label, style: const TextStyle(fontSize: 13, color: Colors.white70)),
            DropdownButton<int>(
              value: index,
              isExpanded: true,
              alignment: Alignment.center,
              dropdownColor: Colors.grey.shade900,
              style: const TextStyle(color: Colors.white, fontSize: 15),
              iconEnabledColor: Colors.white70,
              underline: const SizedBox.shrink(),
              items: [
                for (final (k, p) in photos.indexed)
                  DropdownMenuItem(
                    value: k,
                    alignment: Alignment.center,
                    child: Text([shortDate(p.date), if (p.pose != null) l10n.tracking.pose(p.pose!)].join(' · '), overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: (v) => v == null ? null : onPick(v),
            ),
          ]),
        );

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(days > 0 ? l10n.body.beforeAndNowDays(days) : l10n.body.beforeAndNow, style: const TextStyle(fontSize: 16, color: Colors.white)),
      ),
      body: SafeArea(
        child: _Curtain(
          child: Column(children: [
            Expanded(child: PhotoSlider(before: photos[before].image, after: photos[after].image)),
            const SizedBox(height: 8),
            Text(l10n.tracking.compareHint, style: const TextStyle(fontSize: 12.5, color: Colors.white60)),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 8),
              child: Row(children: [
                choose(l10n.body.before, before, (v) => setState(() => _before = v)),
                const SizedBox(width: 12),
                choose(l10n.body.now, after, (v) => setState(() => _after = v)),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

/// El divisor: a la izquierda «antes», a la derecha «ahora».
class PhotoSlider extends StatefulWidget {
  const PhotoSlider({super.key, required this.before, required this.after});

  final ImageProvider before;
  final ImageProvider after;

  @override
  State<PhotoSlider> createState() => _PhotoSliderState();
}

class _PhotoSliderState extends State<PhotoSlider> {
  double _at = 0.5;

  void _move(double at) => setState(() => _at = at.clamp(0.0, 1.0));

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      slider: true,
      label: l10n.tracking.compareSlider,
      value: l10n.tracking.percentNow((100 - _at * 100).round()),
      increasedValue: l10n.tracking.percentNow((100 - (_at - 0.1).clamp(0.0, 1.0) * 100).round()),
      decreasedValue: l10n.tracking.percentNow((100 - (_at + 0.1).clamp(0.0, 1.0) * 100).round()),
      onIncrease: () => _move(_at - 0.1),
      onDecrease: () => _move(_at + 0.1),
      child: LayoutBuilder(builder: (context, box) {
        final x = box.maxWidth * _at;
        Widget photo(ImageProvider image) => Image(image: image, fit: BoxFit.contain, width: box.maxWidth, height: box.maxHeight, excludeFromSemantics: true, gaplessPlayback: true);
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onHorizontalDragStart: (_) => HapticFeedback.selectionClick(),
          onHorizontalDragUpdate: (d) => _move(d.localPosition.dx / box.maxWidth),
          onTapUp: (d) => _move(d.localPosition.dx / box.maxWidth),
          child: Stack(children: [
            photo(widget.after),
            ClipRect(clipper: _LeftPart(x), child: photo(widget.before)),
            Positioned(left: x - 1, top: 0, bottom: 0, child: Container(width: 2, color: Colors.white)),
            Positioned(
              left: x - 22,
              top: box.maxHeight / 2 - 22,
              child: Container(
                width: 44,
                height: 44,
                decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle, boxShadow: [BoxShadow(color: Colors.black45, blurRadius: 8)]),
                child: const Icon(Icons.unfold_more_rounded, color: Colors.black87, size: 26).rotated(),
              ),
            ),
          ]),
        );
      }),
    );
  }
}

extension on Widget {
  Widget rotated() => RotatedBox(quarterTurns: 1, child: this);
}

class _LeftPart extends CustomClipper<Rect> {
  _LeftPart(this.width);

  final double width;

  @override
  Rect getClip(Size size) => Rect.fromLTWH(0, 0, width, size.height);

  @override
  bool shouldReclip(_LeftPart old) => old.width != width;
}
