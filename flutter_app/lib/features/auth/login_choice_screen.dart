import 'package:flutter/material.dart';
import '../../ui/widgets/glass.dart';

class LoginChoiceScreen extends StatelessWidget {
  const LoginChoiceScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return GlassScaffold(
      appBar: AppBar(title: const Text('Ingresar')),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 12),
          Text(
            'Selecciona tu perfil',
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 10),
          Text(
            'Admin gestiona. Vendor cobra y reporta.',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Colors.white.withOpacity(0.70)),
          ),
          const SizedBox(height: 22),

          GlassCard(
            onTap: () => Navigator.of(context).pushNamed('/login/admin'),
            child: Row(
              children: [
                const Icon(Icons.admin_panel_settings_outlined, size: 26),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Entrar como Admin',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
                Icon(Icons.chevron_right, color: Colors.white.withOpacity(0.75)),
              ],
            ),
          ),
          const SizedBox(height: 12),

          GlassCard(
            onTap: () => Navigator.of(context).pushNamed('/login/vendor'),
            child: Row(
              children: [
                const Icon(Icons.route_outlined, size: 26),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Entrar como Vendor',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
                Icon(Icons.chevron_right, color: Colors.white.withOpacity(0.75)),
              ],
            ),
          ),

          const Spacer(),
          Text(
            'Emulador: usa 10.0.2.2 • Teléfono: usa IP LAN de tu PC',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.white.withOpacity(0.55)),
          ),
        ],
      ),
    );
  }
}
