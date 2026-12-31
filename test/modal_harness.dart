// What the dialog and sheet tests share: a navigator with a home page and
// whatever modal page the test builds above it.
import 'package:fdr/fdr.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

typedef Entries = List<NavEntry<Never>> Function(ModalNavState state);

class ModalNav extends StatefulNavigator<Never> {
  const ModalNav(this.builder);
  final Entries builder;
  @override
  ModalNavState createState() => ModalNavState();
}

class ModalNavState extends StatefulNavigatorState<ModalNav, Never> {
  static late ModalNavState latest;

  bool shown = true;
  bool canPop = true;
  bool flag = false;
  int n = 0;
  int pops = 0;

  VoidCallback? get onPop => canPop ? pop : null;

  void pop() => setState(() {
    pops++;
    shown = false;
  });

  @override
  List<NavEntry<Never>> build() {
    latest = this;
    return navigator.builder(this);
  }
}

int homeTaps = 0;

/// Its button is in the corner, above any bottom sheet.
NavPage<Never> home() => NavPage(
  child: Align(
    alignment: Alignment.topLeft,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => homeTaps++,
      child: const SizedBox(width: 50, height: 40, child: Text('home')),
    ),
  ),
);

/// The content of a modal page.
const content = Key('content');

Widget body([double height = 300]) => SizedBox(
  key: content,
  height: height,
  width: double.infinity,
  child: const Text('body'),
);

Future<void> show(
  WidgetTester tester,
  Entries entries, {
  TargetPlatform platform = TargetPlatform.iOS,
  Widget Function(Widget home)? app,
}) async {
  homeTaps = 0;
  await tester.pumpWidget(const SizedBox());
  final navigator = DeclarativeNavigator(navigator: ModalNav(entries));
  await tester.pumpWidget(
    app?.call(navigator) ??
        MaterialApp(
          theme: ThemeData(platform: platform),
          home: navigator,
        ),
  );
  await tester.pumpAndSettle();
}

ModalRoute<Object?> routeOf(WidgetTester tester) =>
    ModalRoute.of(tester.element(find.byKey(content)))!;

/// Where the content is, or null if it is gone.
Rect? place(WidgetTester tester) => find.byKey(content).evaluate().isEmpty
    ? null
    : tester.getRect(find.byKey(content));

/// No error, no gesture left in progress, and with [closed] the page below
/// takes input again.
Future<void> expectSettled(WidgetTester tester, {bool closed = false}) async {
  expect(tester.takeException(), isNull);
  expect(
    tester
        .stateList<NavigatorState>(find.bySubtype<Navigator>())
        .any((navigator) => navigator.userGestureInProgress),
    isFalse,
  );
  if (!closed) return;
  expect(place(tester), isNull);
  await tester.tap(find.text('home'));
  expect(homeTaps, 1);
}
