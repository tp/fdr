import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Opens and closes a foldable like a book, around a vertical hinge.
///
/// [child] is the whole device, with its frame: closed when [hinge] is 0,
/// and otherwise the open one, also while it opens. There is one app and it
/// stays live: while the device is half open, both halves are painted from the same
/// child, the left one turned, and take taps where they are seen. Only the
/// outer screen that swings away is a picture, of the moment it opened.
class Fold extends StatelessWidget {
  const Fold({
    super.key,
    required this.hinge,
    required this.outerScreen,
    required this.child,
  });

  /// From 0, closed, to 1, open and flat.
  final ValueNotifier<double> hinge;

  /// Where the outer screen is on the closed device.
  final RRect outerScreen;
  final Widget child;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: hinge,
    builder: (context, hinge, child) => _FoldRenderer(
      hinge: hinge,
      outerScreen: outerScreen,
      pixelRatio: MediaQuery.devicePixelRatioOf(context),
      child: child,
    ),
    child: RepaintBoundary(child: child),
  );
}

class const _FoldRenderer({
  required final double hinge,
  required final RRect outerScreen,
  required final double pixelRatio,
  super.child,
}) extends SingleChildRenderObjectWidget {
  @override
  RenderFold createRenderObject(BuildContext context) =>
      RenderFold(hinge, outerScreen, pixelRatio);

  @override
  void updateRenderObject(BuildContext context, RenderFold renderObject) =>
      renderObject
        ..pixelRatio = pixelRatio
        ..outerScreen = outerScreen
        ..hinge = hinge;
}

class RenderFold extends RenderProxyBox {
  RenderFold(this._hinge, this.outerScreen, this.pixelRatio);

  RRect outerScreen;
  double pixelRatio;

  double _hinge;
  set hinge(double value) {
    if (value == _hinge) return;
    // the last frame still shows the closed device
    if (_hinge == 0 && hasSize) {
      _outer = _layer.layer?.toImageSync(
        Offset.zero & size,
        pixelRatio: pixelRatio,
      );
      _closedWidth = size.width;
    }
    _hinge = value;
    // the screen has gone dark by now
    if (value == 0 || value > 0.5) _forgetOuter();
    markNeedsLayout();
  }

  ui.Image? _outer;
  double? _closedWidth;
  final _layer = LayerHandle<_FoldLayer>();

  void _forgetOuter() {
    _outer?.dispose();
    _outer = null;
  }

  @override
  void dispose() {
    _forgetOuter();
    _layer.layer = null;
    super.dispose();
  }

  bool get _isFolded => _hinge > 0 && _hinge < 1;

  double get _angle => _hinge * math.pi;

  // The child is as wide as the open device: the axis is in its middle. The
  // right half stays where it is, at the right edge.
  double get _axis => size.width - child!.size.width / 2;
  Offset get _childOffset => Offset(size.width - child!.size.width, 0);

  @override
  void performLayout() {
    child!.layout(constraints.loosen(), parentUsesSize: true);
    final open = child!.size;
    size = _isFolded
        ? Size(
            math.max(
              _closedWidth ?? 0,
              open.width / 2 * (1 - math.min(0, math.cos(_angle))),
            ),
            open.height,
          )
        : open;
  }

  /// Turns what is painted flat by [angle] around the axis, seen from the
  /// front.
  Matrix4 _turn(double angle) => Matrix4.identity()
    ..translateByDouble(_axis, size.height / 2, 0, 1)
    ..multiply(Matrix4.identity()..setEntry(3, 2, 0.00025))
    ..multiply(Matrix4.rotationY(angle))
    ..translateByDouble(-_axis, -size.height / 2, 0, 1);

  /// The turning half with its inner side or its outer side to the front.
  bool get _showsInside => _hinge > 0.5;
  Matrix4 get _leaf => _turn(_showsInside ? _angle - math.pi : _angle);

  @override
  bool get alwaysNeedsCompositing => true;

  @override
  void paint(PaintingContext context, Offset offset) {
    final layer = _layer.layer ??= _FoldLayer();
    layer
      ..offset = offset
      ..fold = _isFolded ? this : null;
    // The child is a RepaintBoundary with a layer of its own, so the content
    // is only new when the app is, and not for every angle.
    context.pushLayer(
      layer,
      (context, _) => context.pushLayer(
        layer.content,
        (context, _) => context.pushLayer(
          layer.changes,
          (context, _) => context.paintChild(
            child!,
            _isFolded ? _childOffset : Offset.zero,
          ),
          Offset.zero,
        ),
        Offset.zero,
      ),
      Offset.zero,
    );
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    if (_isFolded) transform.translateByDouble(_childOffset.dx, 0, 0, 1);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    if (!_isFolded) return super.hitTestChildren(result, position: position);
    final onLeaf = result.addWithPaintTransform(
      transform: _leaf,
      position: position,
      hitTest: (result, position) => _showsInside
          ? position.dx < _axis &&
                child!.hitTest(result, position: position - _childOffset)
          // the picture of the outer screen covers what is below it
          : position.dx >= _axis && (Offset.zero & size).contains(position),
    );
    if (onLeaf) return true;
    return position.dx >= _axis &&
        result.addWithPaintOffset(
          offset: _childOffset,
          position: position,
          hitTest: (result, position) =>
              child!.hitTest(result, position: position),
        );
  }

