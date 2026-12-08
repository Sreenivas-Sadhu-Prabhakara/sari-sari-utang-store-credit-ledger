import 'package:flutter/material.dart';

import 'aging_tab.dart';
import 'app_scope.dart';
import 'customer_form.dart';
import 'customer_screen.dart';
import 'customers_tab.dart';
import 'reminders_tab.dart';
import 'settings_tab.dart';

/// The four things the owner comes here for: the counter list, the aging of
/// what is owed, who to remind, and the store's own settings.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tab = 0;

  static const List<String> _titles = <String>[
    'Utang Ledger',
    'Aging',
    'Reminders',
    'Settings',
  ];

  Future<void> _addCustomer() async {
    final customer = await showCustomerForm(context);
    if (customer == null || !mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CustomerScreen(customerId: customer.id),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = BookScope.of(context);
    final storeName = store.book.settings.storeName;
    final warning = store.loadFailed
        ? 'The saved book could not be read. It was kept aside untouched and '
              'a new, empty book was opened.'
        : store.saveError;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          _tab == 0 && storeName.isNotEmpty ? storeName : _titles[_tab],
        ),
      ),
      body: SafeArea(
        child: Column(
          children: <Widget>[
            if (warning != null)
              MaterialBanner(
                content: Text(warning),
                leading: const Icon(Icons.error_outline),
                actions: const <Widget>[SizedBox.shrink()],
              ),
            Expanded(
              child: switch (_tab) {
                0 => const CustomersTab(),
                1 => const AgingTab(),
                2 => const RemindersTab(),
                _ => const SettingsTab(),
              },
            ),
          ],
        ),
      ),
      floatingActionButton: _tab == 0
          ? FloatingActionButton.extended(
              onPressed: _addCustomer,
              icon: const Icon(Icons.person_add_alt_1),
              label: const Text('Add customer'),
            )
          : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const <NavigationDestination>[
          NavigationDestination(
            icon: Icon(Icons.storefront_outlined),
            selectedIcon: Icon(Icons.storefront),
            label: 'Counter',
          ),
          NavigationDestination(
            icon: Icon(Icons.hourglass_bottom_outlined),
            selectedIcon: Icon(Icons.hourglass_bottom),
            label: 'Aging',
          ),
          NavigationDestination(
            icon: Icon(Icons.sms_outlined),
            selectedIcon: Icon(Icons.sms),
            label: 'Reminders',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings),
            label: 'Settings',
          ),
        ],
      ),
    );
  }
}
