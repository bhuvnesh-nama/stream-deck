import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_deck/screens/stream_desk_home.dart';
import 'package:stream_deck/theme/deck_theme.dart';

void main() {
  testWidgets(
    'Stream Desk renders clean landscape pairing screen without header or navbar',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(844, 390);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        MaterialApp(
          theme: DeckTheme.buildTheme(),
          home: const StreamDeskHome(autoDiscoverOnLaunch: false),
        ),
      );
      await tester.pump();

      expect(find.text('Connect Stream Deck'), findsOneWidget);
      expect(find.text('6-Digit Code'), findsOneWidget);
      expect(find.text('Pair & Sync Deck'), findsOneWidget);
      expect(find.text('STUDIO-PC'), findsNothing);
    },
  );
}
