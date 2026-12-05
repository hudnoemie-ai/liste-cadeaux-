import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import '../supa.dart';
import '../tiers.dart';
import '../theme.dart';
import '../link_info.dart';
import '../list_editor.dart';

class ListScreen extends StatefulWidget {
  final Map<String, dynamic> list;
  final bool isOwner;
  const ListScreen({super.key, required this.list, required this.isOwner});

  @override
  State<ListScreen> createState() => _ListScreenState();
}

class _ListScreenState extends State<ListScreen> {
  final String _me = supa.auth.currentUser!.id;
  bool _onlyFav = false;

  late final Stream<List<Map<String, dynamic>>> _items =
      supa.from('items').stream(primaryKey: ['id']).eq('list_id', widget.list['id']);
  late final Stream<List<Map<String, dynamic>>> _res =
      supa.from('reservations').stream(primaryKey: ['item_id']);

  void _snack(String m) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  Future<void> _open(String url) async {
    final u = url.startsWith('http') ? url : 'https://$url';
    final ok = await launchUrl(Uri.parse(u), mode: LaunchMode.externalApplication);
    if (!ok) _snack('Impossible d\'ouvrir ce lien.');
  }

  Future<void> _toggleFav(Map<String, dynamic> item) async {
    await supa.from('items').update({'favorite': item['favorite'] != true}).eq('id', item['id']);
  }

  Future<void> _reserve(Map<String, dynamic> item) async {
    try {
      await supa.from('reservations').insert({'item_id': item['id'], 'user_id': _me});
    } on PostgrestException {
      _snack('Quelqu\'un vient de le réserver juste avant toi.');
    }
  }

  Future<void> _unreserve(Map<String, dynamic> item) async {
    await supa.from('reservations').delete().eq('item_id', item['id']).eq('user_id', _me);
  }

  Future<void> _deleteItem(Map<String, dynamic> item) async {
    final ok = await _confirm('Supprimer ce cadeau ?');
    if (ok) await supa.from('items').delete().eq('id', item['id']);
  }

