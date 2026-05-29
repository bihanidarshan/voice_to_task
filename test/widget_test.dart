import 'package:flutter_test/flutter_test.dart';
import 'package:voice_to_task/main.dart';

void main() {
  testWidgets('shows voice task extraction UI', (tester) async {
    await tester.pumpWidget(const VoiceToTaskApp());

    expect(find.text('Voice To Task'), findsOneWidget);
    expect(find.text('Start voice'), findsOneWidget);
    expect(find.text('Extract task'), findsOneWidget);
    expect(find.text('Tasks table'), findsOneWidget);
  });
}
