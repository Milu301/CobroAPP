import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app_providers.dart';
import '../../../core/api/api_error.dart';
import '../../../ui/widgets/glass.dart';
import '../../../ui/widgets/states.dart';
import 'client_form_sheet.dart';

class AdminClientsTab extends ConsumerStatefulWidget {
  final String adminId;
  const AdminClientsTab({super.key, required this.adminId});

  @override
  ConsumerState<AdminClientsTab> createState() => _AdminClientsTabState();
}

class _AdminClientsTabState extends ConsumerState<AdminClientsTab> {
  final _qCtrl = TextEditingController();
  Timer? _debounce;

  String _status = ''; // '' all | active | inactive
  bool _loading = true;
  ApiError? _error;
  List<Map<String, dynamic>> _items = [];

  @override
  void initState() {
    super.initState();
    _qCtrl.addListener(_onSearchChanged);
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _qCtrl.removeListener(_onSearchChanged);
    _qCtrl.dispose();
    super.dispose();
  }

  void _onSearchChanged() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      _load();
    });
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final list = await ref.read(apiProvider).getAdminClients(
            widget.adminId,
            q: _qCtrl.text.trim().isEmpty ? null : _qCtrl.text.trim(),
            status: _status.isEmpty ? null : _status,
          );

      setState(() {
        _items = list.map((e) => (e as Map).cast<String, dynamic>()).toList();
        _loading = false;
      });
    } catch (e) {
      final msg = e is DioException ? (e.response?.data?.toString() ?? e.message ?? 'Error') : 'Error';
      setState(() {
        _error = ApiError(code: 'INTERNAL_ERROR', message: 'No se pudo cargar clientes: $msg');
        _loading = false;
      });
    }
  }

  Future<void> _create() async {
    final payload = await showClientFormSheet(
      context,
      title: 'Crear cliente',
    );
    if (payload == null) return;

    try {
      final body = await ref.read(apiProvider).createAdminClient(widget.adminId, payload);
      final err = ref.read(apiProvider).extractError(body);
      if (err != null) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${err.message} (${err.code})')));
        return;
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Cliente creado ✅')));
      await _load();
    } catch (e) {
      if (!mounted) return;
      final msg = e is DioException ? (e.response?.data?.toString() ?? 'Error') : 'Error';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('No se pudo crear: $msg')));
    }
  }

  Future<void> _edit(Map<String, dynamic> c) async {
    final payload = await showClientFormSheet(
      context,
      title: 'Editar cliente',
      initial: c,
    );
    if (payload == null) return;

    final id = (c['id'] ?? '').toString();
    if (id.isEmpty) return;

    try {
      final body = await ref.read(apiProvider).updateClient(id, payload);
      final err = ref.read(apiProvider).extractError(body);
      if (err != null) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${err.message} (${err.code})')));
        return;
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Cliente actualizado ✅')));
      await _load();
    } catch (e) {
      if (!mounted) return;
      final msg = e is DioException ? (e.response?.data?.toString() ?? 'Error') : 'Error';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('No se pudo actualizar: $msg')));
    }
  }

  Future<void> _toggleStatus(Map<String, dynamic> c) async {
    final id = (c['id'] ?? '').toString();
    if (id.isEmpty) return;

    final current = (c['status'] ?? 'active').toString();
    final next = current == 'active' ? 'inactive' : 'active';

    try {
      final body = await ref.read(apiProvider).updateClient(id, {'status': next});
      final err = ref.read(apiProvider).extractError(body);
      if (err != null) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${err.message} (${err.code})')));
        return;
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Estado: $next ✅')));
      await _load();
    } catch (e) {
      if (!mounted) return;
      final msg = e is DioException ? (e.response?.data?.toString() ?? 'Error') : 'Error';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('No se pudo cambiar estado: $msg')));
    }
  }

  Future<void> _delete(Map<String, dynamic> c) async {
    final id = (c['id'] ?? '').toString();
    if (id.isEmpty) return;

    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Eliminar cliente'),
        content: const Text('Esto es un borrado suave (soft delete). ¿Continuar?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Eliminar')),
        ],
      ),
    );

    if (ok != true) return;

    try {
      final body = await ref.read(apiProvider).deleteClient(id);
      final err = ref.read(apiProvider).extractError(body);
      if (err != null) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${err.message} (${err.code})')));
        return;
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Cliente eliminado ✅')));
      await _load();
    } catch (e) {
      if (!mounted) return;
      final msg = e is DioException ? (e.response?.data?.toString() ?? 'Error') : 'Error';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('No se pudo eliminar: $msg')));
    }
  }

  Future<void> _actions(Map<String, dynamic> c) async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) {
        final name = (c['name'] ?? 'Cliente').toString();
        final status = (c['status'] ?? 'active').toString();

        return Padding(
          padding: const EdgeInsets.all(14),
          child: GlassCard(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(name, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900)),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () {
                          Navigator.pop(context);
                          _edit(c);
                        },
                        child: const Text('Editar'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () {
                          Navigator.pop(context);
                          _toggleStatus(c);
                        },
                        child: Text(status == 'active' ? 'Desactivar' : 'Activar'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                OutlinedButton(
                  onPressed: () {
                    Navigator.pop(context);
                    _delete(c);
                  },
                  child: const Text('Eliminar (soft)'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _topBar(BuildContext context) {
    return GlassCard(
      child: Column(
        children: [
          Row(
            children: [
              Text('Clientes', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w900)),
              const Spacer(),
              TextButton(onPressed: _load, child: const Text('Refrescar')),
              const SizedBox(width: 8),
              FilledButton(onPressed: _create, child: const Text('Crear')),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _qCtrl,
            decoration: const InputDecoration(
              labelText: 'Buscar (nombre / doc / teléfono)',
              prefixIcon: Icon(Icons.search),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: ChoiceChip(
                  selected: _status == '',
                  label: const Text('Todos'),
                  onSelected: (_) {
                    setState(() => _status = '');
                    _load();
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ChoiceChip(
                  selected: _status == 'active',
                  label: const Text('Activos'),
                  onSelected: (_) {
                    setState(() => _status = 'active');
                    _load();
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ChoiceChip(
                  selected: _status == 'inactive',
                  label: const Text('Inactivos'),
                  onSelected: (_) {
                    setState(() => _status = 'inactive');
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

  Widget _list(BuildContext context) {
    if (_loading) return const Expanded(child: LoadingView());
    if (_error != null) {
      return Expanded(
        child: ErrorView(
          title: 'Error',
          subtitle: _error!.message,
          onRetry: _load,
        ),
      );
    }

    if (_items.isEmpty) {
      return Expanded(
        child: EmptyView(
          title: 'Sin clientes',
          subtitle: 'Crea tu primer cliente para comenzar.',
          onRetry: _load,
        ),
      );
    }

    return Expanded(
      child: RefreshIndicator(
        onRefresh: _load,
        child: ListView.separated(
          physics: const AlwaysScrollableScrollPhysics(),
          itemCount: _items.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, i) {
            final c = _items[i];
            final name = (c['name'] ?? 'Cliente').toString();
            final phone = (c['phone'] ?? '').toString();
            final doc = (c['doc_id'] ?? '').toString();
            final status = (c['status'] ?? 'active').toString();
            final id = (c['id'] ?? '').toString();

            return InkWell(
              onTap: () => _actions(c),
              borderRadius: BorderRadius.circular(22),
              child: GlassCard(
                child: Row(
                  children: [
                    const Icon(Icons.person_outline),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(name, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w900)),
                          const SizedBox(height: 4),
                          if (phone.isNotEmpty)
                            Text(phone, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.white.withOpacity(0.70))),
                          if (doc.isNotEmpty)
                            Text('Doc: $doc', style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.white.withOpacity(0.60))),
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
                      child: Text(status),
                    ),
                    const SizedBox(width: 6),
                    Icon(Icons.more_horiz, color: Colors.white.withOpacity(0.65)),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _topBar(context),
        const SizedBox(height: 12),
        _list(context),
      ],
    );
  }
}
