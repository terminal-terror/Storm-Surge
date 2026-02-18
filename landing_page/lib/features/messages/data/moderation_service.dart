class ModerationResult {
  final bool allowed;
  final String? reason;

  const ModerationResult({required this.allowed, this.reason});
}

class ModerationService {
  // Keep this list short to start; expand over time.
  // Use lowercase only.
  static const List<String> _blockedWords = [
    'fuck',
    'shit',
    'bitch',
    'asshole',
    // add more as needed
  ];

  // Phrases that are “harmful language” beyond profanity.
  static const List<String> _blockedPhrases = [
    'kill yourself',
    'go kill yourself',
    'i will kill you',
    'i’m going to kill you',
  ];

  ModerationResult check(String input) {
    final text = _normalize(input);

    // Phrase checks first
    for (final phrase in _blockedPhrases) {
      if (text.contains(phrase)) {
        return const ModerationResult(
          allowed: false,
          reason: 'That message includes harmful language. Please rephrase.',
        );
      }
    }

    // Word-boundary checks for profanity
    for (final w in _blockedWords) {
      final re = RegExp(r'\b' + RegExp.escape(w) + r'\b');
      if (re.hasMatch(text)) {
        return const ModerationResult(
          allowed: false,
          reason: 'Please avoid profanity and rephrase your message.',
        );
      }
    }

    return const ModerationResult(allowed: true);
  }

  String _normalize(String s) {
    // Lowercase + collapse whitespace.
    final lower = s.toLowerCase();
    final collapsed = lower.replaceAll(RegExp(r'\s+'), ' ').trim();

    // Optional: very light “leet” normalization (add more if you want)
    return collapsed
        .replaceAll('0', 'o')
        .replaceAll('1', 'i')
        .replaceAll('3', 'e')
        .replaceAll('4', 'a')
        .replaceAll('5', 's')
        .replaceAll('7', 't');
  }
}
