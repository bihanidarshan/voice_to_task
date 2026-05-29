import 'task_item.dart';

class TaskExtractor {
  static List<TaskItem> extract(String input, {DateTime? currentDate}) {
    final cleanedInput = input.trim();
    if (cleanedInput.isEmpty) {
      return const [];
    }

    final anchorDate = _dateOnly(currentDate ?? DateTime.now());
    final globalDate = _parseDate(cleanedInput, anchorDate);
    final globalTime = _parseTime(cleanedInput);
    final globalRecurringPattern = _parseRecurringPattern(cleanedInput);

    return _splitTasks(cleanedInput)
        .map(
          (part) => _extractOne(
            part,
            anchorDate,
            inheritedDate: globalDate,
            inheritedTime: globalTime,
            inheritedRecurringPattern: globalRecurringPattern,
          ),
        )
        .whereType<TaskItem>()
        .toList(growable: false);
  }

  static TaskItem? _extractOne(
    String input,
    DateTime currentDate, {
    DateTime? inheritedDate,
    String? inheritedTime,
    String? inheritedRecurringPattern,
  }) {
    final text = input.trim();
    if (text.isEmpty) {
      return null;
    }

    final dueDate = _parseDate(text, currentDate) ?? inheritedDate;
    final dueTime = _parseTime(text) ?? inheritedTime;
    final recurringPattern =
        _parseRecurringPattern(text) ?? inheritedRecurringPattern;
    final category = _categoryFor(text);
    final title = _titleFor(text, category);
    final description = _descriptionFor(text, title, category);
    final priority = _priorityFor(text, category, dueDate, dueTime);
    final confidence = _confidenceFor(
      text,
      category,
      dueDate,
      dueTime,
      recurringPattern,
    );

    return TaskItem(
      title: title,
      description: description,
      dueDate: dueDate == null ? null : _isoDate(dueDate),
      dueTime: dueTime,
      category: category,
      priority: priority,
      isRecurring: recurringPattern != null,
      recurringPattern: recurringPattern,
      confidence: confidence,
    );
  }

  static List<String> _splitTasks(String input) {
    final normalized = input.replaceAll(RegExp(r'\s+'), ' ').trim();
    return normalized
        .split(
          RegExp(r'\s+(?:aur|and|also|plus|phir)\s+', caseSensitive: false),
        )
        .map((part) => part.trim())
        .where((part) => part.isNotEmpty)
        .toList(growable: false);
  }

  static String _categoryFor(String input) {
    final text = _canonical(input);
    final isBuying = _hasAny(text, [
      'buy',
      'purchase',
      'shop',
      'kharid',
      'kharidna',
      'khareed',
      'khareedna',
    ]);

    if (_hasAny(text, [
      'bill',
      'recharge',
      'payment',
      'pay',
      'bharna',
      'bijli',
    ])) {
      return 'Bills';
    }
    if (_hasAny(text, [
      'meeting',
      'work',
      'office',
      'client',
      'project',
      'deadline',
    ])) {
      return 'Work';
    }
    if (isBuying) {
      return 'Shopping';
    }
    if (_hasAny(text, [
      'health',
      'gym',
      'doctor',
      'hospital',
      'medicine',
      'dawai',
      'dava',
    ])) {
      return 'Health';
    }
    return 'Personal';
  }

  static String _priorityFor(
    String input,
    String category,
    DateTime? dueDate,
    String? dueTime,
  ) {
    final text = _canonical(input);
    if (category == 'Bills' ||
        _hasAny(text, ['payment deadline', 'last date', 'due payment'])) {
      return 'High';
    }
    if (dueDate != null ||
        dueTime != null ||
        _hasAny(text, ['appointment', 'meeting', 'office', 'doctor'])) {
      return 'Medium';
    }
    return 'Low';
  }

