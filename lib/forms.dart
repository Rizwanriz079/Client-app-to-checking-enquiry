part of 'main.dart';

Widget spinner() => const SizedBox.square(
  dimension: 20,
  child: CircularProgressIndicator(strokeWidth: 2),
);
Widget section(BuildContext c, IconData icon, String title) => Padding(
  padding: const EdgeInsets.only(top: 8, bottom: 14),
  child: Row(
    children: [
      Icon(icon, color: lookOf(c).main, size: 22),
      const SizedBox(width: 10),
      Expanded(
        child: Text(
          title,
          style: Theme.of(
            c,
          ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
        ),
      ),
    ],
  ),
);
Widget box(BuildContext c, List<Widget> children, {double pad = 16}) => Padding(
  padding: const EdgeInsets.only(bottom: 16),
  child: Material(
    color: Theme.of(c).colorScheme.surface,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
      side: BorderSide(color: Theme.of(c).colorScheme.outlineVariant),
    ),
    clipBehavior: Clip.antiAlias,
    child: Padding(
      padding: EdgeInsets.all(pad),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    ),
  ),
);

class ConfirmEmail implements Exception {
  final bool limited;
  ConfirmEmail({this.limited = false});
  @override
  String toString() => 'Email verification required';
}

Future<bool> verifyMail(
  BuildContext context,
  CloudTeam team,
  String email,
  bool recovery, {
  bool limited = false,
}) async {
  String token = '', password = '', error = '';
  bool waiting = false, verified = false;
  return await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => StatefulBuilder(
          builder: (c, update) => PopScope(
            canPop: !waiting,
            child: AlertDialog(
              title: Text(recovery ? 'Reset password' : 'Verify email'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (!verified) Text('Enter the latest code for $email.'),
                    if (limited)
                      const Text(
                        'Email limit reached. Use a recent code or wait before resending.',
                      ),
                    if (!verified)
                      Padding(
                        padding: const EdgeInsets.only(top: 16),
                        child: TextField(
                          inputFormatters:[FilteringTextInputFormatter.digitsOnly],
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Email code',
                          ),
                          onChanged: (v) => update(() => token = v.trim()),
                        ),
                      ),
                    if (recovery)
                      Padding(
                        padding: const EdgeInsets.only(top: 16),
                        child: TextField(
                          obscureText: true,
                          decoration: const InputDecoration(
                            labelText: 'New password',
                            helperText: 'At least 12 characters',
                          ),
                          onChanged: (v) => password = v,
                        ),
                      ),
                    if (error.isNotEmpty)
                      Text(error, style: const TextStyle(color: Colors.red)),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: waiting ? null : () => Navigator.pop(c, false),
                  child: const Text('Close'),
                ),
                if (!recovery)
                  TextButton(
                    onPressed: waiting
                        ? null
                        : () async {
                            update(() => waiting = true);
                            try {
                              await team.db.auth.resend(
                                type: sb.OtpType.signup,
                                email: email,
                                emailRedirectTo: emailReturn,
                              );
                              error = '';
                            } catch (e) {
                              error = 'Unable to resend. Wait and try again.';
                            }
                            if (c.mounted) update(() => waiting = false);
                          },
                    child: const Text('Resend'),
                  ),
                FilledButton(
                  onPressed: waiting || (!verified && !validMailCode(token))
                      ? null
                      : () async {
                          update(() => waiting = true);
                          try {
                            if (recovery && password.length < 12) {
                              throw Exception('Use at least 12 characters.');
                            }
                            if (!verified) {
                              final r = await team.db.auth.verifyOTP(
                                email: email,
                                token: token,
                                type: recovery
                                    ? sb.OtpType.recovery
                                    : sb.OtpType.email,
                              );
                              if (r.session == null) {
                                throw Exception('Check your code.');
                              }
                              verified = true;
                            }
                            if (recovery) {
                              await team.db.auth.updateUser(
                                sb.UserAttributes(password: password),
                              );
                              await team.stop();
                            }
                            if (c.mounted) {
                              Navigator.pop(c, true);
                            }
                          } catch (e) {
                            if (c.mounted) {
                              update(() {
                                error =
                                    verified ||
                                        (recovery && password.length < 12)
                                    ? 'Choose a different password with at least 12 characters.'
                                    : 'Check your code. It may have expired.';
                                waiting = false;
                              });
                            }
                          }
                        },
                  child: waiting
                      ? spinner()
                      : Text(recovery ? 'Update password' : 'Verify'),
                ),
              ],
            ),
          ),
        ),
      ) ??
      false;
}