  // the half that lies still, in the shadow of the other one
  void _paintShadow(Canvas canvas) {
    final width = child!.size.width / 2;
    final dark = 1 - _hinge;
    canvas.drawRect(
      Rect.fromLTWH(_axis, 0, width, size.height),
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(_axis, 0),
          Offset(_axis + width * (0.25 + 0.6 * dark), 0),
          [
            Color.fromRGBO(0, 0, 0, 0.12 + 0.5 * dark),
            const Color.fromRGBO(0, 0, 0, 0),
          ],
        ),
    );
  }

  void _paintInside(Canvas canvas) {
    final width = child!.size.width / 2;
    final turned = math.sin(_angle);
    canvas.drawRRect(
      RRect.fromRectAndCorners(
        Rect.fromLTWH(_axis - width, 0, width, size.height),
        topLeft: outerScreen.trRadius * 1.3,
        bottomLeft: outerScreen.trRadius * 1.3,
      ),
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(_axis, 0),
          Offset(_axis - width, 0),
          [
            Color.fromRGBO(0, 0, 0, 0.12 + 0.4 * turned),
            Color.fromRGBO(0, 0, 0, 0.18 * turned),
          ],
        ),
    );
  }

  void _paintOutside(Canvas canvas) {
    final width = _closedWidth ?? child!.size.width / 2;
    canvas.translate(size.width - width, 0);
    final body = RRect.fromRectAndCorners(
      Offset.zero & Size(width, size.height),
      topRight: outerScreen.trRadius * 1.3,
      bottomRight: outerScreen.trRadius * 1.3,
      topLeft: const Radius.circular(14),
      bottomLeft: const Radius.circular(14),
    );
    var dark = 1.0;
    if (_outer case final outer?) {
      dark = Curves.easeIn.transform(math.min(1, _hinge / 0.42));
      paintImage(
        canvas: canvas,
        rect: body.outerRect,
        image: outer,
        fit: BoxFit.fill,
        filterQuality: FilterQuality.medium,
      );
    } else {
      canvas.drawRRect(body, Paint()..color = const Color(0xFF1B1C1F));
    }
    canvas
      ..drawRRect(outerScreen, Paint()..color = Color.fromRGBO(6, 7, 9, dark))
      // light that glides over the glass
      ..drawRRect(
        body,
        Paint()
          ..shader = ui.Gradient.linear(
            Offset(width * (1.3 - 2.6 * _hinge), 0),
            Offset(width * (2 - 2.6 * _hinge), size.height * 0.5),
            const [Color(0x00FFFFFF), Color(0x2EFFFFFF), Color(0x00FFFFFF)],
            const [0, 0.5, 1],
          ),
      );
  }
}

/// Shows [content] once, or as two halves. A scene cannot have a layer
/// twice, so the turned half is a picture of the left one, a new one whenever
/// the content changes. Its links have no `<a>` for the browser.
class _FoldLayer extends OffsetLayer {
  final _content = LayerHandle(OffsetLayer());
  OffsetLayer get content => _content.layer!;
  final _changes = LayerHandle(_ChangesLayer());
  _ChangesLayer get changes => _changes.layer!;

  RenderFold? _fold;
  set fold(RenderFold? value) {
    _fold = value;
    if (value == null) _forgetLeft();
    markNeedsAddToScene();
  }

  ui.Image? _left;

  void _forgetLeft() {
    _left?.dispose();
    _left = null;
  }

  @override
  void dispose() {
    _forgetLeft();
    _content.layer = null;
    _changes.layer = null;
    super.dispose();
  }

  static const _far = 5000.0;

  @override
  void addToScene(ui.SceneBuilder builder) {
    final fold = _fold;
    if (fold == null) return super.addToScene(builder);

    void picture(void Function(Canvas) paint) {
      final recorder = ui.PictureRecorder();
      paint(Canvas(recorder));
      builder.addPicture(Offset.zero, recorder.endRecording());
    }

    final axis = fold._axis;
    final half = Rect.fromLTRB(fold._childOffset.dx, 0, axis, fold.size.height);
    if (fold._showsInside) {
      // Before the content becomes a part of this scene: a layer that is
      // built again replaces the one that is already in a scene. This first
      // build only shows whether anything changed.
      content.buildScene(ui.SceneBuilder()).dispose();
      if (changes.any || _left == null) {
        _forgetLeft();
        _left = content.toImageSync(half, pixelRatio: fold.pixelRatio);
      }
      changes.any = false;
    }
    builder
      ..pushOffset(offset.dx, offset.dy)
      ..pushClipRect(Rect.fromLTRB(axis, -_far, _far, _far));
    addChildrenToScene(builder);
    picture(fold._paintShadow);
    builder
      ..pop()
      ..pushTransform(fold._leaf.storage);
    if (fold._showsInside) {
      picture((canvas) {
        paintImage(
          canvas: canvas,
          rect: half,
          image: _left!,
          fit: BoxFit.fill,
          filterQuality: FilterQuality.medium,
        );
        fold._paintInside(canvas);
      });
    } else {
      picture(fold._paintOutside);
    }
    builder
      ..pop()
      ..pop();
  }
}

/// Notices that something in it was painted again: otherwise, the engine
/// gets the layers of the last frame.
class _ChangesLayer extends OffsetLayer {
  bool any = true;

  @override
  void addToScene(ui.SceneBuilder builder) {
    any = true;
    super.addToScene(builder);
  }
}
