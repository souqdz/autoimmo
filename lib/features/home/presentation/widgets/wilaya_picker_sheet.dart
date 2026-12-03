import 'package:flutter/material.dart';

import '../../../../core/constants/wilayas.dart';
import '../../../../core/l10n/app_strings.dart';

/// Retourne l'id de la wilaya choisie, ou 0 pour « toutes les wilayas ».
/// Retourne null si l'utilisateur ferme la feuille sans choisir.
Future<int?> showWilayaPicker(
  BuildContext context, {
  int? selected,
  bool allowAll = true,
}) {
  return showModalBottomSheet<int>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _WilayaPicker(selected: selected, allowAll: allowAll),
  );
}

class _WilayaPicker extends StatefulWidget {
  const _WilayaPicker({this.selected, this.allowAll = true});

  final int? selected;
  final bool allowAll;

  @override
  State<_WilayaPicker> createState() => _WilayaPickerState();
}

class _WilayaPickerState extends State<_WilayaPicker> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final q = _q.trim().toLowerCase();
    final items = Wilaya.all.where((w) {
      if (q.isEmpty) return true;
      return w.ar.contains(q) ||
          w.fr.toLowerCase().contains(q) ||
          w.id.toString() == q;
    }).toList();

    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.8,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: TextField(
              onChanged: (v) => setState(() => _q = v),
              decoration: InputDecoration(
                hintText: S.t(context, 'wilaya_search'),
                prefixIcon: const Icon(Icons.search),
              ),
            ),
          ),
          if (widget.allowAll) ...[
            ListTile(
              leading: const Icon(Icons.public_rounded),
              title: Text(S.t(context, 'all_wilayas')),
              trailing: widget.selected == null ? const Icon(Icons.check_rounded) : null,
              onTap: () => Navigator.pop(context, 0),
            ),
            const Divider(height: 1),
          ],
          Expanded(
            child: ListView.builder(
              itemCount: items.length,
              itemBuilder: (context, i) {
                final w = items[i];
                return ListTile(
                  leading: CircleAvatar(
                    radius: 16,
                    child: Text(
                      '${w.id}',
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                  title: Text(w.label(context)),
                  trailing: widget.selected == w.id ? const Icon(Icons.check_rounded) : null,
                  onTap: () => Navigator.pop(context, w.id),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
