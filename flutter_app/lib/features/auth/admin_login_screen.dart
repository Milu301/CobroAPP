import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../config/app_config.dart';
import '../../app_providers.dart';
import '../../core/api/api_error.dart';
import '../../ui/widgets/glass.dart';
import '../../ui/widgets/states.dart';

class AdminLoginScreen extends ConsumerStatefulWidget {
  const AdminLoginScreen({super.key});

  @override
  ConsumerState<AdminLoginScreen> createState() => _AdminLoginScreenState();
}

class _AdminLoginScreenState extends ConsumerState<AdminLoginScreen> {
  final _email = TextEditingController(text: 'admin@demo.local');
  final _pass = TextEditingController(text: 'Admin123!');
  bool _loading = false;
  ApiError? _error;

  @override
  void dispose() {
    _email.dispose();
    _pass.dispose();
    super.dispose();
  }

  Future<void> _health() async {
    try {
      final res = await ref.read(apiProvider).health().timeout(const Duration(seconds: 8));
      final ok = res['ok'] == true;
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(ok ? '✅ Conexión OK (/api/health)' : '❌ Health raro: $res')),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('❌ No conecta al backend (revisa API_BASE_URL / firewall)')),
      );
    }
  }

  Future<void> _login() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    final err = await ref.read(authProvider.notifier).loginAdmin(
          _email.text.trim(),
          _pass.text,
        );

    if (!mounted) return;

    setState(() {
      _loading = false;
      _error = err;
    });

    if (err == null) {
      Navigator.of(context).popUntil((r) => r.isFirst);
    }
  }

  @override
  Widget build(BuildContext context) {
    return GlassScaffold(
      appBar: AppBar(title: const Text('Admin Login')),
      body: AnimatedSwitcher(
        duration: const Duration(milliseconds: 220),
        child: _loading
            ? const LoadingView(title: 'Validando credenciales...')
            : Column(
                key: const ValueKey('form'),
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  GlassCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'API: ${AppConfig.apiBaseUrl}',
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                color: Colors.white.withOpacity(0.65),
                              ),
                        ),
                        const SizedBox(height: 10),
                        OutlinedButton(
                          onPressed: _health,
                          child: const Text('Probar conexión'),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _email,
                          keyboardType: TextInputType.emailAddress,
                          decoration: const InputDecoration(labelText: 'Email'),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _pass,
                          obscureText: true,
                          decoration: const InputDecoration(labelText: 'Password'),
                        ),
                        const SizedBox(height: 14),
                        PrimaryGlassButton(text: 'Entrar', onPressed: _login),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (_error != null)
                    GlassCard(
                      child: Row(
                        children: [
                          const Icon(Icons.error_outline),
                          const SizedBox(width: 10),
                          Expanded(child: Text('${_error!.message} (${_error!.code})')),
                        ],
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}
