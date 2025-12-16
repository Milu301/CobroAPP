import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app_providers.dart';
import '../../ui/widgets/glass.dart';
import '../../ui/widgets/states.dart';

class VendorHome extends ConsumerStatefulWidget {
  const VendorHome({super.key});

  @override
  ConsumerState<VendorHome> createState() => _VendorHomeState();
}

class _VendorHomeState extends ConsumerState<VendorHome> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(authProvider).session!;
    final vendorId = s.vendorId!;

    final pages = [
      _RouteDayTab(vendorId: vendorId),
      _CashTab(vendorId: vendorId),
      _ProfileTab(vendorId: vendorId),
    ];

    return GlassScaffold(
      appBar: AppBar(title: const Text('Vendor')),
      body: IndexedStack(index: _index, children: pages),
      bottomNavigationBar: _GlassBottomNav(
        index: _index,
        onChanged: (i) => setState(() => _index = i),
        items: const [
          _NavItem(icon: Icons.today_outlined, label: 'Ruta'),
          _NavItem(icon: Icons.account_balance_wallet_outlined, label: 'Caja'),
          _NavItem(icon: Icons.person_outline, label: 'Perfil'),
        ],
      ),
    );
  }
}

class _RouteDayTab extends ConsumerStatefulWidget {
  final String vendorId;
  const _RouteDayTab({required this.vendorId});

  @override
  ConsumerState<_RouteDayTab> createState() => _RouteDayTabState();
}

class _RouteDayTabState extends ConsumerState<_RouteDayTab> {
  late Future<Map<String, dynamic>> _future;
  final String _date = _today();

  static String _today() {
    final now = DateTime.now();
    final y = now.year.toString().padLeft(4, '0');
    final m = now.month.toString().padLeft(2, '0');
    final d = now.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  @override
  void initState() {
    super.initState();
    _future = ref.read(apiProvider).getVendorRouteDay(widget.vendorId, _date);
  }

  void _reload() {
    setState(() {
      _future = ref.read(apiProvider).getVendorRouteDay(widget.vendorId, _date);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        GlassCard(
          child: Row(
            children: [
              Text('Ruta del día', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w900)),
              const Spacer(),
              Text(_date, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Colors.white.withOpacity(0.75))),
              const SizedBox(width: 8),
              TextButton(onPressed: _reload, child: const Text('Refrescar')),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Expanded(
          child: FutureBuilder<Map<String, dynamic>>(
            future: _future,
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done) return const LoadingView();
              if (snap.hasError) {
                return ErrorView(title: 'Error', subtitle: 'No se pudo cargar la ruta', onRetry: _reload);
              }

              final body = snap.data ?? {};
              final data = (body['data'] is Map) ? (body['data'] as Map).cast<String, dynamic>() : <String, dynamic>{};
              final clients = (data['clients'] is List) ? (data['clients'] as List) : const [];

              if (clients.isEmpty) {
                return EmptyView(title: 'Sin ruta', subtitle: 'No hay clientes asignados para esta fecha.', onRetry: _reload);
              }

              return ListView.separated(
                itemCount: clients.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (context, i) {
                  final it = (clients[i] as Map).cast<String, dynamic>();
                  final clientName = (it['name'] ?? 'Cliente').toString();
                  final visited = it['visited'] == true;

                  return GlassCard(
                    child: Row(
                      children: [
                        Icon(visited ? Icons.check_circle_outline : Icons.radio_button_unchecked),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(clientName, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w900)),
                              const SizedBox(height: 4),
                              Text(
                                'Orden: ${it['visit_order'] ?? i + 1}',
                                style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.white.withOpacity(0.70)),
                              ),
                            ],
                          ),
                        ),
                        Icon(Icons.chevron_right, color: Colors.white.withOpacity(0.65)),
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

class _CashTab extends ConsumerStatefulWidget {
  final String vendorId;
  const _CashTab({required this.vendorId});

  @override
  ConsumerState<_CashTab> createState() => _CashTabState();
}

class _CashTabState extends ConsumerState<_CashTab> {
  late Future<Map<String, dynamic>> _future;

  @override
  void initState() {
    super.initState();
    _future = ref.read(apiProvider).getVendorCashSummary(widget.vendorId);
  }

  void _reload() {
    setState(() {
      _future = ref.read(apiProvider).getVendorCashSummary(widget.vendorId);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        GlassCard(
          child: Row(
            children: [
              Text('Caja', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w900)),
              const Spacer(),
              TextButton(onPressed: _reload, child: const Text('Refrescar')),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Expanded(
          child: FutureBuilder<Map<String, dynamic>>(
            future: _future,
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done) return const LoadingView();
              if (snap.hasError) return ErrorView(title: 'Error', subtitle: 'No se pudo cargar caja', onRetry: _reload);

              final data = snap.data ?? {};
              return GlassCard(
                child: Text(
                  data.toString(),
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.white.withOpacity(0.80)),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _ProfileTab extends ConsumerWidget {
  final String vendorId;
  const _ProfileTab({required this.vendorId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(authProvider).session!;
    return Column(
      children: [
        GlassCard(
          child: Row(
            children: [
              const Icon(Icons.badge_outlined),
              const SizedBox(width: 10),
              Expanded(child: Text('VendorId: $vendorId\nAdminId: ${s.adminId}')),
            ],
          ),
        ),
        const SizedBox(height: 12),
        GlassCard(
          child: Row(
            children: [
              const Icon(Icons.logout),
              const SizedBox(width: 10),
              Expanded(child: Text('Cerrar sesión', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w900))),
              TextButton(onPressed: () => ref.read(authProvider.notifier).logout(), child: const Text('Salir')),
            ],
          ),
        ),
      ],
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

  const _GlassBottomNav({required this.index, required this.onChanged, required this.items});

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
