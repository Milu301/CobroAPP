import 'package:flutter/material.dart';
import '../../../ui/widgets/glass.dart';

Future<Map<String, dynamic>?> showClientFormSheet(
  BuildContext context, {
  required String title,
  Map<String, dynamic>? initial,
}) async {
  return showModalBottomSheet<Map<String, dynamic>?>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _ClientFormSheet(title: title, initial: initial),
  );
}

class _ClientFormSheet extends StatefulWidget {
  final String title;
  final Map<String, dynamic>? initial;

  const _ClientFormSheet({
    required this.title,
    required this.initial,
  });

  @override
  State<_ClientFormSheet> createState() => _ClientFormSheetState();
}

class _ClientFormSheetState extends State<_ClientFormSheet> {
  late final TextEditingController nameCtrl;
  late final TextEditingController phoneCtrl;
  late final TextEditingController docCtrl;
  late final TextEditingController addressCtrl;
  late final TextEditingController notesCtrl;

  String status = 'active';
  String? error;

  @override
  void initState() {
    super.initState();
    final i = widget.initial ?? {};
    nameCtrl = TextEditingController(text: (i['name'] ?? '').toString());
    phoneCtrl = TextEditingController(text: (i['phone'] ?? '').toString());
    docCtrl = TextEditingController(text: (i['doc_id'] ?? '').toString());
    addressCtrl = TextEditingController(text: (i['address'] ?? '').toString());
    notesCtrl = TextEditingController(text: (i['notes'] ?? '').toString());
    status = ((i['status'] ?? 'active').toString().isEmpty) ? 'active' : (i['status'] ?? 'active').toString();
  }

  @override
  void dispose() {
    nameCtrl.dispose();
    phoneCtrl.dispose();
    docCtrl.dispose();
    addressCtrl.dispose();
    notesCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    final name = nameCtrl.text.trim();
    if (name.length < 2) {
      setState(() => error = 'El nombre debe tener mínimo 2 caracteres.');
      return;
    }

    String? norm(String v) {
      final t = v.trim();
      if (t.isEmpty) return null;
      return t;
    }

    final payload = <String, dynamic>{
      'name': name,
      'phone': norm(phoneCtrl.text),
      'doc_id': norm(docCtrl.text),
      'address': norm(addressCtrl.text),
      'notes': norm(notesCtrl.text),
      'status': status, // active/inactive
    };

    Navigator.pop(context, payload);
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(14, 14, 14, 14 + bottom),
      child: GlassCard(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(widget.title, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900)),
            const SizedBox(height: 12),

            if (error != null) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  color: Colors.white.withOpacity(0.06),
                  border: Border.all(color: Colors.white.withOpacity(0.12)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.error_outline),
                    const SizedBox(width: 10),
                    Expanded(child: Text(error!)),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],

            TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Nombre *')),
            const SizedBox(height: 10),
            TextField(controller: phoneCtrl, decoration: const InputDecoration(labelText: 'Teléfono')),
            const SizedBox(height: 10),
            TextField(controller: docCtrl, decoration: const InputDecoration(labelText: 'Documento (doc_id)')),
            const SizedBox(height: 10),
            TextField(controller: addressCtrl, decoration: const InputDecoration(labelText: 'Dirección')),
            const SizedBox(height: 10),
            TextField(
              controller: notesCtrl,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'Notas'),
            ),
            const SizedBox(height: 12),

            Row(
              children: [
                Expanded(
                  child: ChoiceChip(
                    selected: status == 'active',
                    label: const Text('Activo'),
                    onSelected: (_) => setState(() => status = 'active'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ChoiceChip(
                    selected: status == 'inactive',
                    label: const Text('Inactivo'),
                    onSelected: (_) => setState(() => status = 'inactive'),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: TextButton(
                    onPressed: () => Navigator.pop(context, null),
                    child: const Text('Cancelar'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: PrimaryGlassButton(
                    text: 'Guardar',
                    onPressed: _submit,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
