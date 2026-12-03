import 'package:flutter/material.dart';

import '../../../core/l10n/app_strings.dart';
import '../data/listings_repository.dart';
import '../models/listing.dart';

/// Retourne true si le signalement a été envoyé.
Future<bool?> showReportSheet(BuildContext context, Listing listing) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _ReportSheet(listing: listing),
  );
}

class _ReportSheet extends StatefulWidget {
  const _ReportSheet({required this.listing});

  final Listing listing;

  @override
  State<_ReportSheet> createState() => _ReportSheetState();
}

class _ReportSheetState extends State<_ReportSheet> {
  static const _reasons = ['spam', 'fake', 'wrong_category', 'prohibited', 'sold', 'other'];

  final _details = TextEditingController();
  String? _reason;
  bool _sending = false;
  bool _error = false;

  @override
  void dispose() {
    _details.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_reason == null || _sending) return;
    setState(() {
      _sending = true;
      _error = false;
    });
    try {
      await ListingsRepository()
          .reportListing(widget.listing.id, _reason!, details: _details.text);
      if (mounted) Navigator.of(context).pop(true);
    } catch (_) {
      if (mounted) {
        setState(() {
          _sending = false;
          _error = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              S.t(context, 'report_title'),
              style: Theme.of(context)
                  .textTheme
                  .titleLarge
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            for (final r in _reasons)
              ListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                leading: Icon(
                  _reason == r
                      ? Icons.radio_button_checked_rounded
                      : Icons.radio_button_unchecked_rounded,
                  color: _reason == r ? scheme.primary : scheme.outline,
                ),
                title: Text(S.t(context, 'report_reason_$r')),
                onTap: _sending ? null : () => setState(() => _reason = r),
              ),
            const SizedBox(height: 8),
            TextField(
              controller: _details,
              maxLength: 500,
              minLines: 2,
              maxLines: 4,
              decoration: InputDecoration(hintText: S.t(context, 'report_details_hint')),
            ),
            if (_error)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  S.t(context, 'action_error'),
                  style: TextStyle(color: scheme.error),
                ),
              ),
            FilledButton(
              onPressed: (_reason == null || _sending) ? null : _send,
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
              child: _sending
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(S.t(context, 'report_send')),
            ),
          ],
        ),
      ),
    );
  }
}
