import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:fdr_demo/device.dart';
import 'package:fdr_demo/mail/mail_pages.dart';
import 'package:fdr_demo/site/device_frame.dart';
import 'package:fdr_demo/site/highlight.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'site_tester.dart';

double contrast(Color a, Color b) {
  final (x, y) = (a.computeLuminance(), b.computeLuminance());
  return x > y ? (x + 0.05) / (y + 0.05) : (y + 0.05) / (x + 0.05);
}

/// What is behind [text]: the fills of the widgets around it, up to the first
/// opaque one.
Color backgroundOf(Element text) {
  final fills = <Color>[];
  text.visitAncestorElements((element) {
    final fill = switch (element.widget) {
      Material(:final color, :final type) =>
        color ??
            (type == MaterialType.canvas
                ? Theme.of(element).canvasColor
                : null),
      ColoredBox(:final color) => color,
      DecoratedBox(decoration: BoxDecoration(:final color)) => color,
      DecoratedBox(decoration: ShapeDecoration(:final color)) => color,
      _ => null,
    };
    if (fill != null) fills.add(fill);
    return fill == null || fill.a < 1;
  });
  return fills.reversed.reduce((below, fill) => Color.alphaBlend(fill, below));
}

/// The texts on the device that are hard to read, with their contrast.
List<String> unreadable(WidgetTester tester) {
  final texts = find.descendant(
    of: find.byType(DeviceFrame),
    matching: find.byType(RichText),
  );
  final result = <String>{};
  var seen = 0;
  for (final element in texts.hitTestable().evaluate()) {
    if (element.findAncestorWidgetOfExactType<Icon>() != null) continue;
    // Apple's system colours for these have less contrast
    if (element.findAncestorWidgetOfExactType<CupertinoTabBar>() != null ||
        element.findAncestorWidgetOfExactType<CupertinoDialogAction>() !=
            null) {
      continue;
    }
    seen++;
    final background = backgroundOf(element);
    void visit(InlineSpan span, Color? inherited) {
      if (span is! TextSpan) return;
      final color = span.style?.color ?? inherited;
      if (span.text case final text? when text.trim().isNotEmpty) {
        // without a colour the engine paints black
        final ratio = contrast(
          Color.alphaBlend(color ?? Colors.black, background),
          background,
        );
        if (ratio < 4.5) result.add('"$text" ${ratio.toStringAsFixed(1)}');
      }
      for (final child in span.children ?? const <InlineSpan>[]) {
        visit(child, color);
      }
    }

    visit((element.widget as RichText).text, null);
  }
  expect(seen, greaterThan(0));
  return result.toList();
}

void main() {
  for (final device in Device.values) {
    for (final dark in [false, true]) {
      testWidgets('all text is readable on ${device.label}'
          '${dark ? ' in dark mode' : ''}', (tester) async {
        final site = await SiteTester.open(tester, '/feed');
        site.demo.change(() => site.demo.dark = dark);
        for (final url in [
          '/feed',
          '/feed/posts/1',
          '/feed/posts/999',
          '/feed/profile',
          '/feed/profile/settings',
          '/feed/nowhere/at/all',
          '/mail',
          '/mail/inbox',
          '/mail/inbox/3',
          '/mail/inbox/999',
          '/mail/nowhere/at/all',
        ]) {
          await site.type('$url?device=${device.name}');
          expect(site.demo.device, device);
          expect(unreadable(tester), isEmpty, reason: url);
        }

        await site.type('/mail/inbox/3?device=${device.name}');
        tester.widget<MessagePage>(find.byType(MessagePage)).onTrash();
        await tester.pumpAndSettle();
        expect(find.text('Move to trash?'), findsOneWidget);
        expect(unreadable(tester), isEmpty, reason: 'dialog');
      });
    }
  }

  test('the colours of the code panel are readable', () {
    for (final color in CodeColors.text) {
      expect(contrast(color, CodeColors.background), greaterThan(4.5));
      expect(contrast(color, CodeColors.open), greaterThan(4.5));
    }
  });
}
