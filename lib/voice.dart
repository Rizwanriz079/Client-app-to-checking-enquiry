part of 'main.dart';

class Mic extends StatelessWidget {
  final ValueChanged<String> onText;
  final CloudTeam? team;
  const Mic({super.key, required this.onText, this.team});
  Future<bool> allowed(BuildContext context) async {
    final t = team;
    if (t == null) return true;
    try {
      final state = await t.call('state');
      if (t.voice &&
          state['profile']['voice'] == true &&
          (state['role'] == 'Super Admin' ||
              readRights(state).contains('voice')))
        return true;
    } catch (_) {}
    if (context.mounted)
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Check your connection and voice permission.'),
        ),
      );
    return false;
  }

  @override
  Widget build(BuildContext context) => IconButton(
    icon: Icon(Icons.mic_none, color: lookOf(context).main, size: 21),
    tooltip: 'Dictate',
    onPressed: () async {
      if (!await allowed(context) || !context.mounted) return;
      final text = await showDialog<String>(
        context: context,
        builder: (_) => const Dictation(),
      );
      if (text != null &&
          text.isNotEmpty &&
          context.mounted &&
          await allowed(context) &&
          context.mounted)
        onText(text);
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
              TextButton(
                onPressed: () => listen('hi'),
                child: const Text('हिन्दी'),
              ),
              TextButton(
                onPressed: () => listen('ta'),
                child: const Text('தமிழ்'),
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

// Labelled dictation keeps amounts separate from phone numbers.
Map<String, String> spokenFields(String text) {
  for (final zero in [0x0966, 0x0d66, 0x0be6]) {
    for (var i = 0; i < 10; i++) {
      text = text.replaceAll(String.fromCharCode(zero + i), '$i');
    }
  }
  const labels = {
    'नाम': 'name',
    'பெயர்': 'name',
    'क्षेत्रफल': 'area',
    'பரப்பளவு': 'area',
    'फोन': 'phone',
    'தொலைபேசி': 'phone',
    'स्थान': 'site',
    'இடம்': 'site',
    'दर': 'rate',
    'விலை': 'rate',
    'मजदूरी': 'labour',
    'கூலி': 'labour',
    'नोट': 'note',
    'குறிப்பு': 'note',
    'fabrication': 'fabrication',
    'installation': 'labour',
    'फैब्रिकेशन': 'fabrication',
    'அளவு': 'size',
    'आकार': 'size',
    'न्यूनतम': 'min',
    'अधिकतम': 'max',
    'குறைந்தபட்சம்': 'min',
    'அதிகபட்சம்': 'max',
    'name': 'name',
    'പേര്': 'name',
    'phone': 'phone',
    'ഫോൺ': 'phone',
    'location': 'site',
    'സ്ഥലം': 'site',
    'project': 'project',
    'പ്രോജക്ട്': 'project',
    'area': 'area',
    'വിസ്തീർണം': 'area',
    'rate': 'rate',
    'നിരക്ക്': 'rate',
    'labour': 'labour',
    'labor': 'labour',
    'കൂലി': 'labour',
    'coverage': 'cover',
    'കവറേജ്': 'cover',
    'size': 'size',
    'വലിപ്പം': 'size',
    'minimum': 'min',
    'മിനിമം': 'min',
    'maximum': 'max',
    'മാക്സിമം': 'max',
    'note': 'note',
    'കുറിപ്പ്': 'note',
    'email': 'email',
    'department': 'department',
    'company': 'company',
  };
  final re = RegExp(
    "(?:^|[ ,;])(${labels.keys.join('|')}"
    r')\s*[:]?\s+',
    caseSensitive: false,
  );
  final matches = re.allMatches(text).toList();
  final result = <String, String>{};
  for (int i = 0; i < matches.length; i++) {
    final key = labels[matches[i][1]!.toLowerCase()]!;
    var val = text
        .substring(
          matches[i].end,
          i + 1 == matches.length ? text.length : matches[i + 1].start,
        )
        .trim()
        .replaceAll(RegExp(r'[,;.]+$'), '');
    if (key == 'phone') {
      val = val.replaceAll(RegExp(r'[^+0-9]'), '');
    }
    if ([
      'area',
      'labour',
      'rate',
      'size',
      'cover',
      'min',
      'max',
    ].contains(key)) {
      val =
          RegExp(r'\d+(?:\.\d+)?').firstMatch(val.replaceAll(',', ''))?[0] ??
          '';
    }
    if (val.isNotEmpty) result[key] = val;
  }
  return result;
}

void fillSpoken(String text, Map<String, TextEditingController> fields) {
  for (final e in spokenFields(text).entries) {
    if(e.key=='phone'){
      final local=localNumber(e.value);
      fields['phone']?.text=RegExp(r'^[0-9]{1,10}$').hasMatch(local)?local:'';
    }else{
      fields[e.key]?.text = e.value;
    }
  }
}

