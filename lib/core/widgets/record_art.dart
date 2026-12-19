import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/catalog/music_catalog.dart';

import 'package:material_ui/material_ui.dart';

import '../../features/catalog/album_data.dart';

const _portraits = <String, int>{
  'Nova Lane': 0,
  'Orchard Vale': 1,
  'Saint Static': 6,
  'Maré Sol': 3,
  'Violet Relay': 2,
  'West of Arden': 4,
  'Olive Coast': 7,
  'June Harbor': 5,
};
const _covers = <String, int>{
  'violet-skies': 8,
  'the-long-way': 10,
  'glass-hours': 9,
  'soft-tides': 13,
  'night-service': 12,
  'open-window': 14,
  'after-the-bridge': 11,
  'blue-hour': 15,
};

class RecordArt extends StatelessWidget {
  const RecordArt({
    super.key,
    required this.color,
    this.rotation = 0,
    this.radius = 12,
    this.initials,
    this.artist,
    this.track,
    this.photo,
    this.alignment = Alignment.center,
  });

  final Color color;
  final double rotation;
  final double radius;
  final String? initials, artist, track;
  final int? photo;
  final Alignment alignment;
  static final _albumTracks = {
    for (final a in albumData)
      for (final t in a['tracks'] as List) t['id'] as String: a,
  };

  @override
  Widget build(BuildContext context) {
    final initials = this.initials;
    if (photo == null &&
        ((track?.startsWith('apple-') ?? false) ||
            (artist != null && !_portraits.containsKey(artist)))) {
      return Consumer(
        builder: (context, ref, _) {
          final catalog = ref.watch(musicProvider);
          final key =
              track ??
              catalog.tracks.where((r) => r.artist == artist).firstOrNull?.id;
          final image = catalog.previews[key]?.artwork;
          final fallback = RecordArt(
            color: color,
            radius: radius,
            initials: initials,
            rotation: rotation,
          );
          if (image == null) return fallback;
          return ClipRRect(
            borderRadius: BorderRadius.circular(radius),
            child: Image.network(
              image.toString(),
              fit: BoxFit.cover,
              width: double.infinity,
              height: double.infinity,
              alignment: alignment,
              excludeFromSemantics: true,
              frameBuilder: (context, child, frame, sync) =>
                  frame == null ? fallback : child,
              errorBuilder: (_, _, _) => fallback,
            ),
          );
        },
      );
    }
    final cover = _albumTracks[track];
    if (cover != null && artist == null && photo == null) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: FittedBox(
          fit: BoxFit.cover,
          child: SizedBox.square(
            dimension: 220,
            child: Stack(
              fit: StackFit.expand,
              children: [
                RecordArt(
                  color: color,
                  photo: cover['photo'] as int,
                  radius: 0,
                ),
                ColoredBox(color: color.withValues(alpha: .25)),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Colors.transparent, Colors.black87],
                      stops: [.36, 1],
                    ),
                  ),
                ),
                Positioned(
                  left: 14,
                  right: 12,
                  bottom: 15,
                  child: MediaQuery.withNoTextScaling(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          cover['artist'].toString().toUpperCase(),
                          style: const TextStyle(
                            color: Colors.white,
                            letterSpacing: 2,
                            fontWeight: FontWeight.w600,
                            fontSize: 10,
                          ),
                        ),
                        Text(
                          cover['title'] as String,
                          style: const TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -1.5,
                            height: 1,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }
    final asset = photo ?? _portraits[artist] ?? _covers[track];
    if (asset != null) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: Image.asset(
          'assets/art/cover$asset.jpg',
          fit: BoxFit.cover,
          alignment: alignment,
          width: double.infinity,
          height: double.infinity,
          excludeFromSemantics: true,
          errorBuilder: (_, _, _) =>
              RecordArt(color: color, initials: initials, radius: radius),
        ),
      );
    }
    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: CustomPaint(
          painter: _RecordPainter(color, rotation),
          child: Center(
            child: initials == null
                ? const SizedBox.expand()
                : Text(
                    initials,
                    style: const TextStyle(
                      color: Color(0xFF1C1126),
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

class _RecordPainter extends CustomPainter {
  const _RecordPainter(this.color, this.rotation);

  final Color color;
  final double rotation;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rect = Offset.zero & size;
    final center = rect.center;
    final radius = size.shortestSide * .46;
    final shadow = Color.lerp(color, const Color(0xFF27143A), .78)!;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          colors: [Color.lerp(color, Colors.white, .24)!, color, shadow],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ).createShader(rect),
    );
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(rotation);

    final disc = Rect.fromCircle(center: Offset.zero, radius: radius);
    canvas.drawCircle(
      Offset.zero,
      radius,
      Paint()
        ..shader = SweepGradient(
          colors: [
            shadow,
            const Color(0xFF1D1328),
            shadow,
            const Color(0xFF2C1B38),
            shadow,
          ],
        ).createShader(disc),
    );
    final groove = Paint()
      ..color = color.withValues(alpha: .32)
      ..style = PaintingStyle.stroke
      ..strokeWidth = .7;
    for (var turn = 1; turn < 14; turn++) {
      canvas.drawCircle(Offset.zero, radius * (.26 + turn * .05), groove);
    }
    canvas.drawCircle(Offset.zero, radius * .27, Paint()..color = color);
    canvas.drawCircle(Offset.zero, radius * .055, Paint()..color = shadow);
    final orbit = Paint()
      ..color = Colors.white.withValues(alpha: .53)
      ..strokeWidth = .75
      ..style = PaintingStyle.stroke;
    canvas.rotate(-math.pi / 6);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset.zero,
        width: radius * 2.8,
        height: radius * .8,
      ),
      orbit,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _RecordPainter oldDelegate) =>
      color != oldDelegate.color || rotation != oldDelegate.rotation;
}
