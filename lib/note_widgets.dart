import 'dart:math' as math;
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'models.dart';
import 'svg_icons.dart';

class NotePalette {
  static const List<Color> darkColors = [
    Color(0xFF1A1108), // 0 Default
    Color(0xFF6B1E33), // 1 Coral / Berry
    Color(0xFF6B2D18), // 2 Terracotta
    Color(0xFF7A4B00), // 3 Amber
    Color(0xFF234D38), // 4 Sage
    Color(0xFF134E4A), // 5 Teal
    Color(0xFF1E3A5F), // 6 Storm
    Color(0xFF3E2A5C), // 7 Dusk
    Color(0xFF5C2847), // 8 Blossom
    Color(0xFF423225), // 9 Clay
  ];

  static const List<Color> lightColors = [
    Color(0xFFFFFFFF),
    Color(0xFFFCE4EC),
    Color(0xFFFBE9E7),
    Color(0xFFFFF8E1),
    Color(0xFFE8F5E9),
    Color(0xFFE0F2F1),
    Color(0xFFE3F2FD),
    Color(0xFFEDE7F6),
    Color(0xFFF3E5F5),
    Color(0xFFEFEBE9),
  ];

  static Color resolve(int index, bool isDark) {
    final list = isDark ? darkColors : lightColors;
    if (index < 0 || index >= list.length) return list.first;
    return list[index];
  }

  static const List<({String id, String name, List<Color> colors})> artBackgrounds = [
    (id: '', name: 'None', colors: [Color(0xFF241A10), Color(0xFF241A10)]),
    (id: 'sunset', name: 'Horizon', colors: [Color(0xFF1D356B), Color(0xFF9C5427)]),
    (id: 'food', name: 'Food', colors: [Color(0xFF243B40), Color(0xFF3D5A5E)]),
    (id: 'vinyl', name: 'Music', colors: [Color(0xFF2D2B2E), Color(0xFF1D5E63)]),
    (id: 'beach', name: 'Travel', colors: [Color(0xFF143D66), Color(0xFF1F5D99)]),
    (id: 'grocery', name: 'Groceries', colors: [Color(0xFF5A2525), Color(0xFF22543D)]),
    (id: 'pencil', name: 'Notes', colors: [Color(0xFF3A3478), Color(0xFF564DB3)]),
    (id: 'trees', name: 'Nature', colors: [Color(0xFF5E3947), Color(0xFF2B2A54)]),
    (id: 'film', name: 'Video', colors: [Color(0xFF3A445C), Color(0xFF262E42)]),
    (id: 'palm', name: 'Night', colors: [Color(0xFF22224A), Color(0xFF1A3A3A)]),
  ];
}

class NoteArtPainter extends CustomPainter {
  final String artId;
  final bool isDark;
  NoteArtPainter({required this.artId, required this.isDark});

  @override
  void paint(Canvas canvas, Size size) {
    if (artId.isEmpty) return;
    final entry = NotePalette.artBackgrounds.where((e) => e.id == artId).firstOrNull;
    if (entry == null) return;
    final rect = Offset.zero & size;
    final grad = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: entry.colors.map((c) => isDark ? c : c.withValues(alpha: 0.25)).toList(),
    );
    canvas.drawRect(rect, Paint()..shader = grad.createShader(rect));

    final accent = Paint()..color = Colors.white.withValues(alpha: isDark ? 0.10 : 0.22);
    final accent2 = Paint()..color = Colors.white.withValues(alpha: isDark ? 0.06 : 0.14);

    if (artId == 'sunset' || artId == 'trees') {
      canvas.drawCircle(Offset(size.width * 0.78, size.height * 0.28), size.shortestSide * 0.22, accent);
      final hill = Path()
        ..moveTo(0, size.height)
        ..quadraticBezierTo(size.width * 0.3, size.height * 0.68, size.width * 0.6, size.height * 0.82)
        ..quadraticBezierTo(size.width * 0.85, size.height * 0.92, size.width, size.height * 0.74)
        ..lineTo(size.width, size.height)
        ..close();
      canvas.drawPath(hill, accent2);
    } else if (artId == 'vinyl') {
      final center = Offset(size.width * 0.72, size.height * 0.65);
      for (int i = 1; i <= 4; i++) {
        canvas.drawCircle(
          center,
          size.shortestSide * 0.12 * i,
          Paint()..style = PaintingStyle.stroke..strokeWidth = 2..color = Colors.white.withValues(alpha: isDark ? 0.12 : 0.22),
        );
      }
    } else if (artId == 'film') {
      final strip = Paint()..style = PaintingStyle.stroke..strokeWidth = 3..color = Colors.white.withValues(alpha: isDark ? 0.14 : 0.24);
      canvas.drawLine(Offset(size.width * 0.65, 0), Offset(size.width * 0.35, size.height), strip);
      canvas.drawLine(Offset(size.width * 0.85, 0), Offset(size.width * 0.55, size.height), strip);
    } else if (artId == 'palm' || artId == 'beach') {
      final center = Offset(size.width * 0.75, size.height * 0.45);
      final p = Paint()..strokeWidth = 2.5..strokeCap = StrokeCap.round..color = Colors.white.withValues(alpha: isDark ? 0.14 : 0.25);
      for (int i = 0; i < 7; i++) {
        final ang = -math.pi + (i * math.pi / 6);
        canvas.drawLine(center, center + Offset(math.cos(ang) * 44, math.sin(ang) * 44), p);
      }
    } else {
      canvas.drawCircle(Offset(size.width * 0.82, size.height * 0.78), size.shortestSide * 0.34, accent);
      canvas.drawCircle(Offset(size.width * 0.18, size.height * 0.22), size.shortestSide * 0.20, accent2);
    }
  }

  @override
  bool shouldRepaint(covariant NoteArtPainter old) => old.artId != artId || old.isDark != isDark;
}

