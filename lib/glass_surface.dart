import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';

class GlassConfig {
  final String bgMode; // 'default', 'liquid_glass', 'prismal', 'glass_blur', 'nothing'
  final String liquidEngine; // 'vitro', 'kyant'
  final String borderStyle; // 'default', 'ios'
  final String scope; // 'hover', 'all', 'custom'
  final Set<String> customElements;
  final double kyantBlur;
  final double kyantRefraction;
  final double kyantDispersion;
  final double kyantVibrancy;
  final double kyantHighlight;
  final double kyantTintOpacity;

  const GlassConfig({
    required this.bgMode,
    required this.liquidEngine,
    this.borderStyle = 'ios',
    required this.scope,
    required this.customElements,
    required this.kyantBlur,
    required this.kyantRefraction,
    required this.kyantDispersion,
    required this.kyantVibrancy,
    required this.kyantHighlight,
    required this.kyantTintOpacity,
  });

  bool appliesTo(String elementKey) {
    if (bgMode == 'default') return false;
    if (scope == 'all') return true;
    if (scope == 'hover') {
      return elementKey == 'hover_nav' || elementKey == 'hover_date' || elementKey == 'appbar' || elementKey == 'viewer';
    }
    return customElements.contains(elementKey);
  }
}

class LiquidGlassShaderCache {
  static ui.FragmentProgram? _program;
  static bool _loading = false;

  static Future<void> ensureLoaded([VoidCallback? onReady]) async {
    if (_program != null || _loading || !ui.ImageFilter.isShaderFilterSupported) return;
    _loading = true;
    try {
      _program = await ui.FragmentProgram.fromAsset('shaders/liquid_glass.frag');
      onReady?.call();
    } catch (_) {
      _program = null;
    } finally {
      _loading = false;
    }
  }

  static ui.FragmentShader? buildShader({
    required double cornerRadius,
    required double refraction,
    required double dispersion,
    required double vibrancy,
    required double highlight,
    required bool isDark,
  }) {
    final p = _program;
    if (p == null || !ui.ImageFilter.isShaderFilterSupported) return null;
    final s = p.fragmentShader();
    // Indices 0 & 1 (u_size) are auto-bound by ImageFilter.shader
    s.setFloat(2, cornerRadius);
    s.setFloat(3, refraction);
    s.setFloat(4, dispersion);
    s.setFloat(5, vibrancy);
    s.setFloat(6, highlight);
    s.setFloat(7, isDark ? 1.0 : 0.0);
    return s;
  }
}

class GlassSurface extends StatefulWidget {
  final GlassConfig config;
  final String elementKey;
  final BorderRadius? borderRadius;
  final bool isCircle;
  final Color? fallbackColor;
  final double fallbackElevation;
  final EdgeInsetsGeometry? padding;
  final VoidCallback? onTap;
  final Widget child;

  const GlassSurface({
    super.key,
    required this.config,
    required this.elementKey,
    this.borderRadius,
    this.isCircle = false,
    this.fallbackColor,
    this.fallbackElevation = 4,
    this.padding,
    this.onTap,
    required this.child,
  });

  @override
  State<GlassSurface> createState() => _GlassSurfaceState();
}

class _GlassSurfaceState extends State<GlassSurface> {
  bool _pressed = false;

