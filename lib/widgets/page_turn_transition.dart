// Reusable, low-cost page transition for paged readers (Level 1):
// - captures a single snapshot/texture of the outgoing page,
// - switches the underlying page underneath,
// - animates the old page with a 3D turn around the spine + gradient shadow,
//   or a horizontal/vertical slide,
// - no blur, no shaders, no per-frame multi-shadow passes.

import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:jellybris/utils/page_transition.dart';

class PageSnapshot {
  final ui.Image image;
  final Size? logicalSize;

  const PageSnapshot({required this.image, this.logicalSize});

  void dispose() => image.dispose();
}

/// Captures the render object behind [boundaryKey] as a single GPU texture.
Future<PageSnapshot?> captureBoundarySnapshot(
  GlobalKey boundaryKey, {
  double pixelRatio = 1.0,
}) async {
  try {
    final context = boundaryKey.currentContext;
    if (context == null) return null;
    final boundary = context.findRenderObject();
    if (boundary is! RenderRepaintBoundary ||
        !boundary.hasSize ||
        boundary.size.isEmpty) {
      return null;
    }
    final ratio = pixelRatio.isFinite
        ? pixelRatio.clamp(1.0, 2.0).toDouble()
        : 1.0;
    final image = await boundary.toImage(pixelRatio: ratio);
    return PageSnapshot(image: image, logicalSize: boundary.size);
  } catch (e) {
    debugPrint('Page transition snapshot failed: $e');
    return null;
  }
}

/// Imperative controller attached to a [PageTurnHost].
class PageTurnHostController {
  _PageTurnHostState? _state;

  bool get isAnimating => _state?._active ?? false;

  void _attach(_PageTurnHostState state) => _state = state;

  void _detach(_PageTurnHostState state) {
    if (identical(_state, state)) _state = null;
  }

  /// Plays the configured transition. Returns `false` when no animation was
  /// started (disabled, reduced motion, capture failed, already animating);
  /// callers must then switch the page immediately without animation.
  ///
  /// [onPageSwitched] runs while the outgoing snapshot still covers the view
  /// so the destination page can be switched/rendered underneath.
  /// [onCommitted] runs only after the animation finished, so readers can save
  /// the new page/progress at the commit point rather than mid-animation.
  Future<bool> play({
    required PageTransitionMode mode,
    required bool forward,
    required bool rtl,
    required Future<void> Function() onPageSwitched,
    Axis axis = Axis.horizontal,
    bool fast = false,
    VoidCallback? onCommitted,
    Future<PageSnapshot?> Function()? captureOverride,
    bool reduceMotion = false,
  }) async {
    final state = _state;
    if (state == null) return false;
    return state._play(
      mode: mode,
      forward: forward,
      rtl: rtl,
      axis: axis,
      fast: fast,
      onPageSwitched: onPageSwitched,
      onCommitted: onCommitted,
      captureOverride: captureOverride,
      reduceMotion: reduceMotion,
    );
  }
}

class PageTurnHost extends StatefulWidget {
  final PageTurnHostController controller;
  final Widget child;

  /// Optional snapshot source (for platform views such as the EPUB WebView);
  /// by default the host captures its own RepaintBoundary.
  final Future<PageSnapshot?> Function()? captureOverride;

  const PageTurnHost({
    super.key,
    required this.controller,
    required this.child,
    this.captureOverride,
  });

  @override
  State<PageTurnHost> createState() => _PageTurnHostState();
}

