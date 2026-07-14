import 'package:flutter/material.dart';

import 'viewer/presentation/viewer_screen.dart';

final class LottieProbeApp extends StatelessWidget {
  const LottieProbeApp({super.key});

  static const _accent = Color(0xff8b5cf6);

  @override
  Widget build(BuildContext context) {
    final colors = ColorScheme.fromSeed(
      seedColor: _accent,
      brightness: Brightness.dark,
    );
    return MaterialApp(
      title: 'LottieProbe',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorScheme: colors,
        scaffoldBackgroundColor: const Color(0xff0d0c14),
        focusColor: colors.primary.withValues(alpha: 0.24),
        visualDensity: VisualDensity.standard,
      ),
      home: const ViewerScreen(),
    );
  }
}
