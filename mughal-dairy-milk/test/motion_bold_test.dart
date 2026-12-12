import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mughal_dairy_milk/main.dart';
import 'package:mughal_dairy_milk/motion.dart';
import 'package:mughal_dairy_milk/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('MotionIn + AnimatedValue paisay/kg bold dikhata hai', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: MotionIn(
            child: AnimatedValue(
              'Rs 1800 • 10 kg',
              style: TextStyle(fontWeight: FontWeight.w900),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 600));
    final text = tester.widget<Text>(find.text('Rs 1800 • 10 kg'));
    expect(text.style?.fontWeight, FontWeight.w900);
    expect(find.byType(FadeTransition), findsWidgets);
    expect(find.byType(SlideTransition), findsWidgets);
  });

  testWidgets('Settings mein Version + App Developed By Jaani bold hai', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final store = DairyStore();
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: FilledButton(
              onPressed: () => showSettings(context, store),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    final finder = find.textContaining('App Developed By Jaani');
    expect(finder, findsOneWidget);
    expect(find.textContaining('Version 1.0.7'), findsOneWidget);
    final text = tester.widget<Text>(finder);
    expect(text.style?.fontWeight, FontWeight.w900);
  });
}
