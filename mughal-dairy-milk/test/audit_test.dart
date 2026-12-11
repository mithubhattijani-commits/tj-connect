import 'package:flutter_test/flutter_test.dart';
import 'package:mughal_dairy_milk/main.dart';
import 'package:mughal_dairy_milk/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('phone normalize aur number parse', () {
    expect(normalizePhone('0309-0808180'), '923090808180');
    expect(normalizePhone('+92 309 0808180'), '923090808180');
    expect(normalizePhone('0308 5270907'), '923085270907');
    expect(displayPhone('923085270907'), '0308 5270907');
    expect(parseNum('12,5'), 12.5);
    expect(parseNum(''), isNull);
  });

  test('ghalat settings save nahi hoti', () async {
    SharedPreferences.setMockInitialValues({});
    final s = DairyStore();
    s.setWhatsapp('123');
    expect(s.whatsappNumber, '923090808180');
    s.setWhatsapp('03090808180');
    expect(s.whatsappNumber, '03090808180');
    expect(s.reportWhatsappNumber, '923085270907');
    s.setReportWhatsapp('123');
    expect(s.reportWhatsappNumber, '923085270907');
    s.setDefaultRate(0);
    s.setDefaultRate(-5);
    expect(s.defaultRate, 180);
    s.setDefaultRate(200);
    expect(s.defaultRate, 200);
  });
}
