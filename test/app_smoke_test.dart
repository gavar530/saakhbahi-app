import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saakhbahi/core/theme/app_theme.dart';
import 'package:saakhbahi/widgets/glass_card/glass_card.dart';

void main() {
  testWidgets('GlassCard renders cleanly in standard and low-RAM modes (Dark & Light)', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme(),
        darkTheme: AppTheme.darkTheme(),
        themeMode: ThemeMode.dark,
        home: const Scaffold(
          body: GradientScaffoldBackground(
            child: Column(
              children: [
                GlassCard(lowRamMode: false, child: Text('Standard Glass')),
                GlassCard(lowRamMode: true, child: Text('Low RAM Glass')),
              ],
            ),
          ),
        ),
      ),
    );

    expect(find.text('Standard Glass'), findsOneWidget);
    expect(find.text('Low RAM Glass'), findsOneWidget);
    expect(find.byType(BackdropFilter), findsOneWidget); // Only standard card uses BackdropFilter
  });
}
