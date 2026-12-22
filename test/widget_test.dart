import 'package:flutter_test/flutter_test.dart';
import 'package:property_evaluation_app/main.dart';

void main() {
  testWidgets('shows main navigation and calculation form', (tester) async {
    await tester.pumpWidget(const PropertyEvalApp());
    await tester.pumpAndSettle();
    expect(find.text('ارزیابی ملک'), findsOneWidget);
    expect(find.text('قیمت پایه (تومان در هر متر مربع)'), findsOneWidget);
    expect(find.text('محاسبه قیمت نهایی'), findsOneWidget);
    expect(find.text('پروفایل'), findsOneWidget);
  });
}