class DoodleCanvasPainter extends CustomPainter {
  final List<DoodleStroke> strokes;
  DoodleCanvasPainter(this.strokes);

  @override
  void paint(Canvas canvas, Size size) {
    for (final s in strokes) {
      if (s.points.length < 2) continue;
      final paint = Paint()
        ..color = Color(s.colorValue).withValues(alpha: s.opacity)
        ..strokeWidth = s.width
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke;
      final path = Path()..moveTo(s.points.first.dx, s.points.first.dy);
      for (int i = 1; i < s.points.length; i++) {
        path.lineTo(s.points[i].dx, s.points[i].dy);
      }
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant DoodleCanvasPainter old) => true;
}

class SquigglyAudioPlayer extends StatefulWidget {
  final String audioPath;
  final int durationSec;
  final VoidCallback? onDelete;
  final bool compact;

  const SquigglyAudioPlayer({
    super.key,
    required this.audioPath,
    required this.durationSec,
    this.onDelete,
    this.compact = false,
  });

  @override
  State<SquigglyAudioPlayer> createState() => _SquigglyAudioPlayerState();
}

class _SquigglyAudioPlayerState extends State<SquigglyAudioPlayer> with SingleTickerProviderStateMixin {
  final AudioPlayer _player = AudioPlayer();
  late final AnimationController _waveCtrl;
  bool _playing = false;
  double _progress = 0.0;
  Duration _total = Duration.zero;

  @override
  void initState() {
    super.initState();
    _total = Duration(seconds: widget.durationSec);
    _waveCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 2800));
    _player.onDurationChanged.listen((d) {
      if (mounted && d.inMilliseconds > 0) setState(() => _total = d);
    });
    _player.onPositionChanged.listen((pos) {
      if (mounted && _total.inMilliseconds > 0) {
        setState(() => _progress = (pos.inMilliseconds / _total.inMilliseconds).clamp(0.0, 1.0));
      }
    });
    _player.onPlayerComplete.listen((_) {
      if (mounted) {
        _waveCtrl.stop();
        setState(() {
          _playing = false;
          _progress = 0.0;
        });
      }
    });
  }

  @override
  void dispose() {
    _waveCtrl.dispose();
    _player.dispose();
    super.dispose();
  }

  Future<void> _toggle() async {
    if (_playing) {
      await _player.pause();
      _waveCtrl.stop();
      setState(() => _playing = false);
    } else {
      try {
        await _player.play(DeviceFileSource(widget.audioPath));
        _waveCtrl.repeat();
        setState(() => _playing = true);
      } catch (_) {
        setState(() => _playing = false);
      }
    }
  }

  String _fmt(int sec) {
    final m = sec ~/ 60;
    final s = (sec % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    if (widget.compact) {
      return GestureDetector(
        onTap: _toggle,
        child: CircleAvatar(
          radius: 17,
          backgroundColor: cs.onSurface,
          child: Icon(_playing ? Icons.pause : Icons.play_arrow, size: 19, color: cs.surface),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          GestureDetector(
            onTap: _toggle,
            child: Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: cs.onSurface, width: 1.8),
              ),
              child: Icon(_playing ? Icons.pause : Icons.play_arrow, size: 19, color: cs.onSurface),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: SizedBox(
              height: 26,
              child: AnimatedBuilder(
                animation: _waveCtrl,
                builder: (_, __) => CustomPaint(
                  painter: _SquigglyBarPainter(
                    progress: _progress,
                    phase: ((_waveCtrl.value * 12).floor() / 12.0) * math.pi * 2,
                    active: _playing,
                    activeColor: cs.primary,
                    trackColor: cs.onSurfaceVariant.withValues(alpha: 0.35),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Text(_fmt(_total.inSeconds > 0 ? _total.inSeconds : widget.durationSec), style: TextStyle(fontSize: 13.5, color: cs.onSurfaceVariant)),
          if (widget.onDelete != null) ...[
            const SizedBox(width: 8),
            IconButton(
              constraints: const BoxConstraints(),
              padding: const EdgeInsets.all(4),
              icon: NotesSvg.icon(NotesSvg.trash, size: 20, color: cs.onSurfaceVariant),
              onPressed: widget.onDelete,
            ),
          ],
        ],
      ),
    );
  }
}

class _SquigglyBarPainter extends CustomPainter {
  final double progress;
  final double phase;
  final bool active;
  final Color activeColor;
  final Color trackColor;

  _SquigglyBarPainter({
    required this.progress,
    required this.phase,
    required this.active,
    required this.activeColor,
    required this.trackColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final cy = size.height / 2;
    final splitX = (size.width * progress).clamp(0.0, size.width);

    // Remaining flat track
    final trackPaint = Paint()
      ..color = trackColor
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(splitX, cy), Offset(size.width - 4, cy), trackPaint);
    canvas.drawCircle(Offset(size.width - 2, cy), 2.5, Paint()..color = activeColor);

    // Played segment: smooth sine-wave squiggle while playing!
    if (splitX > 2) {
      final wavePaint = Paint()
        ..color = activeColor
        ..strokeWidth = 3.2
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke;
      final amp = active ? 4.2 : 0.0;
      final path = Path();
      for (double x = 0; x <= splitX; x += 2.0) {
        final y = cy + math.sin((x / 9.0) - phase) * amp;
        if (x == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }
      canvas.drawPath(path, wavePaint);
    }
  }

  @override
  bool shouldRepaint(covariant _SquigglyBarPainter old) => true;
}
