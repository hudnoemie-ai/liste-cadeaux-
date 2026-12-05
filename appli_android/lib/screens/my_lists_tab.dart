import 'package:flutter/material.dart';
import '../supa.dart';
import '../tiers.dart';
import '../theme.dart';
import '../list_editor.dart';
import 'list_screen.dart';

class MyListsTab extends StatelessWidget {
  const MyListsTab({super.key});

  @override
  Widget build(BuildContext context) {
    final me = supa.auth.currentUser!.id;
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showListEditor(context),
        icon: const Icon(Icons.add),
        label: const Text('Nouvelle liste'),
      ),
      body: StreamBuilder<List<Map<String, dynamic>>>(
        stream: supa.from('lists').stream(primaryKey: ['id']).eq('owner', me).order('created_at'),
        builder: (context, snap) {
          if (snap.hasError) {
            return Center(child: Text('Erreur : ${snap.error}'));
          }
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final lists = snap.data!;
          if (lists.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Aucune liste pour l\'instant.\nCrée ta première liste avec le bouton ci-dessous.',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 96),
            children: [
              for (final l in lists)
                Card(
                  color: Colors.white,
                  elevation: 0,
                  child: ListTile(
                    leading: Icon(visIcon(l['visibility']), color: sageDark),
                    title: Text(l['title'] ?? ''),
                    subtitle: Text(visLabel(l['visibility'])),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => ListScreen(list: l, isOwner: true),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
