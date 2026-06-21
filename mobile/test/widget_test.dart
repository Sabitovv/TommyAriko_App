import 'package:flutter_test/flutter_test.dart';

import 'package:tommy_ariko_warranty/main.dart';

void main() {
  testWidgets('Tommy Ariko splash renders', (WidgetTester tester) async {
    await tester.pumpWidget(const TommyArikoApp());

    expect(find.text('ARIKO'), findsOneWidget);
    expect(find.text('Начать'), findsOneWidget);
  });
}
