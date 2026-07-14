import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lottieprobe/src/app.dart';
import 'package:lottieprobe/src/viewer/presentation/viewer_screen.dart';

void main() {
  testWidgets('uses the dark Material 3 viewer application shell', (
    tester,
  ) async {
    await tester.pumpWidget(const ProviderScope(child: LottieProbeApp()));

    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.title, 'LottieProbe');
    expect(app.debugShowCheckedModeBanner, isFalse);
    expect(app.theme?.useMaterial3, isTrue);
    expect(app.theme?.brightness, Brightness.dark);
    expect(app.theme?.colorScheme.primary, isNot(Colors.blue));
    expect(find.byType(ViewerScreen), findsOneWidget);
  });
}
