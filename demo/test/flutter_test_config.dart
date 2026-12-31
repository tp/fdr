import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Lays out with the demo's own fonts: the default test font is so wide that
/// rows overflow.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final (family, files) in [
    ('Inter', ['Inter-400', 'Inter-600']),
    ('CupertinoSystemText', ['Inter-400', 'Inter-600']),
    ('CupertinoSystemDisplay', ['Inter-400', 'Inter-600']),
    ('JetBrainsMono', ['JetBrainsMono-Regular']),
    ('Roboto', ['Roboto-Regular', 'Roboto-Medium']),
  ]) {
    final loader = FontLoader(family);
    for (final file in files) {
      loader.addFont(rootBundle.load('fonts/$file.ttf'));
    }
    await loader.load();
  }
  await testMain();
}
