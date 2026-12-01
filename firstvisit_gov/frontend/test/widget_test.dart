import 'package:flutter_test/flutter_test.dart';
import 'package:civicease_web/core/api_client.dart';
import 'package:civicease_web/main.dart';

void main() {
  testWidgets('CivicEase renders Auth screen when unauthenticated',
      (WidgetTester tester) async {
    await tester.pumpWidget(CivicEaseApp(apiClient: ApiClient()));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.textContaining('CivicEase'), findsWidgets);
  });
}
