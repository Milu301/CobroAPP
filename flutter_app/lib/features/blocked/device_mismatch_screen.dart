import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app_providers.dart';
import '../../ui/widgets/glass.dart';

class DeviceMismatchScreen extends ConsumerWidget {
  const DeviceMismatchScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final msg = ref.watch(authProvider).message ?? 'Dispositivo no autorizado';

    return GlassScaffold(
      appBar: AppBar(title: const Text('Dispositivo no autorizado')),
      body: Center(
        child: GlassCard(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.phonelink_erase_outlined, size: 44),
              const SizedBox(height: 12),
              Text(
                'Bloqueado por seguridad',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 8),
              Text(msg, textAlign: TextAlign.center),
              const SizedBox(height: 14),
              FilledButton(
                onPressed: () => ref.read(authProvider.notifier).logout(),
                child: const Text('Cerrar sesión'),
              ),
              const SizedBox(height: 8),
              Text(
                'Solo un Admin puede resetear el device binding.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.white.withOpacity(0.65)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