  static String _titleFor(String input, String category) {
    final text = _canonical(input);

    if (category == 'Bills') {
      if (_hasAny(text, ['light bill', 'electricity', 'bijli'])) {
        return 'Pay electricity bill';
      }
      if (_hasAny(text, ['water bill', 'paani bill'])) {
        return 'Pay water bill';
      }
      if (_hasAny(text, ['gas bill'])) {
        return 'Pay gas bill';
      }
      if (_hasAny(text, ['recharge'])) {
        return 'Recharge phone';
      }
      if (_hasAny(text, ['rent'])) {
        return 'Pay rent';
      }
      if (_hasAny(text, ['payment', 'pay'])) {
        return 'Make payment';
      }
      return 'Pay bill';
    }

    if (category == 'Work') {
      if (_hasAny(text, ['meeting'])) {
        return 'Attend meeting';
      }
      if (_hasAny(text, ['office'])) {
        return 'Go to office';
      }
      if (_hasAny(text, ['call'])) {
        return 'Make work call';
      }
      return 'Complete work task';
    }

    if (category == 'Shopping') {
      final item = _shoppingItem(text);
      return 'Buy $item';
    }

    if (category == 'Health') {
      if (_hasAny(text, ['doctor'])) {
        return 'Visit doctor';
      }
      if (_hasAny(text, ['gym'])) {
        return 'Go to gym';
      }
      if (_hasAny(text, ['medicine', 'dawai', 'dava'])) {
        return 'Take medicine';
      }
      if (_hasAny(text, ['hospital'])) {
        return 'Visit hospital';
      }
      return 'Complete health task';
    }

    final normalizedTitle = _sentenceCase(_removeTaskNoise(text));
    return normalizedTitle.isEmpty ? 'Personal task' : normalizedTitle;
  }

  static String? _descriptionFor(String input, String title, String category) {
    final text = _canonical(input);
    if (category == 'Health' && _hasAny(text, ['doctor'])) {
      return 'Doctor appointment';
    }
    return title;
  }

  static String _shoppingItem(String text) {
    if (_hasAny(text, ['grocery', 'groceries', 'rashan', 'kirana'])) {
      return 'groceries';
    }
    if (_hasAny(text, ['medicine', 'dawai', 'dava'])) {
      return 'medicine';
    }

    final cleaned = _removeTaskNoise(text)
        .replaceAll(
          RegExp(
            r'\b(buy|purchase|shop|kharid|kharidna|khareed|khareedna)\b',
            caseSensitive: false,
          ),
          ' ',
        )
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();

    return cleaned.isEmpty ? 'items' : cleaned;
  }

  static DateTime? _parseDate(String input, DateTime currentDate) {
    final text = _canonical(input);

    if (_hasAny(text, ['day after tomorrow', 'parso', 'parson', 'परसों'])) {
      return currentDate.add(const Duration(days: 2));
    }
    if (_hasAny(text, ['tomorrow', 'kal', 'कल'])) {
      return currentDate.add(const Duration(days: 1));
    }
    if (_hasAny(text, ['today', 'aaj', 'आज'])) {
      return currentDate;
    }

    final weekdayDate = _parseWeekdayDate(text, currentDate);
    if (weekdayDate != null) {
      return weekdayDate;
    }

    final monthDate = _parseMonthDate(text, currentDate);
    if (monthDate != null) {
      return monthDate;
    }

    return _parseDayOfMonth(text, currentDate);
  }

  static DateTime? _parseWeekdayDate(String text, DateTime currentDate) {
    for (final entry in _weekdayAliases.entries) {
      final alias = entry.key;
      if (!_containsToken(text, alias)) {
        continue;
      }

      final nextRequested = _hasAny(text, [
        'next $alias',
        'agle $alias',
        'agla $alias',
        'coming $alias',
      ]);
      var dayDelta = (entry.value - currentDate.weekday) % 7;
      if (nextRequested && dayDelta == 0) {
        dayDelta = 7;
      }
      return currentDate.add(Duration(days: dayDelta));
    }
    return null;
  }

  static DateTime? _parseMonthDate(String text, DateTime currentDate) {
    final dateThenMonth = RegExp(
      r'\b(\d{1,2})(?:st|nd|rd|th)?\s+([a-z]+)(?:\s+(\d{4}))?\b',
    );
    for (final match in dateThenMonth.allMatches(text)) {
      final month = _months[match.group(2)];
      if (month == null) {
        continue;
      }
      final day = int.tryParse(match.group(1)!);
      final year = int.tryParse(match.group(3) ?? '') ?? currentDate.year;
      final date = _safeDate(year, month, day);
      if (date == null) {
        continue;
      }
      return date.isBefore(currentDate) && match.group(3) == null
          ? _safeDate(year + 1, month, day)
          : date;
    }

    final monthThenDate = RegExp(
      r'\b([a-z]+)\s+(\d{1,2})(?:st|nd|rd|th)?(?:,?\s+(\d{4}))?\b',
    );
    for (final match in monthThenDate.allMatches(text)) {
      final month = _months[match.group(1)];
      if (month == null) {
        continue;
      }
      final day = int.tryParse(match.group(2)!);
      final year = int.tryParse(match.group(3) ?? '') ?? currentDate.year;
      final date = _safeDate(year, month, day);
      if (date == null) {
        continue;
      }
      return date.isBefore(currentDate) && match.group(3) == null
          ? _safeDate(year + 1, month, day)
          : date;
    }

    return null;
  }