const productKeys = [
  'name',
  'category',
  'colour',
  'rate',
  'labour',
  'size',
  'coverage',
];

class ProductPage extends StatefulWidget {
  final CloudTeam team;
  final Data? item;
  const ProductPage({super.key, required this.team, this.item});
  @override
  State<ProductPage> createState() => _ProductPageState();
}

List<String> productPhotos(Data? p) => <String>{
  if (p?['photo'] is String) p!['photo'] as String,
  ...((p?['photos'] as List?) ?? []).whereType<String>(),
}.where((v)=>v.isNotEmpty).toList();

class Gallery extends StatefulWidget {
  final List<String> paths;
  final CloudTeam team;
  final ValueChanged<String>? remove;
  const Gallery(this.paths,this.team,{this.remove,super.key});
  @override
  State<Gallery> createState()=>_GalleryState();
}
class _GalleryState extends State<Gallery> {
  final links=<String,Future<String>>{};
  @override
  Widget build(BuildContext context)=>SizedBox(height:170,child:ListView.separated(
    scrollDirection:Axis.horizontal,itemCount:widget.paths.length,
    separatorBuilder:(_,__)=>const SizedBox(width:8),
    itemBuilder:(_,i){
      final path=widget.paths[i];
      return SizedBox(width:220,child:Stack(fit:StackFit.expand,children:[
        ClipRRect(borderRadius:BorderRadius.circular(12),child:FutureBuilder<String>(
          key:ValueKey(path),future:links.putIfAbsent(path,()=>widget.team.mediaLink(path)),
          builder:(_,s)=>s.hasData?Image.network(s.data!,fit:BoxFit.contain,
            errorBuilder:(_,__,___)=>const Icon(Icons.broken_image)):
            s.hasError?const Icon(Icons.broken_image):const Center(child:CircularProgressIndicator()))),
        Positioned(left:6,bottom:6,child:Chip(label:Text(i==0?'Cover':'Photo ${i+1}'))),
        if(widget.remove!=null) Positioned(right:4,top:4,child:IconButton.filled(
          tooltip:'Remove photo',icon:const Icon(Icons.close),onPressed:()=>widget.remove!(path))),
      ]));
    }));
}
class _ProductPageState extends State<ProductPage> {
  late final inputs = {
    for (final k in productKeys)
      k: TextEditingController(text: widget.item?[k]?.toString() ?? ''),
  };
  late final photos = productPhotos(widget.item);
  String error = '';
  bool saving = false, uploading = false;
  @override
  void dispose() {
    for (final c in inputs.values) {
      c.dispose();
    }
    super.dispose();
  }

