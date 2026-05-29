import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

import 'task_extractor.dart';
import 'task_item.dart';

void main() {
  runApp(const VoiceToTaskApp());
}

class VoiceToTaskApp extends StatelessWidget {
  const VoiceToTaskApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Voice To Task',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.indigo),
        useMaterial3: true,
      ),
      home: const VoiceTaskHomePage(),
    );
  }
}

class VoiceTaskHomePage extends StatefulWidget {
  const VoiceTaskHomePage({super.key});

  @override
  State<VoiceTaskHomePage> createState() => _VoiceTaskHomePageState();
}

class _VoiceTaskHomePageState extends State<VoiceTaskHomePage> {
  final SpeechToText _speech = SpeechToText();
  final TextEditingController _inputController = TextEditingController();

  bool _speechReady = false;
  bool _isListening = false;
  String _status = 'Tap the mic and speak a Hinglish, Hindi, or English task.';
  String _lastHeard = '';
  List<TaskItem> _tasks = const [];

  @override
  void dispose() {
    _inputController.dispose();
    super.dispose();
  }

  Future<void> _ensureSpeechReady() async {
    if (_speechReady) {
      return;
    }

    final available = await _speech.initialize(
      onStatus: (status) {
        if (!mounted) {
          return;
        }
        setState(() {
          _status = 'Speech status: $status';
          _isListening = status == 'listening';
        });
      },
      onError: (error) {
        if (!mounted) {
          return;
        }
        setState(() {
          _status = 'Speech error: ${error.errorMsg}';
          _isListening = false;
        });
      },
    );

    if (!mounted) {
      return;
    }
    setState(() {
      _speechReady = available;
      _status = available
          ? 'Listening is ready.'
          : 'Speech recognition is not available on this device.';
    });
  }

  Future<void> _startListening() async {
    await _ensureSpeechReady();
    if (!_speechReady) {
      return;
    }

    setState(() {
      _isListening = true;
      _status =
          'Listening... say something like "Kal doctor ke paas jaana hai subah 10 baje".';
    });

    await _speech.listen(
      onResult: _handleSpeechResult,
      listenOptions: SpeechListenOptions(
        listenFor: const Duration(seconds: 45),
        pauseFor: const Duration(seconds: 4),
        partialResults: true,
        cancelOnError: true,
        localeId: 'en_IN',
        listenMode: ListenMode.confirmation,
      ),
    );
  }

  Future<void> _stopListening() async {
    await _speech.stop();
    if (!mounted) {
      return;
    }
    setState(() {
      _isListening = false;
      _status = 'Stopped listening.';
    });
    _extractTasks(_inputController.text);
  }

  void _handleSpeechResult(SpeechRecognitionResult result) {
    final words = result.recognizedWords.trim();
    if (words.isEmpty || !mounted) {
      return;
    }

    setState(() {
      _lastHeard = words;
      _inputController.text = words;
      _inputController.selection = TextSelection.fromPosition(
        TextPosition(offset: _inputController.text.length),
      );
      _status = result.finalResult ? 'Final speech captured.' : 'Listening...';
    });

    if (result.finalResult) {
      _extractTasks(words);
    }
  }

  void _extractTasks(String input) {
    setState(() {
      _tasks = TaskExtractor.extract(input);
      _status = _tasks.isEmpty
          ? 'No task found. Try adding an action, date, or time.'
          : 'Extracted ${_tasks.length} task${_tasks.length == 1 ? '' : 's'}.';
    });
  }

  void _clearAll() {
    setState(() {
      _inputController.clear();
      _lastHeard = '';
      _tasks = const [];
      _status = 'Cleared. Ready for the next voice note.';
    });
  }

  String get _jsonOutput {
    return const JsonEncoder.withIndent(
      '  ',
    ).convert({'tasks': _tasks.map((task) => task.toJson()).toList()});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Voice To Task'), centerTitle: false),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _StatusCard(status: _status, isListening: _isListening),
              const SizedBox(height: 16),
              TextField(
                controller: _inputController,
                minLines: 3,
                maxLines: 6,
                textInputAction: TextInputAction.newline,
                decoration: const InputDecoration(
                  border: OutlineInputBorder(),
                  labelText: 'Voice text or manual input',
                  hintText:
                      'Mujhe light bill bharna hai iss mahine ke 30 tarikh ko',
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  FilledButton.icon(
                    onPressed: _isListening ? _stopListening : _startListening,
                    icon: Icon(_isListening ? Icons.stop : Icons.mic),
                    label: Text(_isListening ? 'Stop' : 'Start voice'),
                  ),
                  FilledButton.tonalIcon(
                    onPressed: () => _extractTasks(_inputController.text),
                    icon: const Icon(Icons.auto_awesome),
                    label: const Text('Extract task'),
                  ),
                  OutlinedButton.icon(
                    onPressed: _clearAll,
                    icon: const Icon(Icons.clear),
                    label: const Text('Clear'),
                  ),
                ],
              ),
              if (_lastHeard.isNotEmpty) ...[
                const SizedBox(height: 16),
                _InfoCard(title: 'Last heard', child: Text(_lastHeard)),
              ],
              const SizedBox(height: 16),
              _InfoCard(
                title: 'Tasks table',
                child: _TasksTable(tasks: _tasks),
              ),
              const SizedBox(height: 16),
              _InfoCard(
                title: 'Structured JSON',
                child: SelectableText(
                  _jsonOutput,
                  style: Theme.of(
                    context,
                  ).textTheme.bodySmall?.copyWith(fontFamily: 'monospace'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({required this.status, required this.isListening});

  final String status;
  final bool isListening;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Card(
      color: isListening ? colorScheme.primaryContainer : colorScheme.surface,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(
          children: [
            Icon(
              isListening ? Icons.graphic_eq : Icons.task_alt,
              color: isListening ? colorScheme.primary : colorScheme.secondary,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                status,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
            child,
          ],
        ),
      ),
    );
  }
}

class _TasksTable extends StatelessWidget {
  const _TasksTable({required this.tasks});

  final List<TaskItem> tasks;

  @override
  Widget build(BuildContext context) {
    if (tasks.isEmpty) {
      return const Text('No tasks yet. Use the mic or type a task above.');
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DataTable(
        columns: const [
          DataColumn(label: Text('Title')),
          DataColumn(label: Text('Due Date')),
          DataColumn(label: Text('Time')),
          DataColumn(label: Text('Category')),
          DataColumn(label: Text('Priority')),
          DataColumn(label: Text('Recurring')),
          DataColumn(label: Text('Confidence')),
        ],
        rows: tasks
            .map((task) {
              return DataRow(
                cells: [
                  DataCell(Text(task.title)),
                  DataCell(Text(task.dueDate ?? '-')),
                  DataCell(Text(task.dueTime ?? '-')),
                  DataCell(Text(task.category)),
                  DataCell(Text(task.priority)),
                  DataCell(Text(task.recurringPattern ?? 'No')),
                  DataCell(Text(task.confidence.toStringAsFixed(2))),
                ],
              );
            })
            .toList(growable: false),
      ),
    );
  }
}
