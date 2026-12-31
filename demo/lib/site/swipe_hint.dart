import 'dart:math' as math;
import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// Shows a mouse where iOS lets a finger swipe back: the left edge of the
/// screen gets a shade and a grab cursor while a drag from there would close
/// a page. The drag itself is Flutter's own gesture, below this.
class SwipeHint extends StatefulWidget {
  const SwipeHint({super.key, required this.enabled, required this.child});

  /// Whether the simulated device has this gesture.
  final bool enabled;
  final Widget child;

  @override
  State<SwipeHint> createState() => _SwipeHintState();
}

class _SwipeHintState extends State<SwipeHint> {
  bool _isOver = false;
  bool _isDown = false;
  bool _canSwipe = false;

  @override
  void initState() {
    super.initState();
    _afterFrame();
  }

  @override
  void didUpdateWidget(SwipeHint old) {
    super.didUpdateWidget(old);
    // without the region, nothing tells that the mouse has left
    if (!widget.enabled) _isOver = _isDown = false;
  }

  void _hover(PointerEvent event) {
    if (_isOver || event.kind != PointerDeviceKind.mouse) return;
    _isOver = true;
    _update();
  }

  void _exit(PointerEvent event) {
    _isOver = false;
    _update();
  }

  void _update() {
    final canSwipe = _isOver && _closesOnSwipe(context);
    if (canSwipe != _canSwipe) setState(() => _canSwipe = canSwipe);
  }

  // Pages open and close below a mouse that does not move. Not during the
  // frame, as `popGestureEnabled` asks for; and no frame is drawn for this.
  void _afterFrame() {
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _update();
      _afterFrame();
    });
  }

  @override
  Widget build(BuildContext context) {
    // as wide as CupertinoPageRoute's gesture
    final width = math.max(20.0, MediaQuery.paddingOf(context).left);
    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        if (widget.enabled)
          Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            // the cursor stays while the page is dragged
            right: _isDown ? 0 : null,
            width: _isDown ? null : width,
            // translucent and not opaque: the app gets all events too
            child: Listener(
              behavior: HitTestBehavior.translucent,
              onPointerDown: (_) => setState(() => _isDown = _canSwipe),
              onPointerUp: (_) => setState(() => _isDown = false),
              onPointerCancel: (_) => setState(() => _isDown = false),
              child: MouseRegion(
                opaque: false,
                hitTestBehavior: HitTestBehavior.translucent,
                cursor: _isDown
                    ? SystemMouseCursors.grabbing
                    : _canSwipe
                    ? SystemMouseCursors.grab
                    : MouseCursor.defer,
                onEnter: _hover,
                onHover: _hover,
                onExit: _exit,
                child: IgnorePointer(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: AnimatedOpacity(
                      key: const Key('swipe-hint'),
                      opacity: _canSwipe && !_isDown ? 1 : 0,
                      duration: const Duration(milliseconds: 150),
                      child: SizedBox(
                        width: width,
                        height: double.infinity,
                        child: const DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [Color(0xB3808694), Color(0x00808694)],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Whether a swipe from the left edge of [screen] would close a page: asks
/// the page on top of each Navigator that is visible at that edge.
bool _closesOnSwipe(BuildContext screen) {
  final edge = _left(screen);
  var closes = false;
  void visit(Element element) {
    if (closes) return;
    if (element case StatefulElement(state: final NavigatorState navigator)) {
      if (!Visibility.of(element)) return;
      if ((_left(element) - edge).abs() > 0.5) return;
      Route<Object?>? top;
      // true for the first one: nothing is popped
      navigator.popUntil((route) {
        top = route;
        return true;
      });
      if (top case final PageRoute<Object?> page) {
        closes = !page.fullscreenDialog && page.popGestureEnabled;
        page.subtreeContext?.visitChildElements(visit);
      }
      return;
    }
    element.visitChildElements(visit);
  }

  screen.visitChildElements(visit);
  return closes;
}

double _left(BuildContext context) =>
    (context.findRenderObject()! as RenderBox).localToGlobal(Offset.zero).dx;
