import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app_providers.dart';
import '../../ui/widgets/glass.dart';
import '../../ui/widgets/states.dart';

import 'clients/admin_clients_tab.dart';
import 'routes/admin_routes_tab.dart';

class AdminHome extends ConsumerStatefulWidget {
  const AdminHome({super.key});

  @override
  ConsumerState<AdminHome> createState() => _AdminHomeState();
}

class _AdminHomeState extends ConsumerState<AdminHome> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(authProvider).session!;
    final pages = [
      _VendorsTab(adminId: session.adminId),
      AdminClientsTab(adminId: session.adminId),
      AdminRoutesTab(adminId: session.adminId), // ✅ REAL
      const _Placeholder(title: 'Caja', subtitle: 'Siguiente: caja admin + movimientos + summary premium.'),
      _Settings(roleLabel: 'ADMIN'),
    ];

    return GlassScaffold(
      appBar: AppBar(title: const Text('Admin')),
      body: IndexedStack(index: _index, children: pages),
      bottomNavigationBar: _GlassBottomNav(
        index: _index,
        onChanged: (i) => setState(() => _index = i),
        items: const [
          _NavItem(icon: Icons.people_outline, label: 'Vendors'),
          _NavItem(icon: Icons.group_outlined, label: 'Clients'),
          _NavItem(icon: Icons.map_outlined, label: 'Routes'),
          _NavItem(icon: Icons.account_balance_wallet_outlined, label: 'Cash'),
          _NavItem(icon: Icons.settings_outlined, label: 'Settings'),
        ],
      ),
    );
  }
}

class _VendorsTab extends ConsumerStatefulWidget {
  final String adminId;
  const _VendorsTab({required this.adminId});

  @override
  ConsumerState<_VendorsTab> createState() => _VendorsTabState();
}

class _VendorsTabState extends ConsumerState<_VendorsTab> {
  late Future<List<dynamic>> _future;

  @override
  void initState() {
    super.initState();
    _future = ref.read(apiProvider).getAdminVendors(widget.adminId);
  }

  void _reload() {
    setState(() {
      _future = ref.read(apiProvider).getAdminVendors(widget.adminId);
    });
  }

  Future<void> _createVendorDialog() async {
    final nameCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final passCtrl = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (context) {
        return Dialog(
          backgroundColor: Colors.transparent,
          child: GlassCard(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Crear Vendor', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900)),
                const SizedBox(height: 12),
                TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Nombre')),
                const SizedBox(height: 10),
                TextField(controller: emailCtrl, decoration: const InputDecoration(labelText: 'Email')),
                const SizedBox(height: 10),
                TextField(controller: passCtrl, obscureText: true, decoration: const InputDecoration(labelText: 'Password')),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(child: TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar'))),
                    const SizedBox(width: 10),
                    Expanded(child: PrimaryGlassButton(text: 'Crear', onPressed: () => Navigator.pop(context, true))),
                  ],
                )
              ],
            ),
          ),
        );
      },
    );

    if (ok != true) return;

    try {
      final body = await ref.read(apiProvider).createVendor(widget.adminId, {
        'name': nameCtrl.text.trim(),
        'email': emailCtrl.text.trim(),
        'password': passCtrl.text,
      });

      final err = ref.read(apiProvider).extractError(body);
      if (err != null) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${err.message} (${err.code})')));
        return;
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Vendor creado ✅')));
      _reload();
    } catch (e) {
      if (!mounted) return;
      final msg = e is DioException ? (e.response?.data?.toString() ?? 'Error') : 'Error';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('No se pudo crear: $msg')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        GlassCard(
          child: Row(
            children: [
              Text('Vendedores', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w900)),
              const Spacer(),
              TextButton(onPressed: _reload, child: const Text('Refrescar')),
              const SizedBox(width: 8),
              FilledButton(onPressed: _createVendorDialog, child: const Text('Crear')),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Expanded(
          child: FutureBuilder<List<dynamic>>(
            future: _future,
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done) return const LoadingView();
              if (snap.hasError) {
                return ErrorView(title: 'Error', subtitle: 'No se pudo cargar vendors', onRetry: _reload);
              }

              final items = snap.data ?? const [];
              if (items.isEmpty) {
                return EmptyView(title: 'Sin vendedores', subtitle: 'Crea tu primer vendor para comenzar.', onRetry: _reload);
              }

              return ListView.separated(
                itemCount: items.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (context, i) {
                  final v = (items[i] as Map).cast<String, dynamic>();
                  final id = (v['id'] ?? '').toString();
                  final name = (v['name'] ?? 'Vendor').toString();
                  final email = (v['email'] ?? '').toString();
                  final status = (v['status'] ?? '').toString();

                  return GlassCard(
                    child: Column(
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.person_outline),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(name, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w900)),
                                  const SizedBox(height: 4),
                                  Text(email, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.white.withOpacity(0.70))),
                                  const SizedBox(height: 4),
                                  Text(id, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.white.withOpacity(0.45))),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(999),
                                color: Colors.white.withOpacity(0.08),
                                border: Border.all(color: Colors.white.withOpacity(0.12)),
                              ),
                              child: Text(status.isEmpty ? 'unknown' : status),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton(
                                onPressed: () async {
                                  await ref.read(apiProvider).resetVendorDevice(id);
                                  if (!mounted) return;
                                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Device reset ✅')));
                                },
                                child: const Text('Reset device'),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: OutlinedButton(
                                onPressed: () async {
                                  await ref.read(apiProvider).forceLogoutVendor(id);
                                  if (!mounted) return;
                                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Force logout ✅')));
                                },
                                child: const Text('Force logout'),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}

class _Settings extends ConsumerWidget {
  final String roleLabel;
  const _Settings({required this.roleLabel});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(authProvider).session!;
    return Column(
      children: [
        GlassCard(
          child: Row(
            children: [
              const Icon(Icons.verified_user_outlined),
              const SizedBox(width: 10),
              Expanded(child: Text('Sesión activa ($roleLabel)', style: Theme.of(context).textTheme.titleMedium)),
              TextButton(onPressed: () => ref.read(authProvider.notifier).logout(), child: const Text('Salir')),
            ],
          ),
        ),
        const SizedBox(height: 12),
        GlassCard(
          child: Text(
            'AdminId: ${s.adminId}\n\nSiguiente: Caja (Admin) premium.',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Colors.white.withOpacity(0.75)),
          ),
        ),
      ],
    );
  }
}

class _Placeholder extends StatelessWidget {
  final String title;
  final String subtitle;
  const _Placeholder({required this.title, required this.subtitle});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: GlassCard(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900)),
            const SizedBox(height: 8),
            Text(subtitle, textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}

class _NavItem {
  final IconData icon;
  final String label;
  const _NavItem({required this.icon, required this.label});
}

class _GlassBottomNav extends StatelessWidget {
  final int index;
  final ValueChanged<int> onChanged;
  final List<_NavItem> items;

  const _GlassBottomNav({
    required this.index,
    required this.onChanged,
    required this.items,
  });

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(22);

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
      child: ClipRRect(
        borderRadius: radius,
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.06),
            border: Border.all(color: Colors.white.withOpacity(0.12)),
          ),
          child: BottomNavigationBar(
            currentIndex: index,
            onTap: onChanged,
            type: BottomNavigationBarType.fixed,
            backgroundColor: Colors.transparent,
            elevation: 0,
            selectedItemColor: Colors.white,
            unselectedItemColor: Colors.white.withOpacity(0.55),
            items: [for (final it in items) BottomNavigationBarItem(icon: Icon(it.icon), label: it.label)],
          ),
        ),
      ),
    );
  }
}
