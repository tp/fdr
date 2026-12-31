# fdr live demo

A mail app and a feed app on a simulated iPhone, Android phone, iPhone Duo (a foldable), iPad and Mac, with the URL of what they show.

```sh
flutter pub get
flutter run -d chrome
flutter test
```

As GitHub Pages serves it, under `/fdr/`:

```sh
flutter build web --base-href /fdr/ --no-web-resources-cdn -o build/pages/fdr
python3 -m http.server 8000 --directory build/pages   # http://localhost:8000/fdr/
```

## What to read

- `lib/mail/mail_navigator.dart`: one state, which mailbox and which message are open, shown as a stack of pages, as a stack next to a message, or as three columns. All have the same URLs.
- `lib/feed/feed_navigator.dart`: tabs that keep their pages and scroll position.
- `lib/demo_router.dart`: the root route, with both apps and the device in the URL.
- `lib/*/..._routes.dart`: the typed routes; `test/routes_test.dart` has every URL.

`lib/site/` is the page around the apps (frames, controls, URL field) and not needed to understand fdr.

## How it works

The site is one Flutter app with one `FdrRouter`. The frame is drawn around the Router in `MaterialApp.router(builder:)`, and gives the pages the device's `MediaQuery`, `Theme.platform` and scrolling. So the browser's address bar, back, forward, reload, and links in new tabs work as in any fdr app.

The device is a query parameter, `/mail/inbox/3?device=ipad`: the path, and with it the identity of the pages, is the same on every device. Switching the device is a step in the browser history.

The iPhone Duo opens and closes with a slider or a button. That only changes the width of the screen: `DemoState.panes` turns it into a number of panes, the only place that does, and the navigators show the same state in another way. The hinge is neither in the URL nor in the history. Half open is open: `lib/site/fold.dart` paints the left half turned, as a picture that is taken again whenever the app changes, and it takes taps where it is seen.

On the iOS devices, a page can be swiped back with the mouse, from the left edge of the screen; `lib/site/swipe_hint.dart` highlights the edge when that would work, asking the route itself.

The "Code" button shows the excerpts of the navigators that belong to what is on the device. They are cut out of the bundled source files, by class and member (`lib/site/code_excerpts.dart`), so there is no copy to keep up to date; a renamed member fails a test. The highlighted entries are the pages that are on Flutter's Navigators at that moment (`lib/site/open_pages.dart`).

## Known limitations

- Scroll positions are not kept when the layout changes: a list or a message starts at the top after folding, or on a device with other panes. Neither is a text selection.
- When the Duo closes, its outer screen stays dark until it is shut. Links on the turned half do not offer the browser's link menu.

## What is not native

Page transitions, swipe back, bars, scroll physics and dialogs are Flutter's own for each platform. The status bar, the Android buttons other than back, and the fonts of the Apple devices (Inter instead of the system font, see `fonts/README.md`) are drawn or replaced. The size of the Duo's two screens and its status column are Apple's numbers; its corners, bezels, camera position and the motion of the hinge are guesses. Keyboard shortcuts, text selection and the on-screen keyboard are those of the visitor's own device, as are haptics and Android's predictive back.
