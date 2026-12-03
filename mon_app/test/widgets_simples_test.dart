import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mon_app/layout/responsive.dart';
import 'package:mon_app/theme/theme_controller.dart';
import 'package:mon_app/widgets/cards.dart';
import 'package:mon_app/widgets/theme_toggle.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<double> _marge(WidgetTester tester, Size taille) async {
  tester.view.physicalSize = taille;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  late double marge;
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) {
          marge = Responsive.sidePadding(context);
          return const SizedBox();
        },
      ),
    ),
  );
  return marge;
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('EmptyState', () {
    testWidgets('sans onRetry : pas de bouton', (tester) async {
      await tester.pumpWidget(const MaterialApp(home: Scaffold(body: EmptyState(message: 'Rien ici'))));
      expect(find.text('Rien ici'), findsOneWidget);
      expect(find.text('Réessayer'), findsNothing);
    });

    testWidgets('avec onRetry : le bouton rappelle', (tester) async {
      var appels = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: EmptyState(message: 'Erreur', onRetry: () => appels++)),
        ),
      );
      await tester.tap(find.text('Réessayer'));
      expect(appels, 1);
    });
  });

  testWidgets('ThemeToggleButton bascule et change son libellé', (tester) async {
    final controller = ThemeController();
    await tester.pumpWidget(
      ThemeScope(
        controller: controller,
        child: const MaterialApp(home: Scaffold(body: ThemeToggleButton())),
      ),
    );
    expect(find.byTooltip('Thème clair'), findsOneWidget);
    await tester.tap(find.byType(IconButton));
    await tester.pumpAndSettle();
    expect(controller.value, ThemeMode.light);
    expect(find.byTooltip('Thème sombre'), findsOneWidget);
  });

  group('Responsive', () {
    testWidgets('téléphone : 16', (tester) async {
      expect(await _marge(tester, const Size(390, 844)), 16);
    });

    testWidgets('tablette : 32', (tester) async {
      expect(await _marge(tester, const Size(768, 1024)), 32);
    });

    testWidgets('grand écran : contenu centré sur 720', (tester) async {
      expect(await _marge(tester, const Size(1920, 1080)), (1920 - 720) / 2);
    });
  });
}
