import 'package:material_ui/material_ui.dart';

/// Opens and closes the iPhone Duo, by hand or by itself.
class HingeControl extends StatefulWidget {
  const HingeControl({super.key, required this.hinge});
  final ValueNotifier<double> hinge;

  @override
  State<HingeControl> createState() => _HingeControlState();
}

class _HingeControlState extends State<HingeControl>
    with SingleTickerProviderStateMixin {
  late final AnimationController _motion = AnimationController(vsync: this)
    ..addListener(() => widget.hinge.value = _motion.value);

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  void _moveTo(double end) {
    _motion.value = widget.hinge.value;
    _motion.animateTo(
      end,
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 1100),
      curve: Curves.easeInOutCubic,
    );
  }

  void _drag(double value) {
    _motion.stop();
    // almost closed is closed
    widget.hinge.value = switch (value) {
      < 0.03 => 0,
      > 0.97 => 1,
      _ => value,
    };
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: widget.hinge,
    builder: (context, hinge, _) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: 160,
          height: 32,
          child: Slider(
            value: hinge,
            semanticFormatterCallback: (value) =>
                '${(value * 180).round()} degrees open',
            onChanged: _drag,
          ),
        ),
        SizedBox(
          width: 84,
          child: TextButton(
            onPressed: () => _moveTo(hinge < 0.5 ? 1 : 0),
            child: Text(hinge < 0.5 ? 'Open' : 'Close'),
          ),
        ),
      ],
    ),
  );
}