  static DateTime? _parseDayOfMonth(String text, DateTime currentDate) {
    final patterns = [
      RegExp(r'\b(\d{1,2})(?:st|nd|rd|th)?\s*(?:tarikh|tareekh|date)\b'),
      RegExp(r'\b(?:on|ko)\s+(\d{1,2})(?:st|nd|rd|th)?\b'),
      RegExp(r'\b(\d{1,2})(?:st|nd|rd|th)\b'),
    ];

    for (final pattern in patterns) {
      final match = pattern.firstMatch(text);
      if (match == null) {
        continue;
      }

      final day = int.tryParse(match.group(1)!);
      var month = currentDate.month;
      var year = currentDate.year;

      if (_hasAny(text, ['next month', 'agle mahine', 'agley mahine'])) {
        month += 1;
        if (month > 12) {
          month = 1;
          year += 1;
        }
      } else if (!_hasAny(text, ['this month', 'iss mahine', 'is mahine']) &&
          day != null &&
          day < currentDate.day) {
        month += 1;
        if (month > 12) {
          month = 1;
          year += 1;
        }
      }

      return _safeDate(year, month, day);
    }

    return null;
  }

  static String? _parseTime(String input) {
    final text = _canonical(input);

    final colonMatch = RegExp(
      r'\b(\d{1,2})[:.](\d{2})\s*(am|pm|a\.m\.|p\.m\.)?\b',
    ).firstMatch(text);
    if (colonMatch != null) {
      final hour = int.tryParse(colonMatch.group(1)!);
      final minute = int.tryParse(colonMatch.group(2)!);
      return _formatTime(hour, minute, colonMatch.group(3), text);
    }

    final amPmMatch = RegExp(
      r'\b(\d{1,2})\s*(am|pm|a\.m\.|p\.m\.)\b',
    ).firstMatch(text);
    if (amPmMatch != null) {
      final hour = int.tryParse(amPmMatch.group(1)!);
      return _formatTime(hour, 0, amPmMatch.group(2), text);
    }

    final bajeMatch = RegExp(
      r'\b([a-z]+|\d{1,2})\s*(?:baje|बजे|o clock)\b',
    ).firstMatch(text);
    if (bajeMatch != null) {
      final hour = _numberValue(bajeMatch.group(1)!);
      return _formatTime(hour, 0, null, text);
    }

    return null;
  }

  static String? _parseRecurringPattern(String input) {
    final text = _canonical(input);
    if (_hasAny(text, ['daily', 'every day', 'har din', 'roz', 'roj'])) {
      return 'Daily';
    }
    if (_hasAny(text, ['weekly', 'every week', 'har hafte', 'har hafta'])) {
      return 'Weekly';
    }
    if (_hasAny(text, ['monthly', 'every month', 'har mahine', 'har mahina'])) {
      return 'Monthly';
    }
    if (_hasAny(text, ['yearly', 'annually', 'every year', 'har saal'])) {
      return 'Yearly';
    }
    return null;
  }

  static String? _formatTime(
    int? hour,
    int? minute,
    String? period,
    String context,
  ) {
    if (hour == null || minute == null || minute < 0 || minute > 59) {
      return null;
    }

    var adjustedHour = hour;
    final normalizedPeriod = period?.replaceAll('.', '');
    if (normalizedPeriod == 'pm' && adjustedHour < 12) {
      adjustedHour += 12;
    } else if (normalizedPeriod == 'am' && adjustedHour == 12) {
      adjustedHour = 0;
    } else if (normalizedPeriod == null) {
      if (_hasAny(context, ['shaam', 'evening', 'raat', 'night']) &&
          adjustedHour < 12) {
        adjustedHour += 12;
      } else if (_hasAny(context, ['dopahar', 'afternoon']) &&
          adjustedHour >= 1 &&
          adjustedHour <= 5) {
        adjustedHour += 12;
      } else if (_hasAny(context, ['subah', 'morning', 'savere']) &&
          adjustedHour == 12) {
        adjustedHour = 0;
      }
    }

    if (adjustedHour < 0 || adjustedHour > 23) {
      return null;
    }

    return '${adjustedHour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';
  }

  static int? _numberValue(String token) {
    return int.tryParse(token) ?? _numberWords[token];
  }

