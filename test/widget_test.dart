import 'package:flutter_test/flutter_test.dart';
import 'package:apexfast/main.dart';

void main() {
  testWidgets('App smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const ApexFastApp());
    expect(find.text('搜索应用、插件、文件或命令...'), findsOneWidget);
  });
}
