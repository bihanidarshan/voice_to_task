import 'package:flutter_test/flutter_test.dart';
import 'package:voice_to_task/task_extractor.dart';

void main() {
  final currentDate = DateTime(2026, 5, 28);

  test('extracts Hinglish electricity bill task', () {
    final tasks = TaskExtractor.extract(
      'Mujhe light bill bharna hai iss mahine ke 30 tarikh ko',
      currentDate: currentDate,
    );

    expect(tasks, hasLength(1));
    expect(tasks.first.toJson(), containsPair('title', 'Pay electricity bill'));
    expect(tasks.first.toJson(), containsPair('due_date', '2026-05-30'));
    expect(tasks.first.toJson(), containsPair('category', 'Bills'));
    expect(tasks.first.toJson(), containsPair('priority', 'High'));
  });

  test('extracts doctor appointment for tomorrow morning', () {
    final tasks = TaskExtractor.extract(
      'Kal doctor ke paas jaana hai subah 10 baje',
      currentDate: currentDate,
    );

    expect(tasks, hasLength(1));
    expect(tasks.first.toJson(), containsPair('title', 'Visit doctor'));
    expect(tasks.first.toJson(), containsPair('due_date', '2026-05-29'));
    expect(tasks.first.toJson(), containsPair('due_time', '10:00'));
    expect(tasks.first.toJson(), containsPair('category', 'Health'));
    expect(tasks.first.toJson(), containsPair('priority', 'Medium'));
  });

  test('extracts multiple tasks separated by aur', () {
    final tasks = TaskExtractor.extract(
      'Kal office meeting hai shaam 6 baje aur groceries buy karna',
      currentDate: currentDate,
    );

    expect(tasks, hasLength(2));
    expect(tasks.first.toJson(), containsPair('category', 'Work'));
    expect(tasks.last.toJson(), containsPair('title', 'Buy groceries'));
    expect(tasks.last.toJson(), containsPair('due_date', '2026-05-29'));
  });
}
