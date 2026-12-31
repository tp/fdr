part of 'core.dart';

/// The Flutter page behind [NavPage] and [TabsPage].
///
/// An adaptive page chooses its route when the Navigator creates it, from the
/// platform of the surrounding [Theme] (material_ui's, which falls back to
/// `defaultTargetPlatform`): a Cupertino route (with swipe back) on iOS and
/// macOS, a Material route elsewhere. On the web it is always the Material
/// route, so the app's `pageTransitionsTheme` decides the transition.
///
/// Both routes forward [canPop] to `canPop` and `impliesAppBarDismissal`, so
/// the `AppBar` and `CupertinoNavigationBar` back buttons follow the pop
/// contract; `MaterialPage` and `CupertinoPage` ignore `Page.canPop` there.
class _NavPage extends Page<Object?> {
  const _NavPage({
    super.key,
    super.canPop,
    required this.child,
    required this.style,
    this.title,
    this.maintainState = true,
    this.fullscreenDialog = false,
  });

  final Widget child;
  final _PageStyle style;
  final String? title;
  final bool maintainState;
  final bool fullscreenDialog;

  @override
  Route<Object?> createRoute(BuildContext context) {
    final cupertino = switch (style) {
      _PageStyle.material => false,
      _PageStyle.cupertino => true,
      _PageStyle.adaptive =>
        !kIsWeb &&
            switch (Theme.of(context).platform) {
              TargetPlatform.iOS || TargetPlatform.macOS => true,
              _ => false,
            },
    };
    return cupertino ? _CupertinoRoute(page: this) : _MaterialRoute(page: this);
  }
}

/// Finishes the exit of a page that the state removes while the user drags
/// it back (the iOS swipe; Material routes have it there too).
///
/// The removal pops the route, and the next drag update stops its exit
/// animation. At the end of the gesture Flutter restarts the animation only
/// for a route that is still current, so the page stayed on screen, mounted
/// and unable to take input. Flutter's own `pop` cancels the gesture instead;
/// an update of `Navigator.pages` does not.
mixin _ExitAfterGesture on TransitionRoute<Object?> {
  ValueListenable<bool>? _gesture;

  @override
  bool didPop(Object? result) {
    final popped = super.didPop(result);
    final gesture = navigator?.userGestureInProgressNotifier;
    if (popped && _gesture == null && (gesture?.value ?? false)) {
      _gesture = gesture?..addListener(_gestureChanged);
    }
    return popped;
  }

  void _gestureChanged() {
    if (_gesture?.value ?? false) return;
    _stopListening();
    final controller = this.controller!;
    if (!controller.isAnimating && !controller.isDismissed) {
      controller.reverse();
    }
  }

  void _stopListening() {
    _gesture?.removeListener(_gestureChanged);
    _gesture = null;
  }

  @override
  void dispose() {
    _stopListening();
    super.dispose();
  }
}

class _MaterialRoute extends PageRoute<Object?>
    with MaterialRouteTransitionMixin<Object?>, _ExitAfterGesture {
  _MaterialRoute({required _NavPage page}) : super(settings: page);

  _NavPage get _page => settings as _NavPage;

  @override
  Widget buildContent(BuildContext context) => _page.child;

  @override
  bool get maintainState => _page.maintainState;

  @override
  bool get fullscreenDialog => _page.fullscreenDialog;

  @override
  String get debugLabel => '${super.debugLabel}(${_page.key})';

  @override
  bool get canPop => super.canPop && _page.canPop;

  @override
  bool get impliesAppBarDismissal =>
      super.impliesAppBarDismissal && _page.canPop;
}

