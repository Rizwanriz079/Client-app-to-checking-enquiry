part of 'main.dart';

// Email verification uses an in-app code. The link only foregrounds the app.
const authReturn = 'ashcrestroofings://auth/return';
String? get emailReturn => kIsWeb ? null : authReturn;

// Never persist the password or an access token in preferences.
class VerificationStore extends sb.GotrueAsyncStorage {
  final _data = <String, String>{};
  @override
  Future<String?> getItem({required String key}) async => _data[key];
  @override
  Future<void> setItem({required String key, required String value}) async {
    _data[key] = value;
  }

  @override
  Future<void> removeItem({required String key}) async {
    _data.remove(key);
  }
}

class CloudTeam extends Team {
  String get templateKey => "ridge_roles_${state['cid']}";
  // Personal presets only. Authorization always comes from the employee row.
  @override
  Data get templates => admin
      ? Data.from(db.auth.currentUser?.userMetadata?[templateKey] ?? {})
      : {};
  @override
  Future<void> saveTemplates(Data value) async {
    if (!admin) throw Exception('Super Admin only');
    await db.auth.updateUser(sb.UserAttributes(data: {templateKey: value}));
  }

  final sb.SupabaseClient db;
  CloudTeam(super.url, String key)
    : db = sb.SupabaseClient(
        url,
        key,
        authOptions: sb.AuthClientOptions(
          pkceAsyncStorage: VerificationStore(),
        ),
      );
  bool get leadChat => allowLeadChat(config,admin,state['rights']);
  bool get voice => state['profile']['voice'] == true && can('voice');
  bool localQuotes = false;
  bool get quotes => state['profile']['quotations'] ?? localQuotes;
  String get flag => 'ridge.quotes.${state["cid"]}';
  Data localConfig = {};
  Data get config => Data.from(state['profile']['crm'] ?? localConfig);
  Future<void> storeConfig(Data c) async {
    localConfig = c;
    await SharedPreferencesAsync().setString('$flag.crm', jsonEncode(c));
  }

  Future<void> readFlag() async {
    localConfig = Data.from(
      jsonDecode(await SharedPreferencesAsync().getString('$flag.crm') ?? '{}'),
    );
    localQuotes = await SharedPreferencesAsync().getBool(flag) ?? false;
  }

  Future<void> saveFlag(bool v) async {
    localQuotes = v;
    await SharedPreferencesAsync().setBool(flag, v);
  }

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
    final data = (path == 'invite' || path == 'permissions')
        ? encodeStaff(body ?? {})
        : {...?body};
    data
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
    if (!validEmail(email)) throw Exception('Enter a valid login email.');
    if (mode == 'register' && password.length < 12) {
      throw Exception('Use at least 12 password characters');
    }
    if (mode == 'register' &&
        (data['company'].trim().isEmpty || data['name'].trim().isEmpty)) {
      throw Exception('Company and Super Admin name required');
    }
    {
      try {
        await db.auth.signInWithPassword(email: email, password: password);
      } on sb.AuthException catch (e) {
        if (e.code == 'email_not_confirmed') {
          try {
            await db.auth.resend(
              type: sb.OtpType.signup,
              email: email,
              emailRedirectTo: emailReturn,
            );
          } on sb.AuthException catch (send) {
            if (send.statusCode != '429') {
              throw Exception(
                'Could not send the code. Ask your administrator to check email delivery.',
              );
            }
            throw ConfirmEmail(limited: true);
          }
          throw ConfirmEmail();
        }
        if (mode != 'register' && e.code == 'invalid_credentials') {
          throw Exception(
            'Check your email and password or ask your administrator for access.',
          );
        }
        if (mode != 'register' ||
            e.code != 'invalid_credentials' ||
            password.length < 12) {
          rethrow;
        }
        final response = await db.auth.signUp(
          email: email,
          password: password,
          emailRedirectTo: emailReturn,
        );
        if (response.session == null) {
          throw ConfirmEmail();
        }
      }
    }
  }

  Future<void> provision(Data employee, String temporary) async {
    if (!canAddStaff) throw Exception('Employee creation is restricted.');
    if (temporary.trim().isEmpty ||
        temporary.length < 12 ||
        utf8.encode(temporary).length > 72) {
      throw Exception('Use at least 12 characters, up to 72 bytes.');
    }
    try {
      await db.functions.invoke(
        'add-employee',
        body: {...encodeStaff(employee), 'password': temporary},
      );
    } catch (_) {
      throw Exception(
        'Could not add employee. Check the email, password policy and server setup.',
      );
    }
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
  Future<void> save(Task t, {bool restoring = false}) async {
    await super.save(t, restoring: restoring);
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

const projectUrl = String.fromEnvironment(
  'SUPABASE_URL',
  defaultValue: 'https://snnczwraghdhwctuzcbd.supabase.co',
);
const projectKey = String.fromEnvironment(
  'SUPABASE_PUBLISHABLE_KEY',
  defaultValue: 'sb_publishable_XnEbWXsuIzNkmtCGk55rMQ_Vs80MaEt',
);

// Only an explicit true from the configured project can open registration.
Future<bool> companySetupOpen() async {
  final client = http.Client();
  try {
    final url = projectUrl.trim().replaceFirst(RegExp(r'/+$'), '');
    final response = await client
        .post(
          Uri.parse('$url/rest/v1/rpc/ashcrest_setup_open'),
          headers: {
            'apikey': projectKey.trim(),
            'Content-Type': 'application/json',
          },
          body: '{}',
        )
        .timeout(const Duration(seconds: 5));
    return response.statusCode == 200 && jsonDecode(response.body) == true;
  } finally {
    client.close();
  }
}

class Setup extends StatefulWidget {
  final Future<bool> Function() lookup;
  const Setup({super.key, this.lookup = companySetupOpen});
  @override
  State<Setup> createState() => _SetupState();
}

class _SetupState extends State<Setup> {
  late final Future<bool> open = widget.lookup();
  @override
  Widget build(BuildContext context) => FutureBuilder<bool>(
    future: open,
    builder: (c, r) => r.connectionState == ConnectionState.done
        ? Accounts(start: r.data == true ? 'register' : 'login')
        : const Scaffold(body: Center(child: CircularProgressIndicator())),
  );
}

void returnToLogin(BuildContext c) {
  Navigator.of(c).pushAndRemoveUntil(
    MaterialPageRoute(builder: (_) => const Accounts()),
    (_) => false,
  );
}


bool allowLeadChat(Data config,bool owner,List rights) =>
    config['leadChat'] != false && (owner || (rights.contains('view') && rights.contains('whatsapp')));
