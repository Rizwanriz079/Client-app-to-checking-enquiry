part of 'main.dart';

class CloudTeam extends Team {
  final sb.SupabaseClient db;
  CloudTeam(super.url, String key) : db = sb.SupabaseClient(url, key);
  bool get voice => state['profile']['voice'] == true && can('voice');
  bool get quality => state['profile']['quality'] == true;
  bool get billing => state['profile']['payments'] == true && can('finance');
  bool get manageProducts =>
      admin || (state['role'] == 'Manager' && can('catalogue'));
  sb.RealtimeChannel? feed;
  @override
  Future<Data> call(String path, [Data? body]) async {
    if (path == 'logout') {
      await stop();
      return {};
    }
    final data = {...?body}
      ..remove('password')
      ..remove('key')
      ..remove('url');
    return Data.from(
      await db.rpc('ridge_api', params: {'op': path, 'd': data}),
    );
  }

  Future<void> stop() async {
    await db.auth.signOut(scope: sb.SignOutScope.local);
  }

  Future<void> authenticate(String mode, Data data) async {
    final email = (data['login'] as String).trim(),
        password = data['password'] as String;
    if (mode != 'login' && password.length < 12) {
      throw Exception('Use at least 12 password characters');
    }
    if (mode == 'register' &&
        (data['company'].trim().isEmpty || data['name'].trim().isEmpty)) {
      throw Exception('Company and Super Admin name required');
    }
    if (mode == 'login') {
      await db.auth.signInWithPassword(email: email, password: password);
    } else {
      try {
        await db.auth.signInWithPassword(email: email, password: password);
      } on sb.AuthException catch (e) {
        if (e.code != 'invalid_credentials') {
          rethrow;
        }
        final response = await db.auth.signUp(email: email, password: password);
        if (response.session == null) {
          throw Exception(
            'Check your email for verification, then repeat this step. If already registered, check your password.',
          );
        }
      }
    }
    state = await call(
      mode == 'register' ? 'register' : 'join',
      mode == 'register' ? data : null,
    );
  }

  void subscribe(VoidCallback update, ValueChanged<bool> status) {
    feed = db
        .channel("ridge-${state['cid']}")
        .onPostgresChanges(
          event: sb.PostgresChangeEvent.update,
          schema: 'public',
          table: 'ridge_updates',
          filter: sb.PostgresChangeFilter(
            type: sb.PostgresChangeFilterType.eq,
            column: 'company_id',
            value: state['cid'],
          ),
          callback: (_) => update(),
        )
        .subscribe((s, err) {
          status(s == sb.RealtimeSubscribeStatus.subscribed);
        });
  }

  @override
  Future<void> save(Task t) async {
    await super.save(t);
    try {
      await load();
    } catch (_) {
      /* The committed revision is already in memory. */
    }
  }

  Future<String?> upload(String folder) async {
    final file = await pickMedia(folder == 'catalogue');
    if (file == null) return null;
    final ext = const {
      'image/jpeg': 'jpg',
      'image/webp': 'webp',
      'image/png': 'png',
      'video/mp4': 'mp4',
    }[file.$1];
    if (ext == null ||
        file.$2.length > 20971520 ||
        (ext == 'mp4' && folder == 'catalogue')) {
      throw Exception('Choose JPG, PNG, WebP or site MP4 up to 20 MB');
    }
    final path = "${state['cid']}/$folder/${receipt()}.$ext";
    await db.storage
        .from('ridge-private')
        .uploadBinary(
          path,
          file.$2,
          fileOptions: sb.FileOptions(contentType: file.$1),
        );
    return path;
  }

  Future<String> mediaLink(String path) =>
      db.storage.from('ridge-private').createSignedUrl(path, 300);
}

String receipt() {
  final rnd = Random.secure();
  String hex(int n) =>
      List.generate(n, (_) => rnd.nextInt(16).toRadixString(16)).join();
  return '${hex(8)}-${hex(4)}-4${hex(3)}-a${hex(3)}-${hex(12)}';
}

class Setup extends StatefulWidget {
  const Setup({super.key});
  @override
  State<Setup> createState() => _SetupState();
}

class _SetupState extends State<Setup> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      String first = 'register';
      try {
        final store = SharedPreferencesAsync();
        if (await store.getString('ridgeCloud') != null) {
          first = 'login';
        } else if ((await store.getString('tasks') ?? '[]') != '[]') {
          return;
        }
      } catch (_) {
        /* Startup also works without preferences. */
      }
      if (mounted && ModalRoute.of(context)?.isCurrent == true) {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => Accounts(start: first)),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 510),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.all(24),
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(22),
                child: Image.asset(
                  'assets/kerala.png',
                  height: 155,
                  fit: BoxFit.cover,
                ),
              ),
              const SizedBox(height: 26),
              const Text(
                'Ridge',
                style: TextStyle(fontSize: 33, fontWeight: FontWeight.bold),
              ),
              const Text('Roofing CRM · Company workspace'),
              const SizedBox(height: 24),
              for (final opt in [
                ('register', 'Register company'),
                ('login', 'Sign in'),
                ('join', 'Activate employee account'),
              ])
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: FilledButton.tonal(
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => Accounts(start: opt.$1),
                      ),
                    ),
                    child: Text(opt.$2),
                  ),
                ),
              TextButton(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => Agenda(preview: sampleLeads(), demo: true),
                  ),
                ),
                child: const Text('Try demo data'),
              ),
              TextButton(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const Agenda()),
                ),
                child: const Text('Local records · this device only'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
