import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mon_app/widgets/carte_villes.dart';

import 'aide/fausse_api.dart';

void main() {
  setUp(preparer);

  testWidgets('zoomer garde le centre de la partie visible en place', (tester) async {
    telephone(tester);
    await tester.pumpWidget(
      dansLAppli(Scaffold(body: CarteVilles(villes: const [], onChoisir: (_) {}, margeHaut: 60, margeBas: 300))),
    );
    await attendre(tester, 2);
    MapCamera camera() => MapCamera.of(tester.element(find.byType(MarkerLayer)));
    final visible = camera().nonRotatedSize.center(Offset.zero) + const Offset(0, (60 - 300) / 2);
    final avant = camera().screenOffsetToLatLng(visible);
    final zoom = camera().zoom;

    await tester.tap(find.byTooltip('Zoomer'));
    await attendre(tester, 4);
    await tester.tap(find.byTooltip('Zoomer'));
    await attendre(tester, 4);

    final apres = camera().screenOffsetToLatLng(visible);
    expect(camera().zoom, closeTo(zoom + 2, 0.001));
    expect(apres.latitude, closeTo(avant.latitude, 0.01));
    expect(apres.longitude, closeTo(avant.longitude, 0.01));
  });
}
