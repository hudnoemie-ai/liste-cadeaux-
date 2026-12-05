import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../supa.dart';
import '../theme.dart';

class GroupsTab extends StatefulWidget {
  const GroupsTab({super.key});

  @override
  State<GroupsTab> createState() => _GroupsTabState();
}

class _GroupsTabState extends State<GroupsTab> {
  final String _me = supa.auth.currentUser!.id;
  late Future<List<Map<String, dynamic>>> _famsF = _load();

  Future<List<Map<String, dynamic>>> _load() async {
    final rows = await supa.from('family_members').select('families(id,name,code)').eq('user_id', _me);
    return [
      for (final r in rows)
        if (r['families'] != null) Map<String, dynamic>.from(r['families'] as Map),
    ];
  }

  void _refresh() => setState(() => _famsF = _load());

  void _snack(String m) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  Future<String?> _ask(String title, String label, {bool upper = false}) {
    final c = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: c,
          autofocus: true,
          textCapitalization: upper ? TextCapitalization.characters : TextCapitalization.sentences,
          decoration: InputDecoration(labelText: label),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annuler')),
          FilledButton(onPressed: () => Navigator.pop(ctx, c.text.trim()), child: const Text('Valider')),
        ],
      ),
    );
  }

  Future<void> _create() async {
    final name = await _ask('Nouvelle famille', 'Nom (ex : Famille Hudry)');
    if (name == null || name.isEmpty) return;
    try {
      await supa.rpc('create_family', params: {'fam_name': name});
      _refresh();
    } on PostgrestException catch (e) {
      _snack(e.message);
    }
  }

  Future<void> _join() async {
    final code = await _ask('Rejoindre un groupe', 'Code d\'invitation', upper: true);
    if (code == null || code.isEmpty) return;
    try {
      await supa.rpc('join_family', params: {'fam_code': code});
      _refresh();
    } on PostgrestException catch (e) {
      _snack(e.message);
    }
  }

  Future<void> _leave(String fid) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Quitter ce groupe ?'),
        content: const Text('Tu ne verras plus les listes de ses membres.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Quitter')),
        ],
      ),
    );
    if (ok != true) return;
    await supa.from('family_members').delete().eq('family_id', fid).eq('user_id', _me);
    _refresh();
  }

  Future<String> _members(String fid) async {
    final rows = await supa.from('family_members').select('profiles(name)').eq('family_id', fid);
    final names = [
      for (final r in rows) ((r['profiles'] as Map?)?['name'] ?? '?').toString(),
    ];
    return names.join(', ');
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: _create,
                icon: const Icon(Icons.add),
                label: const Text('Créer'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _join,
                icon: const Icon(Icons.vpn_key_outlined),
                label: const Text('Rejoindre'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        FutureBuilder<List<Map<String, dynamic>>>(
          future: _famsF,
          builder: (context, snap) {
            if (snap.hasError) return Text('Erreur : ${snap.error}');
            if (!snap.hasData) {
              return const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator()),
              );
            }
            if (snap.data!.isEmpty) {
              return const Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Crée un groupe (famille, amis...) puis donne son code à tes proches.',
                  textAlign: TextAlign.center,
                ),
              );
            }
            return Column(
              children: [
                for (final f in snap.data!)
                  Card(
                    color: Colors.white,
                    elevation: 0,
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  f['name'] as String,
                                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                                ),
                              ),
                              IconButton(
                                tooltip: 'Quitter',
                                icon: const Icon(Icons.exit_to_app),
                                onPressed: () => _leave(f['id'] as String),
                              ),
                            ],
                          ),
                          FutureBuilder<String>(
                            future: _members(f['id'] as String),
                            builder: (context, s) => Text(
                              s.data ?? '...',
                              style: const TextStyle(color: Colors.black54),
                            ),
                          ),
                          const SizedBox(height: 10),
                          InkWell(
                            onTap: () {
                              Clipboard.setData(ClipboardData(text: f['code'] as String));
                              _snack('Code copié : à envoyer à tes proches');
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              decoration: BoxDecoration(
                                color: sageBg,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.vpn_key_outlined, size: 18, color: sageDark),
                                  const SizedBox(width: 8),
                                  Text(
                                    'Code : ${f['code']}',
                                    style: const TextStyle(fontWeight: FontWeight.w700, letterSpacing: 1.5),
                                  ),
                                  const SizedBox(width: 8),
                                  const Icon(Icons.copy, size: 16, color: sageDark),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}
