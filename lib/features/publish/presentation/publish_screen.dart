import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/l10n/app_strings.dart';
import '../../listings/data/listings_repository.dart';
import '../../listings/models/listing.dart';
import '../models/listing_draft.dart';
import 'steps.dart';

/// Assistant de publication en 4 étapes.
/// Retourne le [Listing] créé via Navigator.pop, ou null si annulé.
class PublishScreen extends StatefulWidget {
  /// Si [editing] est fourni, l'écran modifie cette annonce (la catégorie est figée).
  const PublishScreen({super.key, this.editing});

  final Listing? editing;

  @override
  State<PublishScreen> createState() => _PublishScreenState();
}

class _PublishScreenState extends State<PublishScreen> {
  static const _stepKeys = ['step_category', 'step_details', 'step_info', 'step_photos'];

  late final ListingDraft _draft =
      widget.editing == null ? ListingDraft() : ListingDraft.fromListing(widget.editing!);
  final _picker = ImagePicker();
  final _detailsKey = GlobalKey<FormState>();
  final _infoKey = GlobalKey<FormState>();
  final _repo = ListingsRepository();
  late int _step = widget.editing == null ? 0 : 1;
  bool _submitting = false;

  bool get _isEditing => widget.editing != null;
  int get _firstStep => _isEditing ? 1 : 0;

  bool get _isLast => _step == _stepKeys.length - 1;

  @override
  void dispose() {
    _draft.dispose();
    super.dispose();
  }

  void _refresh() => setState(() {});

  void _snack(String key) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(S.t(context, key))));
  }

  // -------------------------------------------------------------- navigation

  bool _validateStep() {
    switch (_step) {
      case 0:
        if (_draft.category == null) {
          _snack('select_category_error');
          return false;
        }
        return true;
      case 1:
        return _detailsKey.currentState?.validate() ?? true;
      case 2:
        return _infoKey.currentState?.validate() ?? true;
      default:
        if (_draft.photos.isEmpty) {
          _snack('photos_required');
          return false;
        }
        return true;
    }
  }

  void _next() {
    FocusScope.of(context).unfocus();
    if (!_validateStep()) return;
    if (_isLast) {
      _submit();
    } else {
      setState(() => _step++);
    }
  }

  Future<void> _submit() async {
    if (_submitting) return;
    setState(() => _submitting = true);
    try {
      final created = _isEditing
          ? await _repo.update(widget.editing!.id, _draft)
          : await _repo.create(_draft);
      if (!mounted) return;
      Navigator.of(context).pop(created);
    } catch (_) {
      if (!mounted) return;
      setState(() => _submitting = false);
      _snack('publish_error');
    }
  }

  void _back() {
    FocusScope.of(context).unfocus();
    if (_step > _firstStep) setState(() => _step--);
  }

  Future<bool> _confirmDiscard() async {
    final leave = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(S.t(ctx, 'discard_title')),
        content: Text(S.t(ctx, 'discard_msg')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(S.t(ctx, 'keep_editing')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(S.t(ctx, 'discard')),
          ),
        ],
      ),
    );
    return leave ?? false;
  }

  // ------------------------------------------------------------------ photos

  Future<void> _pick(ImageSource source) async {
    final remaining = ListingDraft.maxPhotos - _draft.photos.length;
    if (remaining <= 0) return;
    try {
      List<XFile> files;
      if (source == ImageSource.gallery) {
        files = await _picker.pickMultiImage(imageQuality: 80, maxWidth: 1600);
      } else {
        final x = await _picker.pickImage(
          source: ImageSource.camera,
          imageQuality: 80,
          maxWidth: 1600,
        );
        files = x == null ? [] : [x];
      }
      if (!mounted) return;
      setState(() {
        for (final f in files.take(remaining)) {
          final known = _draft.photos.any((p) => p.file?.path == f.path);
          if (!known) _draft.photos.add(DraftPhoto.local(f));
        }
      });
    } catch (_) {
      if (mounted) _snack('photo_error');
    }
  }

  void _removePhoto(int i) => setState(() => _draft.photos.removeAt(i));

  void _makeCover(int i) {
    setState(() {
      final p = _draft.photos.removeAt(i);
      _draft.photos.insert(0, p);
    });
  }

  // ------------------------------------------------------------------- build

  @override
  Widget build(BuildContext context) {
    Localizations.localeOf(context); // rebuild au changement de langue

    return PopScope(
      canPop: !_isEditing && _draft.category == null,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final leave = await _confirmDiscard();
        if (leave && mounted) Navigator.of(context).pop();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(S.t(context, _isEditing ? 'edit_title' : 'publish_title')),
          leading: IconButton(
            icon: const Icon(Icons.close_rounded),
            onPressed: () => Navigator.of(context).maybePop(),
          ),
        ),
        body: Column(
          children: [
            _StepHeader(
              current: _step,
              labels: [for (final k in _stepKeys) S.t(context, k)],
            ),
            Expanded(
              child: IndexedStack(
                index: _step,
                children: [
                  _scroll(StepCategory(draft: _draft, onChanged: _refresh)),
                  _scroll(StepDetails(
                    draft: _draft,
                    formKey: _detailsKey,
                    onChanged: _refresh,
                  )),
                  _scroll(StepInfo(
                    draft: _draft,
                    formKey: _infoKey,
                    onChanged: _refresh,
                  )),
                  _scroll(StepPhotos(
                    draft: _draft,
                    onPickGallery: () => _pick(ImageSource.gallery),
                    onPickCamera: () => _pick(ImageSource.camera),
                    onRemove: _removePhoto,
                    onMakeCover: _makeCover,
                  )),
                ],
              ),
            ),
            _bottomBar(context),
          ],
        ),
      ),
    );
  }

  Widget _scroll(Widget child) => SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        child: child,
      );

  Widget _bottomBar(BuildContext context) {
    return Material(
      color: Colors.white,
      elevation: 8,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          child: Row(
            children: [
              if (_step > _firstStep) ...[
                Expanded(
                  child: OutlinedButton(
                    onPressed: _submitting ? null : _back,
                    child: Text(S.t(context, 'back')),
                  ),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                flex: 2,
                child: FilledButton(
                  onPressed: _submitting ? null : _next,
                  child: _submitting
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(S.t(context,
                          _isLast ? (_isEditing ? 'save_changes' : 'publish_now') : 'next')),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// En-tête : 4 pastilles numérotées reliées + barre de progression.
class _StepHeader extends StatelessWidget {
  const _StepHeader({required this.current, required this.labels});

  final int current;
  final List<String> labels;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++) ...[
            Expanded(
              child: Column(
                children: [
                  CircleAvatar(
                    radius: 15,
                    backgroundColor: i <= current ? scheme.primary : scheme.surfaceContainerHighest,
                    child: i < current
                        ? Icon(Icons.check_rounded, size: 18, color: scheme.onPrimary)
                        : Text(
                            '${i + 1}',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: i == current ? scheme.onPrimary : scheme.outline,
                            ),
                          ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    labels[i],
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          fontWeight: i == current ? FontWeight.w800 : FontWeight.w500,
                          color: i <= current ? scheme.primary : scheme.outline,
                        ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
