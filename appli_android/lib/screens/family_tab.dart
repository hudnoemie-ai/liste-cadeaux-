import 'package:flutter/material.dart';
import '../supa.dart';
import '../tiers.dart';
import '../theme.dart';
import 'list_screen.dart';

class FamilyTab extends StatefulWidget {
  const FamilyTab({super.key});

  @override
  State<FamilyTab> createState() => _FamilyTabState();
}

class _FamilyTabState extends State<FamilyTab> {
  final String _me = supa.auth.currentUser!.id;
  late final Future<List<Map<String, dynamic>>> _famsF = _loadFamilies();
  late final Future<Map<String, String>> _namesF = _loadNames();
  String? _famId;

  Future<List<Map<String, dynamic>>> _loadFamilies() async {
    final rows = await supa.from('family_members').select('families(id,name)').eq('user_id', _me);
    return [
      for (final r in rows)
        if (r['families'] != null) Map<String, dynamic>.from(r['families'] as Map),
    ];
  }

  Future<Map<String, String>> _loadNames() async {
    final rows = await supa.from('profiles').select('id,name');
    return {for (final r in rows) r['id'] as String: (r['name'] ?? '?') as String};
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _famsF,
      builder: (context, famSnap) {
        if (famSnap.hasError) return Center(child: Text('Erreur : ${famSnap.error}'));
        if (!famSnap.hasData) return const Center(child: CircularProgressIndicator());
        final fams = famSnap.data!;
        if (fams.isEmpty) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'Tu n\'es dans aucune famille.\nCrée-en une ou rejoins-en une avec un code dans l\'onglet Groupes.',
                textAlign: TextAlign.center,
              ),
            ),
          );
        }
        final fid = _famId ?? fams.first['id'] as String;
        return Column(
          children: [
            if (fams.length > 1)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                child: DropdownButtonFormField<String>(
                  value: fid,
                  decoration: const InputDecoration(labelText: 'Groupe'),
                  items: [
                    for (final f in fams)
                      DropdownMenuItem(value: f['id'] as String, child: Text(f['name'] as String)),
                  ],
                  onChanged: (v) => setState(() => _famId = v),
                ),
              ),
            Expanded(child: _lists(fid)),
          ],
        );
      },
    );
  }

  Widget _lists(String fid) {
    return FutureBuilder<Map<String, String>>(
      future: _namesF,
      builder: (context, nameSnap) {
        final names = nameSnap.data ?? {};
        return StreamBuilder<List<Map<String, dynamic>>>(
          key: ValueKey(fid),
          stream: supa.from('lists').stream(primaryKey: ['id']).eq('family_id', fid).order('created_at'),
          builder: (context, snap) {
            if (snap.hasError) return Center(child: Text('Erreur : ${snap.error}'));
            if (!snap.hasData) return const Center(child: CircularProgressIndicator());
            final others = snap.data!.where((l) => l['owner'] != _me).toList();
            if (others.isEmpty) {
              return const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(
                    'Personne n\'a encore partagé de liste avec toi dans ce groupe.',
                    textAlign: TextAlign.center,
                  ),
                ),
              );
            }
            final byOwner = <String, List<Map<String, dynamic>>>{};
            for (final l in others) {
              byOwner.putIfAbsent(l['owner'] as String, () => []).add(l);
            }
            return ListView(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
              children: [
                for (final e in byOwner.entries) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 12, 4, 4),
                    child: Text(
                      names[e.key] ?? 'Un proche',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                        color: sageDark,
                      ),
                    ),
                  ),
                  for (final l in e.value)
                    Card(
                      color: Colors.white,
                      elevation: 0,
                      child: ListTile(
                        leading: Icon(visIcon(l['visibility']), color: sageDark),
                        title: Text(l['title'] ?? ''),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => ListScreen(list: l, isOwner: false),
                          ),
                        ),
                      ),
                    ),
                ],
              ],
            );
          },
        );
      },
    );
  }
}
