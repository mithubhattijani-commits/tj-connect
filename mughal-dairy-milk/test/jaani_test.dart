import 'package:flutter_test/flutter_test.dart';
import 'package:mughal_dairy_milk/assistant_parser.dart';

void main() {
  test('Jaani shop received Urdu script', () {
    final c = parseAssistantCommand('جانی، دکان ۱ صبح ۲۰ کلو دودھ آیا');
    expect(c.intent, AssistantIntent.chillerOut);
    expect(c.shop, 1);
    expect(c.dest, 'shop1');
    expect(c.qtyKg, 20);
    expect(c.session, AssistantSession.subah);
  });
  test('Jaani farm kharcha jagah', () {
    final c = parseAssistantCommand(
      'Jaani farm par wanda ka 5000 rupay kharcha hua',
    );
    expect(c.intent, AssistantIntent.expense);
    expect(c.dest, 'farm');
    expect(c.amount, 5000);
  });
  test('Jaani shop2 kharcha', () {
    final c = parseAssistantCommand('Jaani shop 2 bijli kharcha 2000 rupay');
    expect(c.intent, AssistantIntent.expense);
    expect(c.dest, 'shop1');
    expect(c.amount, 2000);
  });
}
