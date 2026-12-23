part of 'main.dart';

class Mic extends StatelessWidget {
  final ValueChanged<String> onText;
  const Mic({super.key, required this.onText});
  @override
  Widget build(BuildContext context) => IconButton(
    icon: const Icon(Icons.mic_none, color: teal),
    tooltip: 'Dictate',
    onPressed: () async {
      final text = await showDialog<String>(
        context: context,
        builder: (_) => const Dictation(),
      );
      if (text != null && text.isNotEmpty) onText(text);
    },
  );
}

class Dictation extends StatefulWidget {
  const Dictation({super.key});
  @override
  State<Dictation> createState() => _DictationState();
}

class _DictationState extends State<Dictation> {
  final speech = SpeechToText(), text = TextEditingController();
  String status = 'Choose a language to speak';
  Future<void> listen(String language) async {
    try {
      await speech.stop();
      final ok = await speech.initialize();
      if (!ok) throw StateError('Permission');
      final locales = await speech.locales();
      final locale = locales
          .where((s) => s.localeId.toLowerCase().startsWith(language))
          .toList();
      if (locale.isEmpty) throw StateError('Language');
      if (mounted) setState(() => status = 'Listening…');
      await speech.listen(
        listenOptions: SpeechListenOptions(
          localeId: locale
              .firstWhere(
                (s) => s.localeId.toLowerCase().endsWith('in'),
                orElse: () => locale.first,
              )
              .localeId,
        ),
        onResult: (r) {
          if (mounted) {
            setState(() {
              text.text = r.recognizedWords;
              if (r.finalResult) status = 'Review your words';
            });
          }
        },
      );
    } catch (_) {
      if (mounted) {
        setState(
          () => status = 'Speech unavailable. Check permissions or type below.',
        );
      }
    }
  }

  @override
  void dispose() {
    speech.cancel();
    text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Voice input'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Wrap(
            children: [
              TextButton(
                onPressed: () => listen('en'),
                child: const Text('English'),
              ),
              TextButton(
                onPressed: () => listen('ml'),
                child: const Text('മലയാളം'),
              ),
            ],
          ),
          Text(status),
          TextField(controller: text, maxLines: 3, onTap: () => speech.stop()),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, text.text.trim()),
        child: const Text('Use text'),
      ),
    ],
  );
}