  @override
  void initState() {
    super.initState();
    LiquidGlassShaderCache.ensureLoaded(() {
      if (mounted) setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cfg = widget.config;
    final active = cfg.appliesTo(widget.elementKey);
    final radius = widget.borderRadius ?? BorderRadius.circular(28);

    Widget wrapTap(Widget w) {
      if (widget.onTap == null) return w;
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) {
          setState(() => _pressed = false);
          widget.onTap!();
        },
        onTapCancel: () => setState(() => _pressed = false),
        child: w,
      );
    }

    if (!active) {
      final content = widget.padding != null ? Padding(padding: widget.padding!, child: widget.child) : widget.child;
      return Material(
        elevation: widget.fallbackElevation,
        shadowColor: Colors.black26,
        color: widget.fallbackColor ?? cs.surfaceContainer,
        shape: widget.isCircle ? const CircleBorder() : RoundedRectangleBorder(borderRadius: radius),
        child: widget.onTap != null
            ? InkWell(
                customBorder: widget.isCircle ? const CircleBorder() : RoundedRectangleBorder(borderRadius: radius),
                onTap: widget.onTap,
                child: content,
              )
            : content,
      );
    }

    if (cfg.bgMode == 'nothing') {
      final content = widget.padding != null ? Padding(padding: widget.padding!, child: widget.child) : widget.child;
      return wrapTap(AnimatedScale(
        duration: const Duration(milliseconds: 140),
        scale: _pressed ? 0.94 : 1.0,
        child: content,
      ));
    }

    final isLiquid = cfg.bgMode == 'liquid_glass';
    final isPrismal = cfg.bgMode == 'prismal';
    final isKyant = isLiquid && cfg.liquidEngine == 'kyant';

    final double blur = isKyant
        ? cfg.kyantBlur
        : isPrismal
            ? 14.0
            : isLiquid
                ? 18.0
                : 16.0;

    final double baseRefraction = isKyant
        ? cfg.kyantRefraction
        : isPrismal
            ? 0.80
            : isLiquid
                ? 0.52
                : 0.0;
    final double refraction = _pressed && (isLiquid || isPrismal) ? (baseRefraction + 0.25).clamp(0.0, 1.4) : baseRefraction;

    final double dispersion = isKyant
        ? cfg.kyantDispersion
        : isPrismal
            ? 0.90
            : isLiquid
                ? 0.40
                : 0.0;

    final double vibrancy = isKyant
        ? cfg.kyantVibrancy
        : isPrismal
            ? 1.35
            : isLiquid
                ? 1.22
                : 1.05;

    final double highlight = isKyant
        ? cfg.kyantHighlight
        : isPrismal
            ? 0.88
            : isLiquid
                ? 0.75
                : 0.25;

    final double tintOpacity = isKyant
        ? cfg.kyantTintOpacity
        : isPrismal
            ? (isDark ? 0.20 : 0.30)
            : isLiquid
                ? (isDark ? 0.18 : 0.34)
                : (isDark ? 0.42 : 0.55);

    final double pressScale = _pressed ? (isLiquid || isPrismal ? 1.035 : 0.97) : 1.0;
    final tintColor = (isDark ? const Color(0xFF241A10) : Colors.white).withValues(alpha: tintOpacity);

    final cornerPx = widget.isCircle ? 999.0 : radius.topLeft.x;
    final shader = (isLiquid || isPrismal)
        ? LiquidGlassShaderCache.buildShader(
            cornerRadius: cornerPx,
            refraction: refraction,
            dispersion: dispersion,
            vibrancy: vibrancy,
            highlight: highlight,
            isDark: isDark,
          )
        : null;

    Widget content = CustomPaint(
      painter: _LiquidGlassRimPainter(
        isCircle: widget.isCircle,
        radius: radius,
        isDark: isDark,
        highlight: highlight,
        dispersion: dispersion,
        isPrismal: isPrismal,
        borderStyle: cfg.borderStyle,
      ),
      child: Container(
        decoration: BoxDecoration(
          color: tintColor,
          shape: widget.isCircle ? BoxShape.circle : BoxShape.rectangle,
          borderRadius: widget.isCircle ? null : radius,
        ),
        padding: widget.padding,
        child: widget.child,
      ),
    );

    if (shader != null) {
      content = BackdropFilter(
        filter: ui.ImageFilter.shader(shader, filterQuality: FilterQuality.medium),
        child: content,
      );
    }

    content = BackdropFilter(
      filter: ui.ImageFilter.blur(sigmaX: blur, sigmaY: blur, tileMode: TileMode.mirror),
      child: content,
    );

    final clipped = widget.isCircle
        ? ClipOval(child: content)
        : ClipRRect(borderRadius: radius, child: content);

    return wrapTap(
      AnimatedScale(
        duration: const Duration(milliseconds: 170),
        curve: Curves.easeOutBack,
        scale: pressScale,
        child: Container(
          decoration: BoxDecoration(
            shape: widget.isCircle ? BoxShape.circle : BoxShape.rectangle,
            borderRadius: widget.isCircle ? null : radius,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.38 : 0.14),
                blurRadius: isLiquid || isPrismal ? 20 : 12,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: clipped,
        ),
      ),
    );
  }
}

