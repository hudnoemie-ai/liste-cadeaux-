import 'package:flutter/material.dart';
import '../supa.dart';
import 'my_lists_tab.dart';
import 'family_tab.dart';
import 'groups_tab.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final tabs = <Widget>[
      const MyListsTab(),
      const FamilyTab(),
      const GroupsTab(),
    ];
    const titles = ['Mes listes', 'Ma famille', 'Groupes'];
    return Scaffold(
      appBar: AppBar(
        title: Text(titles[_index]),
        actions: [
          IconButton(
            tooltip: 'Me déconnecter',
            icon: const Icon(Icons.logout),
            onPressed: () => supa.auth.signOut(),
          ),
        ],
      ),
      // Les onglets sont reconstruits à chaque passage : les données sont toujours à jour.
      body: tabs[_index],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.card_giftcard), label: 'Mes listes'),
          NavigationDestination(icon: Icon(Icons.favorite_border), label: 'Famille'),
          NavigationDestination(icon: Icon(Icons.groups_outlined), label: 'Groupes'),
        ],
      ),
    );
  }
}
