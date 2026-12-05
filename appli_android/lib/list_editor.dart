import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'supa.dart';

/// Feuille de création / modification d'une liste (titre + qui peut la voir).
Future<bool?> showListEditor(BuildContext context, {Map<String, dynamic>? existing}) async {
  final me = supa.auth.currentUser!.id;

  final famRows = await supa.from('family_members').select('families(id,name)').eq('user_id', me);
  final families = <Map<String, dynamic>>[
    for (final r in famRows)
      if (r['families'] != null) Map<String, dynamic>.from(r['families'] as Map),
  ];

  final titleC = TextEditingController(text: existing?['title'] ?? '');
  String vis = existing?['visibility'] ?? 'private';
  String? famId = existing?['family_id'];
  if (famId == null && families.isNotEmpty) famId = families.first['id'] as String;
  final selected = <String>{};
  List<Map<String, dynamic>> members = [];

  Future<void> loadMembers(String fid) async {
    final rows = await supa.from('family_members').select('user_id, profiles(name)').eq('family_id', fid);
    members = [
      for (final r in rows)
        if (r['user_id'] != me)
          {
            'id': r['user_id'],
            'name': ((r['profiles'] as Map?)?['name'] ?? '?').toString(),
          },
    ];
  }

  if (famId != null) await loadMembers(famId);
  if (existing != null && vis == 'restricted') {
    final shares = await supa.from('list_shares').select('user_id').eq('list_id', existing['id']);
    for (final s in shares) {
      selected.add(s['user_id'] as String);
    }
  }

  if (!context.mounted) return null;
  bool saving = false;

  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setS) {
        void warn(String m) =>
            ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text(m)));

        Future<void> save() async {
          final t = titleC.text.trim();
          if (t.isEmpty) {
            warn('Donne un nom à ta liste.');
            return;
          }
          if (vis != 'private' && famId == null) {
            warn('Crée ou rejoins d\'abord un groupe (onglet Groupes).');
            return;
          }
          if (vis == 'restricted' && selected.isEmpty) {
            warn('Coche au moins une personne.');
            return;
          }
          setS(() => saving = true);
          try {
            final payload = {
              'title': t,
              'visibility': vis,
              'family_id': vis == 'private' ? null : famId,
            };
            String listId;
            if (existing == null) {
              final row = await supa.from('lists').insert(payload).select().single();
              listId = row['id'] as String;
            } else {
              await supa.from('lists').update(payload).eq('id', existing['id']);
              listId = existing['id'] as String;
            }
            await supa.from('list_shares').delete().eq('list_id', listId);
            if (vis == 'restricted') {
              await supa.from('list_shares').insert([
                for (final u in selected) {'list_id': listId, 'user_id': u},
              ]);
            }
            if (ctx.mounted) Navigator.pop(ctx, true);
          } on PostgrestException catch (e) {
            warn(e.message);
            setS(() => saving = false);
          }
        }

        return Padding(
          padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.of(ctx).viewInsets.bottom + 16),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  existing == null ? 'Nouvelle liste' : 'Modifier la liste',
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: titleC,
                  decoration: const InputDecoration(labelText: 'Nom (ex : Noël 2026)'),
                ),
                const SizedBox(height: 14),
                const Text('Qui peut la voir ?'),
                const SizedBox(height: 6),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'private', label: Text('Privée'), icon: Icon(Icons.lock_outline)),
                    ButtonSegment(value: 'family', label: Text('Groupe'), icon: Icon(Icons.groups_outlined)),
                    ButtonSegment(value: 'restricted', label: Text('Choisis'), icon: Icon(Icons.person_add_alt_1_outlined)),
                  ],
                  selected: {vis},
                  onSelectionChanged: (s) => setS(() => vis = s.first),
                ),
                if (vis != 'private') ...[
                  const SizedBox(height: 12),
                  if (families.isEmpty)
                    const Text('Tu n\'as pas encore de groupe : crée-en un dans l\'onglet Groupes.')
                  else
                    DropdownButtonFormField<String>(
                      value: famId,
                      decoration: const InputDecoration(labelText: 'Dans quel groupe ?'),
                      items: [
                        for (final f in families)
                          DropdownMenuItem(value: f['id'] as String, child: Text(f['name'] as String)),
                      ],
                      onChanged: (v) async {
                        if (v == null) return;
                        selected.clear();
                        await loadMembers(v);
                        setS(() => famId = v);
                      },
                    ),
                ],
                if (vis == 'restricted' && famId != null) ...[
                  const SizedBox(height: 8),
                  const Text('Visible uniquement par :'),
                  if (members.isEmpty) const Text('Personne d\'autre dans ce groupe pour l\'instant.'),
                  for (final m in members)
                    CheckboxListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(m['name'] as String),
                      value: selected.contains(m['id']),
                      onChanged: (v) => setS(() {
                        if (v == true) {
                          selected.add(m['id'] as String);
                        } else {
                          selected.remove(m['id']);
                        }
                      }),
                    ),
                ],
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: saving ? null : save,
                  child: const Text('Enregistrer'),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}