class _PageTurnHostState extends State<PageTurnHost>
    with SingleTickerProviderStateMixin {
  final GlobalKey _boundaryKey = GlobalKey();
  late final AnimationController _animationController;

  PageSnapshot? _snapshot;
  PageTransitionMode _activeMode = PageTransitionMode.disabled;
  bool _forward = true;
  bool _rtl = false;
  Axis _axis = Axis.horizontal;
  bool _active = false;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    );
    widget.controller._attach(this);
  }

  @override
  void didUpdateWidget(covariant PageTurnHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.controller, widget.controller)) {
      oldWidget.controller._detach(this);
      widget.controller._attach(this);
    }
  }

  @override
  void dispose() {
    widget.controller._detach(this);
    _active = false;
    _animationController.dispose();
    _snapshot?.dispose();
    _snapshot = null;
    super.dispose();
  }

  Future<PageSnapshot?> _capture() {
    final override = widget.captureOverride;
    if (override != null) return override();
    final pixelRatio = MediaQuery.maybeOf(context)?.devicePixelRatio ?? 1.0;
    return captureBoundarySnapshot(_boundaryKey, pixelRatio: pixelRatio);
  }

  Future<bool> _play({
    required PageTransitionMode mode,
    required bool forward,
    required bool rtl,
    required Axis axis,
    required bool fast,
    required Future<void> Function() onPageSwitched,
    VoidCallback? onCommitted,
    Future<PageSnapshot?> Function()? captureOverride,
    bool reduceMotion = false,
  }) async {
    if (_active ||
        mode == PageTransitionMode.disabled ||
        reduceMotion ||
        shouldReducePageMotion(context)) {
      return false;
    }
    final duration = pageTransitionDuration(mode, fast: fast);
    if (duration <= Duration.zero) return false;

    PageSnapshot? snapshot;
    try {
      snapshot = captureOverride != null
          ? await captureOverride()
          : await _capture();
    } catch (e) {
      debugPrint('Page transition capture failed: $e');
      snapshot = null;
    }
    if (!mounted || snapshot == null) {
      snapshot?.dispose();
      return false;
    }

    _snapshot?.dispose();
    _snapshot = snapshot;
    _active = true;
    _activeMode = mode;
    _forward = forward;
    _rtl = rtl;
    _axis = axis;
    _animationController.duration = duration;
    _animationController.value = 0;
    setState(() {});

    try {
      await onPageSwitched();
    } catch (e) {
      _cleanup(commit: null);
      rethrow;
    }

    if (!mounted || !_active) {
      return true;
    }
    try {
      await _animationController.forward();
    } on TickerCanceled {
      return true;
    }
    if (!mounted || !_active) return true;
    _cleanup(commit: onCommitted);
    return true;
  }

  void _cleanup({required VoidCallback? commit}) {
    if (!_active && _snapshot == null) return;
    final snapshot = _snapshot;
    _active = false;
    _snapshot = null;
    _animationController.stop();
    if (mounted) {
      setState(() {});
      WidgetsBinding.instance.addPostFrameCallback((_) {
        snapshot?.dispose();
      });
    } else {
      snapshot?.dispose();
    }
    commit?.call();
  }

  @override
  Widget build(BuildContext context) {
    final snapshot = _snapshot;
    return Stack(
      fit: StackFit.expand,
      children: [
        RepaintBoundary(key: _boundaryKey, child: widget.child),
        if (_active && snapshot != null)
          Positioned.fill(
            child: AbsorbPointer(
              child: PageTurnTransition(
                snapshot: snapshot,
                animation: _animationController,
                mode: _activeMode,
                forward: _forward,
                rtl: _rtl,
                axis: _axis,
              ),
            ),
          ),
      ],
    );
  }
}

/// Stateless visual transition driven by [animation] from 0 to 1.
class PageTurnTransition extends StatelessWidget {
  final PageSnapshot snapshot;
  final Animation<double> animation;
  final PageTransitionMode mode;
  final bool forward;
  final bool rtl;
  final Axis axis;

  const PageTurnTransition({
    super.key,
    required this.snapshot,
    required this.animation,
    required this.mode,
    required this.forward,
    required this.rtl,
    this.axis = Axis.horizontal,
  });

