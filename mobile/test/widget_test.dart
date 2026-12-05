import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:smart_gps_tracker/main.dart';
import 'package:smart_gps_tracker/services/api_service.dart';
import 'package:smart_gps_tracker/services/storage_service.dart';

void main() {
  testWidgets('Role selector renders Parent and Child modes', (tester) async {
    SharedPreferences.setMockInitialValues({'language': 'tk'});
    final storage = await StorageService.init();
    final api = ApiService(storage);

    await tester.pumpWidget(SmartGpsApp(storage: storage, api: api));
    await tester.pumpAndSettle();

    expect(find.text('Ene-ata görnüşi'), findsOneWidget);
    expect(find.text('Çaga görnüşi'), findsOneWidget);
  });
}