class _CupertinoRoute extends PageRoute<Object?>
    with CupertinoRouteTransitionMixin<Object?>, _ExitAfterGesture {
  _CupertinoRoute({required _NavPage page}) : super(settings: page);

  _NavPage get _page => settings as _NavPage;

  @override
  Widget buildContent(BuildContext context) => _page.child;

  @override
  String? get title => _page.title;

  // as cupertino_ui's page-based route: lets a Material page below follow
  @override
  DelegatedTransitionBuilder? get delegatedTransition =>
      fullscreenDialog ? null : CupertinoPageTransition.delegatedTransition;

  @override
  bool get maintainState => _page.maintainState;

  @override
  bool get fullscreenDialog => _page.fullscreenDialog;

  @override
  String get debugLabel => '${super.debugLabel}(${_page.key})';

  @override
  bool get canPop => super.canPop && _page.canPop;

  @override
  bool get impliesAppBarDismissal =>
      super.impliesAppBarDismissal && _page.canPop;
}

/// Whether an adaptive dialog or sheet takes its Cupertino route: by the
/// platform of the surrounding [Theme] only, also on the web, as
/// `AlertDialog.adaptive` does.
bool _isCupertino(
  _PageStyle style,
  BuildContext context, {
  required bool onMacOS,
}) => switch (style) {
  _PageStyle.material => false,
  _PageStyle.cupertino => true,
  _PageStyle.adaptive => switch (Theme.of(context).platform) {
    TargetPlatform.iOS => true,
    TargetPlatform.macOS => onMacOS,
    _ => false,
  },
};

/// The Flutter page behind [DialogPage]: material_ui's or cupertino_ui's
/// dialog route, also without their apps above it.
class _DialogPage extends Page<Object?> {
  const _DialogPage({
    super.key,
    super.canPop,
    required this.style,
    required this.child,
    required this.barrierDismissible,
  });

  final _PageStyle style;
  final Widget child;
  final bool barrierDismissible;

  static Widget _child(BuildContext context) =>
      (ModalRoute.settingsOf(context)! as _DialogPage).child;

  // the route constructors throw without the localizations
  @override
  Route<Object?> createRoute(BuildContext context) =>
      _isCupertino(style, context, onMacOS: true)
      ? _CupertinoDialogRoute(
          context: context,
          page: this,
          barrierLabel:
              Localizations.of<CupertinoLocalizations>(
                context,
                CupertinoLocalizations,
              )?.modalBarrierDismissLabel ??
              'Dismiss',
        )
      : _DialogRoute(
          context: context,
          page: this,
          barrierLabel:
              Localizations.of<MaterialLocalizations>(
                context,
                MaterialLocalizations,
              )?.modalBarrierDismissLabel ??
              'Dismiss',
        );
}

/// Reads the child and the barrier from the current page, like the page
/// routes above: a rebuild hands the route a new page with the same key.
class _DialogRoute extends DialogRoute<Object?> {
  _DialogRoute({
    required super.context,
    required _DialogPage page,
    required super.barrierLabel,
  }) : super(settings: page, builder: _DialogPage._child);

  _DialogPage get _page => settings as _DialogPage;

  @override
  bool get barrierDismissible => _page.canPop && _page.barrierDismissible;
}

/// As [_DialogRoute], with the [SafeArea] that [DialogRoute] has. The barrier
/// color follows a switch to dark mode, like the child.
class _CupertinoDialogRoute extends CupertinoDialogRoute<Object?> {
  _CupertinoDialogRoute({
    required super.context,
    required _DialogPage page,
    required super.barrierLabel,
  }) : super(
         settings: page,
         builder: (context) => SafeArea(child: _DialogPage._child(context)),
       );

  _DialogPage get _page => settings as _DialogPage;

  @override
  bool get barrierDismissible => _page.canPop && _page.barrierDismissible;

  @override
  Color? get barrierColor {
    final context = navigator?.context;
    return context == null
        ? super.barrierColor
        : CupertinoDynamicColor.resolve(kCupertinoModalBarrierColor, context);
  }
}

/// The Flutter page behind [SheetPage].
class _SheetPage extends Page<Object?> {
  const _SheetPage({
    super.key,
    super.canPop,
    required this.style,
    required this.child,
  });

  final _PageStyle style;
  final Widget child;

  static Widget _child(BuildContext context) =>
      (ModalRoute.settingsOf(context)! as _SheetPage).child;

