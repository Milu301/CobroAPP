import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app_providers.dart';
import '../../../ui/widgets/glass.dart';
import '../../../ui/widgets/states.dart';
import 'assign_route_sheet.dart';

class RouteDetailScreen extends ConsumerStatefulWidget {
  final String adminId;
  final Map<String, dynamic> route;

  const RouteDetailScreen({super.key, required this.adminId, required this.route});

  @override
  ConsumerState<RouteDetailScreen> createState() => _RouteDetailScreenState();
}

class _RouteDetailScreenState extends ConsumerState<RouteDetailScreen> {
  bool loading = true;
  String? error;

  List<Map<String, dynamic>> routeClients = [];
  List<Map<String, dynamic>> allClients = [];
  List<Map<String, dynamic>> vendors = [];

  String get routeId => (widget.route['id'] ?? '').toString();

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  Future<void> _loadAll() async {
    setState(() {
      loading = true;
      error = null;
    });

    try {
      final api = ref.read(apiProvider);

      final rc = await api.getRouteClients(routeId);
      final ac = await api.getAdminClients(widget.adminId, limit: 100);
      final vs = await api.getAdminVendors(widget.adminId);

      setState(() {
        routeClients = rc.map((e) => (e as Map).cast<String, dynamic>()).toList();
        allClients = ac.map((e) => (e as Map).cast<String, dynamic>()).toList();
        vendors = vs.map((e) => (e as Map).cast<String, dynamic>()).toList();
        loading = false;
      });
    } catch (e) {
      final msg = e is DioException ? (e.response?.data?.toString() ?? e.message ?? 'Error') : 'Error';
      setState(() {
        error = msg;
        loading = false;
      });
    }
  }

  bool _inRoute(String clientId) => routeClients.any((c) => (c['id'] ?? '').toString() == clientId);

  Future<void> _saveSetClients() async {
    final api = ref.read(apiProvider);

    final payload = <Map<String, dynamic>>[];
    for (int i = 0; i < routeClients.length; i++) {
      payload.add({
        'client_id': (routeClients[i]['id'] ?? '').toString(),
        'visit_order': i + 1,
      });
    }

    final body = await api.setRouteClients(routeId, payload);
    final err = api.extractError(body);
    if (err != null) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${err.message} (${err.code})')));
      return;
    }

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Clientes guardados ✅')));
    await _loadAll();
  }

  Future<void> _saveReorder() async {
    final api = ref.read(apiProvider);

    final items = <Map<String, dynamic>>[];
    for (int i = 0; i < routeClients.length; i++) {
      items.add({
        'client_id': (routeClients[i]['id'] ?? '').toString(),
        'visit_order': i + 1,
      });
    }

    final body = await api.reorderRouteClients(routeId, items);
    final err = api.extractError(body);
    if (err != null) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${err.message} (${err.code})')));
      return;
    }

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Orden actualizado ✅')));
    await _loadAll();
  }

  Future<void> _assign() async {
    if (vendors.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No hay vendors para asignar')));
      return;
    }

    final payload = await showAssignRouteSheet(context, vendors: vendors);
    if (payload == null) return;

    try {
      final api = ref.read(apiProvider);
      final body = await api.assignRoute(routeId, payload);
      final err = api.extractError(body);
      if (err != null) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${err.message} (${err.code})')));
        return;
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Ruta asignada ✅')));
    } catch (e) {
      if (!mounted) return;
      final msg = e is DioException ? (e.response?.data?.toString() ?? 'Error') : 'Error';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('No se pudo asignar: $msg')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final name = (widget.route['name'] ?? 'Ruta').toString();

    return GlassScaffold(
      appBar: AppBar(
        title: Text(name),
        actions: [
          TextButton(onPressed: _loadAll, child: const Text('Refrescar')),
          const SizedBox(width: 6),
        ],
      ),
      body: loading
          ? const LoadingView(title: 'Cargando ruta...')
          : (error != null)
              ? ErrorView(title: 'Error', subtitle: error!, onRetry: _loadAll)
              : Column(
                  children: [
                    GlassCard(
                      child: Row(
                        children: [
                          const Icon(Icons.swap_vert),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Arrastra para reordenar. Luego “Guardar orden”.',
                              style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Colors.white.withOpacity(0.80)),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),

                    // Actions
                    GlassCard(
                      child: Row(
                        children: [
                          Expanded(child: OutlinedButton(onPressed: _assign, child: const Text('Asignar a vendor'))),
                          const SizedBox(width: 10),
                          Expanded(child: OutlinedButton(onPressed: _saveSetClients, child: const Text('Guardar clientes'))),
                          const SizedBox(width: 10),
                          Expanded(child: FilledButton(onPressed: _saveReorder, child: const Text('Guardar orden'))),
                        ],
                      ),
                    ),

                    const SizedBox(height: 12),

                    Expanded(
                      child: Row(
                        children: [
                          // Left: available clients
                          Expanded(
                            child: GlassCard(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Text('Disponibles', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w900)),
                                  const SizedBox(height: 10),
                                  Expanded(
                                    child: ListView.builder(
                                      itemCount: allClients.length,
                                      itemBuilder: (context, i) {
                                        final c = allClients[i];
                                        final id = (c['id'] ?? '').toString();
                                        final cname = (c['name'] ?? 'Cliente').toString();
                                        final disabled = _inRoute(id);

                                        return Padding(
                                          padding: const EdgeInsets.only(bottom: 8),
                                          child: OutlinedButton(
                                            onPressed: disabled
                                                ? null
                                                : () {
                                                    setState(() {
                                                      routeClients.add(c);
                                                      // assign order in UI only
                                                      routeClients = List<Map<String, dynamic>>.from(routeClients);
                                                    });
                                                  },
                                            child: Align(alignment: Alignment.centerLeft, child: Text(cname)),
                                          ),
                                        );
                                      },
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),

                          const SizedBox(width: 10),

                          // Right: route clients reorderable
                          Expanded(
                            child: GlassCard(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Text('En la ruta', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w900)),
                                  const SizedBox(height: 10),
                                  Expanded(
                                    child: ReorderableListView.builder(
                                      itemCount: routeClients.length,
                                      onReorder: (oldIndex, newIndex) {
                                        setState(() {
                                          if (newIndex > oldIndex) newIndex -= 1;
                                          final item = routeClients.removeAt(oldIndex);
                                          routeClients.insert(newIndex, item);
                                        });
                                      },
                                      itemBuilder: (context, i) {
                                        final c = routeClients[i];
                                        final id = (c['id'] ?? '').toString();
                                        final cname = (c['name'] ?? 'Cliente').toString();

                                        return ListTile(
                                          key: ValueKey('rc_$id'),
                                          title: Text(cname, style: Theme.of(context).textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w800)),
                                          subtitle: Text('Orden: ${i + 1}', style: Theme.of(context).textTheme.bodySmall),
                                          trailing: IconButton(
                                            icon: const Icon(Icons.close),
                                            onPressed: () {
                                              setState(() {
                                                routeClients.removeAt(i);
                                              });
                                            },
                                          ),
                                        );
                                      },
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
    );
  }
}
