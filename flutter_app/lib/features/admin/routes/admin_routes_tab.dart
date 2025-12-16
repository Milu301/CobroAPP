import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app_providers.dart';
import '../../../core/api/api_error.dart';
import '../../../ui/widgets/glass.dart';
import '../../../ui/widgets/states.dart';
import 'route_form_sheet.dart';
import 'route_detail_screen.dart';

class AdminRoutesTab extends ConsumerStatefulWidget {
  final String adminId;
  const AdminRoutesTab({super.key, required this.adminId});

  @override
  ConsumerState<AdminRoutesTab> createState() => _AdminRoutesTabState();
}

class _AdminRoutesTabState extends ConsumerState<AdminRoutesTab> {
  final qCtrl = TextEditingController();
  Timer? debounce;

  String status = '';
  bool loading = true;
  ApiError? error;
  List<Map<String, dynamic>> items = [];

  @override
  void initState() {
    super.initState();
    qCtrl.addListener(_onSearch);
    _load();
  }

  @override
  void dispose() {
    debounce?.cancel();
    qCtrl.removeListener(_onSearch);
    qCtrl.dispose();
    super.dispose();
  }

  void _onSearch() {
    debounce?.cancel();
    debounce = Timer(const Duration(milliseconds: 350), () => _load());
  }

  Future<void> _load() async {
    setState(() {
      loading = true;
      error = null;
    });

    try {
      final list = await ref.read(apiProvider).getAdminRoutes(
            widget.adminId,
            q: qCtrl.text.trim().isEmpty ? null : qCtrl.text.trim(),
            status: status.isEmpty ? null : status,
          );

      setState(() {
        items = list.map((e) => (e as Map).cast<String, dynamic>()).toList();
        loading = false;
      });
    } catch (e) {
      final msg = e is DioException ? (e.response?.data?.toString() ?? e.message ?? 'Error') : 'Error';
      setState(() {
        error = ApiError(code: 'INTERNAL_ERROR', message: 'No se pudo cargar rutas: $msg');
        loading = false;
      });
    }
  }

  Future<void> _create() async {
    final payload = await showRouteFormSheet(context, title: 'Crear ruta');
    if (payload == null) return;

    try {
      final api = ref.read(apiProvider);
      final body = await api.createRoute(widget.adminId, payload);
      final err = api.extractError(body);
      if (err != null) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${err.message} (${err.code})')));
        return;
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Ruta creada ✅')));
      await _load();
    } catch (e) {
      if (!mounted) return;
      final msg = e is DioException ? (e.response?.data?.toString() ?? 'Error') : 'Error';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('No se pudo crear: $msg')));
    }
  }

  Future<void> _edit(Map<String, dynamic> r) async {
    final payload = await showRouteFormSheet(context, title: 'Editar ruta', initial: r);
    if (payload == null) return;

    final id = (r['id'] ?? '').toString();
    if (id.isEmpty) return;

    try {
      final api = ref.read(apiProvider);
      final body = await api.updateRoute(id, payload);
      final err = api.extractError(body);
      if (err != null) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${err.message} (${err.code})')));
        return;
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Ruta actualizada ✅')));
      await _load();
    } catch (e) {
      if (!mounted) return;
      final msg = e is DioException ? (e.response?.data?.toString() ?? 'Error') : 'Error';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('No se pudo actualizar: $msg')));
    }
  }

  Future<void> _delete(Map<String, dynamic> r) async {
    final id = (r['id'] ?? '').toString();
    if (id.isEmpty) return;

    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Eliminar ruta'),
        content: const Text('Soft delete: la ruta quedará inactiva y con deleted_at. ¿Continuar?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Eliminar')),
        ],
      ),
    );
    if (ok != true) return;

    try {
      final api = ref.read(apiProvider);
      final body = await api.deleteRoute(id);
      final err = api.extractError(body);
      if (err != null) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${err.message} (${err.code})')));
        return;
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Ruta eliminada ✅')));
      await _load();
    } catch (e) {
      if (!mounted) return;
      final msg = e is DioException ? (e.response?.data?.toString() ?? 'Error') : 'Error';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('No se pudo eliminar: $msg')));
    }
  }

  Future<void> _open(Map<String, dynamic> r) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => RouteDetailScreen(adminId: widget.adminId, route: r),
      ),
    );
    await _load();
  }

  Widget _topBar() {
    return GlassCard(
      child: Column(
        children: [
          Row(
            children: [
              Text('Rutas', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w900)),
              const Spacer(),
              TextButton(onPressed: _load, child: const Text('Refrescar')),
              const SizedBox(width: 8),
              FilledButton(onPressed: _create, child: const Text('Crear')),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            controller: qCtrl,
            decoration: const InputDecoration(prefixIcon: Icon(Icons.search), labelText: 'Buscar ruta'),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: ChoiceChip(
                  selected: status == '',
                  label: const Text('Todas'),
                  onSelected: (_) {
                    setState(() => status = '');
                    _load();
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ChoiceChip(
                  selected: status == 'active',
                  label: const Text('Activas'),
                  onSelected: (_) {
                    setState(() => status = 'active');
                    _load();
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ChoiceChip(
                  selected: status == 'inactive',
                  label: const Text('Inactivas'),
                  onSelected: (_) {
                    setState(() => status = 'inactive');
                    _load();
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _topBar(),
        const SizedBox(height: 12),
        Expanded(
          child: loading
              ? const LoadingView()
              : (error != null)
                  ? ErrorView(title: 'Error', subtitle: error!.message, onRetry: _load)
                  : (items.isEmpty)
                      ? EmptyView(title: 'Sin rutas', subtitle: 'Crea tu primera ruta.', onRetry: _load)
                      : ListView.separated(
                          itemCount: items.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 10),
                          itemBuilder: (context, i) {
                            final r = items[i];
                            final id = (r['id'] ?? '').toString();
                            final name = (r['name'] ?? 'Ruta').toString();
                            final st = (r['status'] ?? 'active').toString();

                            return InkWell(
                              onTap: () => _open(r),
                              borderRadius: BorderRadius.circular(22),
                              child: GlassCard(
                                child: Row(
                                  children: [
                                    const Icon(Icons.route_outlined),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(name, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w900)),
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
                                      child: Text(st),
                                    ),
                                    const SizedBox(width: 8),
                                    PopupMenuButton<String>(
                                      onSelected: (v) {
                                        if (v == 'edit') _edit(r);
                                        if (v == 'del') _delete(r);
                                      },
                                      itemBuilder: (_) => const [
                                        PopupMenuItem(value: 'edit', child: Text('Editar')),
                                        PopupMenuItem(value: 'del', child: Text('Eliminar')),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
        ),
      ],
    );
  }
}