  static double _confidenceFor(
    String input,
    String category,
    DateTime? dueDate,
    String? dueTime,
    String? recurringPattern,
  ) {
    var confidence = 0.72;
    if (category != 'Personal') {
      confidence += 0.1;
    }
    if (dueDate != null) {
      confidence += 0.07;
    }
    if (dueTime != null) {
      confidence += 0.04;
    }
    if (recurringPattern != null) {
      confidence += 0.03;
    }
    if (_hasAny(_canonical(input), ['bill', 'doctor', 'meeting', 'buy'])) {
      confidence += 0.05;
    }
    return confidence.clamp(0.35, 0.98);
  }

  static DateTime? _safeDate(int year, int month, int? day) {
    if (day == null || month < 1 || month > 12 || day < 1 || day > 31) {
      return null;
    }
    final date = DateTime(year, month, day);
    if (date.year != year || date.month != month || date.day != day) {
      return null;
    }
    return _dateOnly(date);
  }

  static DateTime _dateOnly(DateTime date) {
    return DateTime(date.year, date.month, date.day);
  }

  static String _isoDate(DateTime date) {
    return '${date.year.toString().padLeft(4, '0')}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
  }

  static String _canonical(String input) {
    return input
        .toLowerCase()
        .replaceAll(RegExp(r'[,\.;!?]+'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static String _removeTaskNoise(String text) {
    return text
        .replaceAll(
          RegExp(
            r'\b(mujhe|mereko|mujko|please|pls|i|need|to|have|has|hai|hain|karna|krna|jana|jaana|ke|paas|ko|par|on|at|baje|subah|shaam|raat|dopahar|morning|evening|night|afternoon|kal|aaj|tomorrow|today|iss|is|mahine|tarikh|tareekh|date)\b',
            caseSensitive: false,
          ),
          ' ',
        )
        .replaceAll(RegExp(r'\b\d{1,2}(:\d{2})?\b'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static String _sentenceCase(String input) {
    final text = input.trim();
    if (text.isEmpty) {
      return '';
    }
    return text[0].toUpperCase() + text.substring(1);
  }

  static bool _hasAny(String text, List<String> needles) {
    return needles.any((needle) => _containsToken(text, needle));
  }

  static bool _containsToken(String text, String needle) {
    if (needle.contains(' ') || RegExp(r'[^\x00-\x7F]').hasMatch(needle)) {
      return text.contains(needle);
    }
    return RegExp('\\b${RegExp.escape(needle)}\\b').hasMatch(text);
  }

  static const Map<String, int> _weekdayAliases = {
    'monday': DateTime.monday,
    'mon': DateTime.monday,
    'somwar': DateTime.monday,
    'somvaar': DateTime.monday,
    'tuesday': DateTime.tuesday,
    'tue': DateTime.tuesday,
    'mangalwar': DateTime.tuesday,
    'mangalvaar': DateTime.tuesday,
    'wednesday': DateTime.wednesday,
    'wed': DateTime.wednesday,
    'budhwar': DateTime.wednesday,
    'budhvaar': DateTime.wednesday,
    'thursday': DateTime.thursday,
    'thu': DateTime.thursday,
    'guruwar': DateTime.thursday,
    'guruvaar': DateTime.thursday,
    'friday': DateTime.friday,
    'fri': DateTime.friday,
    'shukrawar': DateTime.friday,
    'shukravar': DateTime.friday,
    'saturday': DateTime.saturday,
    'sat': DateTime.saturday,
    'shanivar': DateTime.saturday,
    'sunday': DateTime.sunday,
    'sun': DateTime.sunday,
    'ravivar': DateTime.sunday,
  };

  static const Map<String, int> _months = {
    'january': 1,
    'jan': 1,
    'february': 2,
    'feb': 2,
    'march': 3,
    'mar': 3,
    'april': 4,
    'apr': 4,
    'may': 5,
    'june': 6,
    'jun': 6,
    'july': 7,
    'jul': 7,
    'august': 8,
    'aug': 8,
    'september': 9,
    'sep': 9,
    'sept': 9,
    'october': 10,
    'oct': 10,
    'november': 11,
    'nov': 11,
    'december': 12,
    'dec': 12,
  };

  static const Map<String, int> _numberWords = {
    'one': 1,
    'two': 2,
    'three': 3,
    'four': 4,
    'five': 5,
    'six': 6,
    'seven': 7,
    'eight': 8,
    'nine': 9,
    'ten': 10,
    'eleven': 11,
    'twelve': 12,
    'ek': 1,
    'do': 2,
    'teen': 3,
    'char': 4,
    'chaar': 4,
    'paanch': 5,
    'panch': 5,
    'che': 6,
    'chhe': 6,
    'saat': 7,
    'aath': 8,
    'nau': 9,
    'das': 10,
    'gyarah': 11,
    'barah': 12,
  };
}