  double number(String k) =>
      double.tryParse(inputs[k]!.text.trim()) ?? double.nan;
  Future<void> save() async {
    if (saving || uploading || !widget.team.manageProducts) return;
    setState(() {
      saving = true;
      error = '';
    });
    try {
      final data = {for (final k in productKeys) k: inputs[k]!.text.trim()};
      if (data.values.contains('')) {
        throw Exception('Fill in all product details.');
      }
      for (final k in productKeys.skip(3)) {
        if (!validDecimal(data[k]!,digits:k=='size'||k=='coverage'?6:10)||(k!='labour' && number(k)<=0)) {
          throw Exception('Check the $k value.');
        }
      }
      if (number('coverage') > number('size')) {
        throw Exception('Coverage cannot exceed the sheet size.');
      }
      await widget.team.call('product', {
        ...data,
        'photo': photos.firstOrNull, 'photos': photos,
        'id': widget.item?['id'],
      });
      if (mounted) {
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          error = e.toString().replaceFirst('Exception: ', '');
          saving = false;
        });
      }
    }
  }

  Widget field(String key, String label, {String? unit}) => Padding(
    padding: const EdgeInsets.only(top: 14),
    child: TextField(
      controller: inputs[key],
      decoration: InputDecoration(labelText: label, suffixText: unit),
      inputFormatters:unit==null?null:decimalInputs,
      keyboardType: unit == null
          ? TextInputType.text
          : const TextInputType.numberWithOptions(decimal: true),
      textInputAction: TextInputAction.next,
      onChanged: (_) => setState(() {}),
    ),
  );
  @override
  Widget build(BuildContext context) {
    final total = number('size') * number('rate');
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.item?['id'] == null ? 'Add product' : 'Edit product',
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                box(context, [
                  section(context, Icons.roofing, 'Roofing product'),
                  if(photos.isNotEmpty) Gallery(photos,widget.team,
                    remove:saving||uploading?null:(path)=>setState(()=>photos.remove(path))),
                  const SizedBox(height:10),
                  OutlinedButton.icon(
                    onPressed: saving || uploading || photos.length>=10
                        ? null
                        : () async {
                            setState(() => uploading = true);
                            try {
                              final added=await widget.team.upload('catalogue');
                              if(added!=null) photos.add(added);
                              error='';
                            } catch (e) {
                              error = e.toString();
                            }
                            if (mounted) {
                              setState(() => uploading = false);
                            }
                          },
                    icon: uploading
                        ? spinner()
                        : const Icon(Icons.add_a_photo_outlined),
                    label: Text(photos.isEmpty ? 'Add photo' : 'Add another photo · ${photos.length}/10'),
                  ),
                  const SizedBox(height:12),
                  field('name', 'Product name'),
                  field('category', 'Roof category'),
                  field('colour', 'Colour'),
                ]),
                box(context, [
                  section(context, Icons.currency_rupee, 'Pricing'),
                  field('rate', 'Sheet rate', unit: '₹ / sq ft'),
                  field('labour', 'Installation', unit: '₹ / sq ft'),
                ]),
                box(context, [
                  section(context, Icons.straighten, 'Sheet dimensions'),
                  field('size', 'Sheet size', unit: 'sq ft'),
                  field('coverage', 'Usable coverage', unit: 'sq ft'),
                  if (total.isFinite && total > 0)
                    Padding(
                      padding: const EdgeInsets.only(top: 16),
                      child: Text(
                        'Material per sheet   ${rupees(total)}',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                ]),
                if (error.isNotEmpty)
                  Text(error, style: const TextStyle(color: Colors.red)),
                FilledButton(
                  onPressed: saving || uploading ? null : save,
                  child: saving ? spinner() : const Text('Save product'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

List<Data> parseCatalogue(String input) {
  final rows = <Data>[];
  Data current = {};
  void flush() {
    if (current.containsKey('name') && current.length > 1) {
      rows.add(current);
    }
    current = {};
  }

  for (final line in const LineSplitter().convert(input)) {
    final parts = line.split(RegExp(r'[|\t]')).map((v) => v.trim()).toList();
    if (parts.length == 7 && parts.first.isNotEmpty) {
      for (var i = 3; i < 7; i++) {
        parts[i] = parts[i]
            .replaceAll(',', '')
            .replaceFirst(
              RegExp(r'^(?:₹|INR|Rs\.?)\s*', caseSensitive: false),
              '',
            )
            .replaceFirst(
              RegExp(
                r'\s*(?:/\s*|per\s+)?sq\.?\s*ft\.?$',
                caseSensitive: false,
              ),
              '',
            )
            .trim();
      }
      if (double.tryParse(parts[3]) == null) continue;
      flush();
      rows.add(Data.fromIterables(productKeys, parts));
      continue;
    }
    final i = line.indexOf(':');
    if (i < 1) continue;
    var label = line.substring(0, i).trim().toLowerCase();
    label =
        const {
          'product': 'name',
          'product name': 'name',
          'color': 'colour',
          'sheet size': 'size',
          'sheet rate': 'rate',
          'roof category': 'category',
          'labour rate': 'labour',
          'price per sq ft': 'rate',
          'effective coverage': 'coverage',
          'labor': 'labour',
        }[label] ??
        label;
    if (!productKeys.contains(label)) continue;
    if (label == 'name' && current.containsKey('name')) {
      flush();
    }
    final v = line.substring(i + 1).trim();
    current[label] = productKeys.skip(3).contains(label)
        ? RegExp(
                r'\d+(?:\.\d+)?',
              ).firstMatch(v.replaceAll(',', ''))?.group(0) ??
              ''
        : v;
  }
  flush();
  return rows;
}

extension _Import on _AccountsState {
  Future<void> importCatalogue(CloudTeam t) => run(() async {
    final file = await pickCatalogue();
    if (file == null || !mounted) return;
    var rows = parseCatalogue(file.$3);
    if (rows.isEmpty) {
      if (await showDialog<bool>(
            context: context,
            builder: (c) => AlertDialog(
              title: const Text('Scan catalogue?'),
              content: const Text(
                'Send this file to the company’s cloud extraction service for text recognition. Review each product before saving.',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(c, false),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(c, true),
                  child: const Text('Scan'),
                ),
              ],
            ),
          ) !=
          true) {
        return;
      }
      try {
        final result = await t.db.functions.invoke(
          'catalogue-extract',
          body: {'mime': file.$1, 'file': base64Encode(file.$2)},
        );
        rows = List<Data>.from(result.data['products']);
      } catch (_) {
        throw Exception(
          'Cloud scanning unavailable. Add the product manually or try a text PDF.',
        );
      }
    }
    if (rows.isEmpty) {
      throw Exception('No products detected. Try a clearer file.');
    }
    for (final row in rows) {
      if (!mounted ||
          !await product(t, {for (final k in productKeys) k: row[k]})) {
        break;
      }
    }
  });
}

bool validMailCode(String value) => RegExp(r'^[0-9]{6,10}$').hasMatch(value);

Future<bool> changeTemporary(
  BuildContext context,
  CloudTeam client,
  String temporary,
) async {
  String first = '', second = '', error = '';
  bool saving = false;
  return await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (_) => StatefulBuilder(
          builder: (ctx, refresh) => PopScope(
            canPop: !saving,
            child: AlertDialog(
              title: const Text('Set your password'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'Replace your temporary password to open your workspace.',
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      obscureText: true,
                      enabled: !saving,
                      decoration: const InputDecoration(
                        labelText: 'New password',
                        helperText: '12 or more characters',
                      ),
                      onChanged: (v) => first = v,
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      obscureText: true,
                      enabled: !saving,
                      decoration: const InputDecoration(
                        labelText: 'Confirm new password',
                      ),
                      onChanged: (v) => second = v,
                    ),
                    if (error.isNotEmpty)
                      Text(error, style: const TextStyle(color: Colors.red)),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: saving ? null : () => Navigator.pop(ctx, false),
                  child: const Text('Sign out'),
                ),
                FilledButton(
                  onPressed: saving
                      ? null
                      : () async {
                          if (first != second ||
                              first == temporary ||
                              first.length < 12 ||
                              first.trim().isEmpty) {
                            refresh(
                              () => error = first != second
                                  ? 'Passwords do not match.'
                                  : 'Choose a different password with at least 12 characters.',
                            );
                            return;
                          }
                          refresh(() => saving = true);
                          try {
                            await client.db.auth.updateUser(
                              sb.UserAttributes(password: first),
                            );
                            if (ctx.mounted) Navigator.pop(ctx, true);
                          } catch (_) {
                            if (ctx.mounted)
                              refresh(() {
                                saving = false;
                                error =
                                    'Could not change password. Check your connection and password policy.';
                              });
                          }
                        },
                  child: saving ? spinner() : const Text('Save password'),
                ),
              ],
            ),
          ),
        ),
      ) ??
      false;
}