  Future<bool> _confirm(String q) async {
    final r = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(q),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Supprimer')),
        ],
      ),
    );
    return r == true;
  }

  Future<void> _deleteList() async {
    final ok = await _confirm('Supprimer toute la liste ?');
    if (!ok) return;
    await supa.from('lists').delete().eq('id', widget.list['id']);
    if (mounted) Navigator.pop(context);
  }

  Future<void> _editSharing() async {
    final changed = await showListEditor(context, existing: widget.list);
    if (changed == true && mounted) Navigator.pop(context);
  }

  Future<void> _itemSheet({Map<String, dynamic>? item}) async {
    final urlC = TextEditingController(text: item?['url'] ?? '');
    final titleC = TextEditingController(text: item?['title'] ?? '');
    final priceC = TextEditingController(
      text: item?['price'] == null ? '' : '${item!['price']}',
    );
    String? image = item?['image_url'];
    bool loading = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) {
          Future<void> fetch() async {
            if (urlC.text.trim().isEmpty) return;
            setS(() => loading = true);
            try {
              final info = await fetchLinkInfo(urlC.text);
              if (titleC.text.trim().isEmpty && info.title != null) {
                titleC.text = info.title!;
              }
              image = info.image;
              if (info.image == null) _snack('Pas d\'image trouvée sur ce site, tu peux quand même enregistrer.');
            } catch (_) {
              _snack('Impossible de lire ce lien. Tu peux saisir le nom à la main.');
            }
            setS(() => loading = false);
          }

          Future<void> save() async {
            final t = titleC.text.trim();
            if (t.isEmpty) {
              _snack('Donne un nom au cadeau.');
              return;
            }
            final data = <String, dynamic>{
              'title': t,
              'url': urlC.text.trim().isEmpty ? null : urlC.text.trim(),
              'image_url': image,
              'price': parsePrice(priceC.text.trim().isEmpty ? null : priceC.text),
            };
            try {
              if (item == null) {
                await supa.from('items').insert({...data, 'list_id': widget.list['id']});
              } else {
                await supa.from('items').update(data).eq('id', item['id']);
              }
              if (ctx.mounted) Navigator.pop(ctx);
            } on PostgrestException catch (e) {
              _snack(e.message);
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
                    item == null ? 'Ajouter un cadeau' : 'Modifier le cadeau',
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: urlC,
                    keyboardType: TextInputType.url,
                    decoration: InputDecoration(
                      labelText: 'Lien du produit (colle-le ici)',
                      suffixIcon: loading
                          ? const Padding(
                              padding: EdgeInsets.all(12),
                              child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
                            )
                          : IconButton(
                              tooltip: 'Récupérer image et nom',
                              icon: const Icon(Icons.auto_fix_high),
                              onPressed: fetch,
                            ),
                    ),
                    onSubmitted: (_) => fetch(),
                  ),
                  if (image != null) ...[
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: SizedBox(
                        height: 140,
                        child: Image.network(
                          image!,
                          fit: BoxFit.contain,
                          errorBuilder: (_, __, ___) => const Center(child: Icon(Icons.broken_image_outlined)),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  TextField(
                    controller: titleC,
                    decoration: const InputDecoration(labelText: 'Nom du cadeau'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: priceC,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'Prix en € (optionnel)'),
                  ),
                  const SizedBox(height: 16),
                  FilledButton(onPressed: save, child: const Text('Enregistrer')),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _thumb(String? url) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: SizedBox(
        width: 72,
        height: 72,
        child: url == null
            ? Container(color: sageBg, child: const Icon(Icons.card_giftcard, color: sageDark))
            : Image.network(
                url,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) =>
                    Container(color: sageBg, child: const Icon(Icons.card_giftcard, color: sageDark)),
              ),
      ),
    );
  }

  Widget _card(Map<String, dynamic> item, Map<String, String> reserved) {
    final price = parsePrice(item['price']);
    final fav = item['favorite'] == true;
    final by = reserved[item['id']];
    Widget? action;
    if (!widget.isOwner) {
      if (by == null) {
        action = FilledButton.tonal(
          onPressed: () => _reserve(item),
          child: const Text('Je le prends 🎁'),
        );
      } else if (by == _me) {
        action = OutlinedButton(
          onPressed: () => _unreserve(item),
          child: const Text('Réservé par toi · annuler'),
        );
      } else {
        action = const Chip(label: Text('Déjà réservé'));
      }
    }
    return Card(
      color: Colors.white,
      elevation: 0,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: widget.isOwner ? () => _itemSheet(item: item) : null,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _thumb(item['image_url'] as String?),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item['title'] ?? '',
                      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
                    ),
                    if (price != null)
                      Text(fmtPrice(price), style: const TextStyle(color: sageDark, fontWeight: FontWeight.w700)),
                    Wrap(
                      spacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (item['url'] != null)
                          TextButton.icon(
                            style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(0, 36)),
                            onPressed: () => _open(item['url'] as String),
                            icon: const Icon(Icons.open_in_new, size: 16),
                            label: const Text('Voir le site'),
                          ),
                        if (action != null) action,
                      ],
                    ),
                  ],
                ),
              ),
              Column(
                children: [
                  IconButton(
                    tooltip: 'Favori',
                    icon: Icon(fav ? Icons.star : Icons.star_border, color: fav ? Colors.amber[700] : Colors.black38),
                    onPressed: widget.isOwner ? () => _toggleFav(item) : null,
                  ),
                  if (widget.isOwner)
                    IconButton(
                      tooltip: 'Supprimer',
                      icon: const Icon(Icons.delete_outline, color: Colors.black38),
                      onPressed: () => _deleteItem(item),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.list['title'] ?? ''),
        actions: [
          IconButton(
            tooltip: 'Favoris seulement',
            icon: Icon(_onlyFav ? Icons.star : Icons.star_border),
            onPressed: () => setState(() => _onlyFav = !_onlyFav),
          ),
          if (widget.isOwner)
            PopupMenuButton<String>(
              onSelected: (v) => v == 'share' ? _editSharing() : _deleteList(),
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'share', child: Text('Nom et partage')),
                PopupMenuItem(value: 'delete', child: Text('Supprimer la liste')),
              ],
            ),
        ],
      ),
      floatingActionButton: widget.isOwner
          ? FloatingActionButton.extended(
              onPressed: () => _itemSheet(),
              icon: const Icon(Icons.add),
              label: const Text('Ajouter'),
            )
          : null,
      body: StreamBuilder<List<Map<String, dynamic>>>(
        stream: _items,
        builder: (context, snap) {
          if (snap.hasError) return Center(child: Text('Erreur : ${snap.error}'));
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          return StreamBuilder<List<Map<String, dynamic>>>(
            stream: _res,
            builder: (context, resSnap) {
              final reserved = <String, String>{
                for (final r in resSnap.data ?? <Map<String, dynamic>>[])
                  r['item_id'] as String: r['user_id'] as String,
              };
              final items = snap.data!.where((i) => !_onlyFav || i['favorite'] == true).toList();
              if (items.isEmpty) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      _onlyFav
                          ? 'Aucun favori dans cette liste.'
                          : (widget.isOwner
                              ? 'Liste vide. Ajoute ton premier cadeau !'
                              : 'Cette liste est vide pour l\'instant.'),
                      textAlign: TextAlign.center,
                    ),
                  ),
                );
              }
              items.sort((a, b) {
                final pa = parsePrice(a['price']);
                final pb = parsePrice(b['price']);
                final ta = tierOf(pa).order;
                final tb = tierOf(pb).order;
                if (ta != tb) return ta.compareTo(tb);
                final fa = a['favorite'] == true ? 0 : 1;
                final fb = b['favorite'] == true ? 0 : 1;
                if (fa != fb) return fa.compareTo(fb);
                return (pa ?? 0).compareTo(pb ?? 0);
              });
              final children = <Widget>[];
              String? lastTier;
              for (final it in items) {
                final label = tierOf(parsePrice(it['price'])).label;
                if (label != lastTier) {
                  children.add(Padding(
                    padding: const EdgeInsets.fromLTRB(4, 14, 4, 4),
                    child: Text(
                      label,
                      style: const TextStyle(fontWeight: FontWeight.w700, color: sageDark),
                    ),
                  ));
                  lastTier = label;
                }
                children.add(_card(it, reserved));
              }
              return ListView(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 96),
                children: children,
              );
            },
          );
        },
      ),
    );
  }
}