  @override
  Widget build(BuildContext context) {
    return KeyedSubtree(
      key: const Key('pageTurnOverlay'),
      child: ClipRect(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final height = constraints.maxHeight;
            return AnimatedBuilder(
              animation: animation,
              builder: (context, _) {
                final raw = animation.value.clamp(0.0, 1.0).toDouble();
                if (mode == PageTransitionMode.slide) {
                  final t = Curves.easeOutCubic.transform(raw);
                  return _buildSlide(t, width, height);
                }
                final t = Curves.easeInOutSine.transform(raw);
                return _buildPageTurn(t, width, height);
              },
            );
          },
        ),
      ),
    );
  }

  Widget _pageImage() {
    return RawImage(
      image: snapshot.image,
      fit: BoxFit.fill,
      filterQuality: FilterQuality.medium,
      width: double.infinity,
      height: double.infinity,
    );
  }

  Widget _buildSlide(double t, double width, double height) {
    Offset offset;
    if (axis == Axis.vertical) {
      offset = Offset(0, (forward ? -1 : 1) * height * t);
    } else {
      // Forward LTR moves the outgoing page left, forward RTL moves it right;
      // reversing the direction reverses the slide.
      final movesLeft = rtl ? !forward : forward;
      offset = Offset((movesLeft ? -1 : 1) * width * t, 0);
    }
    final shadowAtEnd = axis == Axis.vertical
        ? (forward ? Alignment.topCenter : Alignment.bottomCenter)
        : ((rtl ? !forward : forward)
            ? Alignment.centerRight
            : Alignment.centerLeft);
    final shadowAtStart = axis == Axis.vertical
        ? (forward ? Alignment.bottomCenter : Alignment.topCenter)
        : ((rtl ? !forward : forward)
            ? Alignment.centerLeft
            : Alignment.centerRight);
    return Transform.translate(
      offset: offset,
      child: Stack(
        fit: StackFit.expand,
        children: [
          _pageImage(),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: shadowAtEnd,
                  end: shadowAtStart,
                  colors: [
                    Colors.black.withValues(alpha: 0.28 * (1 - t) + 0.04),
                    Colors.transparent,
                  ],
                  stops: const [0.0, 0.32],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPageTurn(double t, double width, double height) {
    return SizedBox(
      width: width,
      height: height,
      child: CustomPaint(
        painter: _PageCurlPainter(
          image: snapshot.image,
          progress: t,
          rotateAroundLeft: forward != rtl,
        ),
      ),
    );
  }
}

class _CurlColumn {
  final double u;
  final double flatX;
  final double z;
  final double phi;
  final double scale;
  double projX = 0;
  double topY = 0;
  double bottomY = 0;

  _CurlColumn({
    required this.u,
    required this.flatX,
    required this.z,
    required this.phi,
    required this.scale,
  });
}

/// Cheap cylindrical page-curl: bends the single snapshot along the spine to
/// free-edge axis using vertical strips (no shader, no per-pixel mesh), projects
/// it with a gentle camera and paints one moving shadow on the destination.
class _PageCurlPainter extends CustomPainter {
  final ui.Image image;
  final double progress;
  final bool rotateAroundLeft;

  const _PageCurlPainter({
    required this.image,
    required this.progress,
    required this.rotateAroundLeft,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    if (w <= 0 || h <= 0) return;
    final t = progress.clamp(0.0, 1.0).toDouble();
    final maxAngle = math.pi * 0.49;
    final baseAngle = t * maxAngle;
    final curlAngle = math.sin(math.pi * t) * 0.42;
    const slices = 48;
    final cameraDistance = w * 13.0;

    final points = <_CurlColumn>[];
    var arcX = 0.0;
    var arcZ = 0.0;
    var prevPhi = 0.0;
    for (var i = 0; i <= slices; i++) {
      final u = i / slices;
      final phi = math.min(
        baseAngle + curlAngle * math.pow(u, 1.15),
        maxAngle,
      ).toDouble();
      if (i > 0) {
        final mid = (prevPhi + phi) / 2;
        final ds = w / slices;
        arcX += math.cos(mid) * ds;
        arcZ += math.sin(mid) * ds;
      }
      final flatX = rotateAroundLeft ? arcX : w - arcX;
      final scale = cameraDistance / (cameraDistance - arcZ);
      points.add(_CurlColumn(
        u: u,
        flatX: flatX,
        z: arcZ,
        phi: phi,
        scale: scale,
      ));
      prevPhi = phi;
    }

    final cx = w / 2;
    final cy = h / 2;
    for (final p in points) {
      final s = p.scale;
      p.projX = cx + (p.flatX - cx) * s;
      p.topY = cy + (0 - cy) * s;
      p.bottomY = cy + (h - cy) * s;
    }

    // Shadow cast onto the destination page at the lifted free edge.
    if (t > 0.015) {
      final edgeX = points.last.projX;
      final shadowWidth =
          (56.0 * (1 - t * 0.35)).clamp(18.0, 56.0).toDouble();
      final rect = rotateAroundLeft
          ? Rect.fromLTWH(edgeX - 6, 0, shadowWidth, h)
          : Rect.fromLTWH(edgeX - shadowWidth + 6, 0, shadowWidth, h);
      final opacity = (0.30 * (1 - t * 0.55)).clamp(0.0, 0.30).toDouble();
      final gradient = LinearGradient(
        begin: rotateAroundLeft ? Alignment.centerLeft : Alignment.centerRight,
        end: rotateAroundLeft ? Alignment.centerRight : Alignment.centerLeft,
        colors: [
          Color.fromRGBO(0, 0, 0, opacity),
          const Color(0x00000000),
        ],
      );
      canvas.drawRect(
        rect,
        Paint()..shader = gradient.createShader(rect),
      );
    }

    ({double x, double top, double bottom}) projectAt(double u) {
      final clamped = u.clamp(0.0, 1.0).toDouble();
      final pos = clamped * slices;
      final i = pos.floor().clamp(0, slices - 1);
      final f = pos - i;
      final a = points[i];
      final b = points[i + 1];
      return (
        x: a.projX + (b.projX - a.projX) * f,
        top: a.topY + (b.topY - a.topY) * f,
        bottom: a.bottomY + (b.bottomY - a.bottomY) * f,
      );
    }

    final imagePaint = Paint()
      ..filterQuality = FilterQuality.medium
      ..isAntiAlias = true;
    final imgW = image.width.toDouble();
    final imgH = image.height.toDouble();
    // One continuous silhouette polygon (top edge left->right, bottom edge
    // right->left) to avoid anti-aliased hairline gaps between strips.
    final pagePath = Path();
    if (points.isNotEmpty) {
      pagePath.moveTo(points.first.projX, points.first.topY);
      for (var i = 1; i < points.length; i++) {
        pagePath.lineTo(points[i].projX, points[i].topY);
      }
      for (var i = points.length - 1; i >= 0; i--) {
        pagePath.lineTo(points[i].projX, points[i].bottomY);
      }
      pagePath.close();
    }
    // Overlap neighboring strips by a fraction of a pixel, extending both the
    // source texture and projected quad consistently so anti-aliased clip
    // edges blend identical pixels (no hairline seams).
    final padU = 1.5 / math.max(1.0, w);

    for (var i = 0; i < slices; i++) {
      final a = points[i];
      final b = points[i + 1];
      final u0 = math.max(0.0, a.u - padU);
      final u1 = math.min(1.0, b.u + padU);
      final pa = projectAt(u0);
      final pb = projectAt(u1);
      final x0 = pa.x;
      final x1 = pb.x;
      final left = math.min(x0, x1);
      final right = math.max(x0, x1);
      if (right - left < 0.01) continue;
      final top = math.min(pa.top, pb.top);
      final bottom = math.max(pa.bottom, pb.bottom);
      final path = Path()
        ..moveTo(x0, pa.top)
        ..lineTo(x1, pb.top)
        ..lineTo(x1, pb.bottom)
        ..lineTo(x0, pa.bottom)
        ..close();

      final double srcLeft;
      final double srcRight;
      if (rotateAroundLeft) {
        srcLeft = u0 * imgW;
        srcRight = u1 * imgW;
      } else {
        srcLeft = (1 - u1) * imgW;
        srcRight = (1 - u0) * imgW;
      }
      final src = Rect.fromLTRB(srcLeft, 0, srcRight, imgH);
      final dst = Rect.fromLTRB(left, top, right, bottom);

      canvas.save();
      canvas.clipPath(path);
      canvas.drawImageRect(image, src, dst, imagePaint);
      canvas.restore();
    }

    // One soft gradient across the curled sheet: gutter shade near the spine,
    // subtle sheen on the lifted side and a delicate edge shade.
    final spineX = rotateAroundLeft ? points.first.projX : points.last.projX;
    final freeX = rotateAroundLeft ? points.last.projX : points.first.projX;
    final shadeLeft = math.min(spineX, freeX);
    final shadeRight = math.max(spineX, freeX);
    if (shadeRight - shadeLeft > 0.5) {
      final shadeRect =
          Rect.fromLTRB(shadeLeft, 0, shadeRight, h);
      final gradient = LinearGradient(
        begin: rotateAroundLeft ? Alignment.centerLeft : Alignment.centerRight,
        end: rotateAroundLeft ? Alignment.centerRight : Alignment.centerLeft,
        colors: [
          Colors.black.withValues(alpha: 0.24 * (1 - t * 0.35) + 0.04),
          Colors.transparent,
          Colors.transparent,
          Colors.white.withValues(alpha: 0.09 * t),
          Colors.black.withValues(alpha: 0.06),
        ],
        stops: const [0.0, 0.15, 0.78, 0.92, 1.0],
      );
      canvas.save();
      canvas.clipPath(pagePath);
      canvas.drawRect(
        Rect.fromLTWH(0, 0, w, h),
        Paint()..shader = gradient.createShader(shadeRect),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _PageCurlPainter oldDelegate) {
    return oldDelegate.image != image ||
        oldDelegate.progress != progress ||
        oldDelegate.rotateAroundLeft != rotateAroundLeft;
  }
}