  // on macOS cupertino_ui's sheet is as wide as the window and closes neither
  // by Escape nor by a click outside
  @override
  Route<Object?> createRoute(BuildContext context) =>
      _isCupertino(style, context, onMacOS: false)
      ? _CupertinoSheetRoute(page: this)
      : _MaterialSheetRoute(context: context, page: this);
}

mixin _SheetPop on ModalRoute<Object?> {
  bool get _pageCanPop => (settings as _SheetPage).canPop;

  @override
  bool get canPop => super.canPop && _pageCanPop;

  @override
  bool get impliesAppBarDismissal =>
      super.impliesAppBarDismissal && _pageCanPop;
}

/// material_ui's modal bottom sheet with the barrier `showModalBottomSheet`
/// gives it. It is as high as its child, up to the whole safe area.
class _MaterialSheetRoute extends ModalBottomSheetRoute<Object?>
    with _SheetPop {
  _MaterialSheetRoute._({
    required _SheetPage page,
    required MaterialLocalizations localizations,
  }) : super(
         settings: page,
         builder: _SheetPage._child,
         isScrollControlled: true,
         useSafeArea: true,
         barrierLabel: localizations.scrimLabel,
         barrierOnTapHint: localizations.scrimOnTapHint(
           localizations.bottomSheetLabel,
         ),
       );

  factory _MaterialSheetRoute({
    required BuildContext context,
    required _SheetPage page,
  }) => _MaterialSheetRoute._(
    page: page,
    localizations: _localizations(context) ?? _english,
  );

  static const _english = DefaultMaterialLocalizations();

  static MaterialLocalizations? _localizations(BuildContext context) =>
      Localizations.of<MaterialLocalizations>(context, MaterialLocalizations);

  @override
  bool get isDismissible => _pageCanPop;

  // as showModalBottomSheet, whose default the bare route does not have
  @override
  Color? get modalBarrierColor {
    final theme = Theme.of(navigator!.context);
    return theme.bottomSheetTheme.modalBarrierColor ??
        (theme.useMaterial3
            ? theme.colorScheme.scrim.withValues(alpha: 0.32)
            : Colors.black54);
  }

  /// The sheet needs [MaterialLocalizations], which only material_ui's
  /// `MaterialApp` has.
  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    final sheet = super.buildPage(context, animation, secondaryAnimation);
    if (_localizations(context) != null) return sheet;
    return Localizations.override(
      context: context,
      delegates: const [_EnglishMaterialLocalizations()],
      child: sheet,
    );
  }
}

/// cupertino_ui's sheet, on a [Material] in the background color of a page:
/// the sheet itself has neither a surface nor a text style.
///
/// Its scroll controller is the primary one of the child, so a list in it
/// drags the sheet down from its top. A drag that may not pop is refused in
/// [_PageNavigatorState._refusesDrag]; `enableDrag: false` would not stop
/// one that starts on that list.
class _CupertinoSheetRoute extends CupertinoSheetRoute<Object?>
    with _SheetPop, _ExitAfterGesture {
  _CupertinoSheetRoute({required _SheetPage page})
    : super(
        settings: page,
        scrollableBuilder: (context, controller) => Material(
          color: CupertinoTheme.of(context).scaffoldBackgroundColor,
          // in a CupertinoApp the text of a Cupertino page, not Material's
          textStyle: context.findAncestorWidgetOfExactType<Theme>() == null
              ? CupertinoTheme.of(context).textTheme.textStyle
              : null,
          child: PrimaryScrollController(
            controller: controller,
            child: _SheetPage._child(context),
          ),
        ),
      );
}

/// `DefaultMaterialLocalizations.delegate` supports English locales only, so
/// it adds nothing in e.g. a German `CupertinoApp`.
class _EnglishMaterialLocalizations
    extends LocalizationsDelegate<MaterialLocalizations> {
  const _EnglishMaterialLocalizations();

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<MaterialLocalizations> load(Locale locale) =>
      SynchronousFuture(const DefaultMaterialLocalizations());

  @override
  bool shouldReload(_EnglishMaterialLocalizations old) => false;
}