class _LiquidGlassRimPainter extends CustomPainter {
  final bool isCircle;
  final BorderRadius radius;
  final bool isDark;
  final double highlight;
  final double dispersion;
  final bool isPrismal;
  final String borderStyle;

  _LiquidGlassRimPainter({
    required this.isCircle,
    required this.radius,
    required this.isDark,
    required this.highlight,
    required this.dispersion,
    required this.isPrismal,
    required this.borderStyle,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final RRect rrect = isCircle
        ? RRect.fromRectAndRadius(rect.deflate(0.6), Radius.circular(math.min(size.width, size.height) / 2))
        : radius.toRRect(rect.deflate(0.6));

    if (borderStyle == 'ios') {
      // Subtle outer contrast hairline so glass stays crisp on pure white & light surfaces
      final outerHairline = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.75
        ..color = isDark
            ? Colors.white.withValues(alpha: 0.14)
            : Colors.black.withValues(alpha: 0.11);
      canvas.drawRRect(rrect, outerHairline);

      // Dual-lobe iOS 26 specular catchlight (sharp peaks at top-left & bottom-right)
      final peak = (highlight * (isDark ? 0.85 : 0.96)).clamp(0.25, 1.0);
      final mid = isDark ? 0.08 : 0.16;
      final iosRim = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.45
        ..shader = SweepGradient(
          transform: const GradientRotation(-math.pi * 0.75),
          colors: [
            Colors.white.withValues(alpha: peak),
            Colors.white.withValues(alpha: mid),
            Colors.white.withValues(alpha: peak * 0.72),
            Colors.white.withValues(alpha: mid),
            Colors.white.withValues(alpha: peak),
          ],
          stops: const [0.0, 0.25, 0.50, 0.75, 1.0],
        ).createShader(rect);
      canvas.drawRRect(rrect.deflate(0.6), iosRim);

      // Subtle inner prism sheen only for Prismal mode
      if (isPrismal && dispersion > 0.05) {
        final a = (dispersion * 0.28).clamp(0.0, 0.4);
        final prismPaint = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.1
          ..shader = SweepGradient(
            colors: [
              const Color(0xFF60A5FA).withValues(alpha: a),
              const Color(0xFFF472B6).withValues(alpha: a),
              const Color(0xFFF0BD68).withValues(alpha: a),
              const Color(0xFF60A5FA).withValues(alpha: a),
            ],
          ).createShader(rect);
        canvas.drawRRect(rrect.deflate(1.5), prismPaint);
      }
      return;
    }

    // Default border style
    if (dispersion > 0.02) {
      final fringeAlpha = (dispersion * (isPrismal ? 0.50 : 0.30)).clamp(0.0, 0.7);
      final fringePaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = isPrismal ? 2.0 : 1.3
        ..shader = SweepGradient(
          colors: [
            const Color(0xFF60A5FA).withValues(alpha: fringeAlpha),
            const Color(0xFFF472B6).withValues(alpha: fringeAlpha * 0.8),
            const Color(0xFFF0BD68).withValues(alpha: fringeAlpha),
            const Color(0xFF34D399).withValues(alpha: fringeAlpha * 0.7),
            const Color(0xFF60A5FA).withValues(alpha: fringeAlpha),
          ],
        ).createShader(rect);
      canvas.drawRRect(rrect.deflate(0.8), fringePaint);
    }

    if (highlight > 0.02) {
      final rimPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.25
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.white.withValues(alpha: (highlight * (isDark ? 0.55 : 0.85)).clamp(0.0, 1.0)),
            Colors.white.withValues(alpha: highlight * 0.12),
            Colors.white.withValues(alpha: (highlight * (isDark ? 0.30 : 0.55)).clamp(0.0, 1.0)),
          ],
          stops: const [0.0, 0.48, 1.0],
        ).createShader(rect);
      canvas.drawRRect(rrect, rimPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _LiquidGlassRimPainter old) =>
      old.highlight != highlight ||
      old.dispersion != dispersion ||
      old.isDark != isDark ||
      old.isPrismal != isPrismal ||
      old.borderStyle != borderStyle;
}
