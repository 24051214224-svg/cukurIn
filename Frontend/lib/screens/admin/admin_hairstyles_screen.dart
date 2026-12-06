import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/theme/app_design_tokens.dart';
import '../../models/hairstyle.dart';
import '../../services/auth_exception.dart';
import '../../services/customer_api_client.dart';
import '../../services/customer_api_exception.dart';
import '../../widgets/hairstyle_photo.dart';

const _faceShapeOptions = {
  'oval': 'Oval',
  'round': 'Bulat',
  'square': 'Persegi',
  'heart': 'Hati',
  'oblong': 'Lonjong',
  'diamond': 'Diamond',
  'all': 'Semua bentuk wajah',
};

const _hairTypeOptions = {
  'straight': 'Lurus',
  'wavy': 'Bergelombang',
  'curly': 'Keriting',
  'coily': 'Ikal rapat',
  'all': 'Semua jenis rambut',
};

class AdminHairstylesScreen extends StatefulWidget {
  const AdminHairstylesScreen({super.key, required this.apiClient});

  final CustomerApiClient apiClient;

  @override
  State<AdminHairstylesScreen> createState() => _AdminHairstylesScreenState();
}

class _AdminHairstylesScreenState extends State<AdminHairstylesScreen> {
  late Future<List<Hairstyle>> _hairstyles;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _hairstyles = widget.apiClient.getHairstyles();
  }

  Future<void> _reload() async {
    final request = widget.apiClient.getHairstyles();
    setState(() {
      _hairstyles = request;
    });
    await request;
  }

  Future<void> _editHairstyle([Hairstyle? hairstyle]) async {
    final payload = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => _HairstyleFormDialog(hairstyle: hairstyle),
    );
    if (payload == null || !mounted) return;

    setState(() => _isSaving = true);
    try {
      if (hairstyle == null) {
        await widget.apiClient.createHairstyle(payload);
      } else {
        await widget.apiClient.updateHairstyle(hairstyle.id, payload);
      }
      if (!mounted) return;
      _showMessage(
        hairstyle == null
            ? 'Gaya rambut berhasil ditambahkan.'
            : 'Gaya rambut berhasil diperbarui.',
      );
      final request = widget.apiClient.getHairstyles();
      setState(() {
        _hairstyles = request;
      });
    } catch (error) {
      debugPrint('Save hairstyle failed: $error');
      if (mounted) _showMessage(_errorMessage(error));
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _deleteHairstyle(Hairstyle hairstyle) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus gaya rambut dari katalog?'),
        content: Text(
          '${hairstyle.name} tidak lagi ditampilkan kepada pelanggan. '
          'Data tetap tersimpan dan dapat diaktifkan kembali.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Kembali'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Hapus dari katalog'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() => _isSaving = true);
    try {
      await widget.apiClient.deleteHairstyle(hairstyle.id);
      if (!mounted) return;
      _showMessage('Gaya rambut dihapus dari katalog.');
      final request = widget.apiClient.getHairstyles();
      setState(() {
        _hairstyles = request;
      });
    } catch (error) {
      debugPrint('Delete hairstyle failed: $error');
      if (mounted) _showMessage(_errorMessage(error));
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _setActive(Hairstyle hairstyle, bool isActive) async {
    setState(() => _isSaving = true);
    try {
      await widget.apiClient.updateHairstyle(hairstyle.id, {
        'hairstyle_name': hairstyle.name,
        'description': hairstyle.description,
        'image_url': hairstyle.imageUrl,
        'face_shape': hairstyle.faceShape,
        'hair_type': hairstyle.hairType,
        'is_active': isActive,
      });
      if (!mounted) return;
      _showMessage('Gaya rambut diaktifkan kembali.');
      final request = widget.apiClient.getHairstyles();
      setState(() {
        _hairstyles = request;
      });
    } catch (error) {
      debugPrint('Update hairstyle status failed: $error');
      if (mounted) _showMessage(_errorMessage(error));
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  String _errorMessage(Object error) {
    if (error is AuthException) return error.message;
    if (error is CustomerApiException) return error.message;
    return 'Perubahan katalog gaya rambut gagal disimpan.';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Katalog gaya rambut'),
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.deepNavy,
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1200),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.all(AppSpacing.space20),
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  runSpacing: AppSpacing.space12,
                  children: [
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 600),
                      child: Text(
                        'Kelola gaya yang tampil di katalog dan rekomendasi '
                        'pelanggan.',
                        style: Theme.of(context).textTheme.bodyLarge
                            ?.copyWith(color: AppColors.textSecondary),
                      ),
                    ),
                    FilledButton.icon(
                      onPressed: _isSaving ? null : () => _editHairstyle(),
                      icon: const Icon(Icons.add_rounded),
                      label: const Text('Tambah gaya'),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: FutureBuilder<List<Hairstyle>>(
                  future: _hairstyles,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState != ConnectionState.done) {
                      return const Center(
                        child: CircularProgressIndicator(
                          color: AppColors.oceanBlue,
                        ),
                      );
                    }
                    if (snapshot.hasError) {
                      return _MessageState(
                        message: _errorMessage(snapshot.error!),
                        actionLabel: 'Coba lagi',
                        onAction: _reload,
                      );
                    }

                    final hairstyles = snapshot.data!;
                    if (hairstyles.isEmpty) {
                      return _MessageState(
                        message: 'Belum ada gaya rambut di katalog.',
                        actionLabel: 'Tambah gaya rambut',
                        onAction: () => _editHairstyle(),
                      );
                    }

                    return RefreshIndicator(
                      onRefresh: _reload,
                      child: GridView.builder(
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.space20,
                          0,
                          AppSpacing.space20,
                          AppSpacing.space24,
                        ),
                        gridDelegate:
                            const SliverGridDelegateWithMaxCrossAxisExtent(
                              maxCrossAxisExtent: 400,
                              mainAxisExtent: 410,
                              crossAxisSpacing: AppSpacing.space16,
                              mainAxisSpacing: AppSpacing.space16,
                            ),
                        itemCount: hairstyles.length,
                        itemBuilder: (context, index) => _AdminHairstyleCard(
                          hairstyle: hairstyles[index],
                          isSaving: _isSaving,
                          onEdit: () => _editHairstyle(hairstyles[index]),
                          onDelete: () => _deleteHairstyle(hairstyles[index]),
                          onActivate: () => _setActive(hairstyles[index], true),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AdminHairstyleCard extends StatelessWidget {
  const _AdminHairstyleCard({
    required this.hairstyle,
    required this.isSaving,
    required this.onEdit,
    required this.onDelete,
    required this.onActivate,
  });

  final Hairstyle hairstyle;
  final bool isSaving;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onActivate;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      color: AppColors.surface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          HairstylePhoto(
            imageUrl: hairstyle.imageUrl,
            hairstyleName: hairstyle.name,
            height: 150,
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.space16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          hairstyle.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(
                                color: AppColors.deepNavy,
                                fontWeight: FontWeight.bold,
                              ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      _ActiveBadge(isActive: hairstyle.isActive),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    hairstyle.description?.trim().isNotEmpty == true
                        ? hairstyle.description!
                        : 'Deskripsi belum tersedia.',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      _CategoryChip(label: hairstyle.faceShapeLabel),
                      _CategoryChip(label: hairstyle.hairTypeLabel),
                    ],
                  ),
                  const Spacer(),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: isSaving ? null : onEdit,
                          icon: const Icon(Icons.edit_outlined),
                          label: const Text('Edit'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: hairstyle.isActive
                            ? TextButton.icon(
                                onPressed: isSaving ? null : onDelete,
                                icon: const Icon(Icons.delete_outline_rounded),
                                label: const Text('Hapus'),
                              )
                            : FilledButton.icon(
                                onPressed: isSaving ? null : onActivate,
                                icon: const Icon(Icons.refresh_rounded),
                                label: const Text('Aktifkan'),
                              ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HairstyleFormDialog extends StatefulWidget {
  const _HairstyleFormDialog({this.hairstyle});

  final Hairstyle? hairstyle;

  @override
  State<_HairstyleFormDialog> createState() => _HairstyleFormDialogState();
}

class _HairstyleFormDialogState extends State<_HairstyleFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _imageUrlController;
  String? _faceShape;
  String? _hairType;
  late bool _isActive;

  @override
  void initState() {
    super.initState();
    final hairstyle = widget.hairstyle;
    _nameController = TextEditingController(text: hairstyle?.name ?? '');
    _descriptionController = TextEditingController(
      text: hairstyle?.description ?? '',
    );
    _imageUrlController = TextEditingController(
      text: hairstyle?.imageUrl ?? '',
    );
    _faceShape = hairstyle?.faceShape;
    _hairType = hairstyle?.hairType;
    _isActive = hairstyle?.isActive ?? true;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _imageUrlController.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    final payload = <String, dynamic>{
      'hairstyle_name': _nameController.text.trim(),
      'description': _descriptionController.text.trim().isEmpty
          ? null
          : _descriptionController.text.trim(),
      'image_url': _imageUrlController.text.trim().isEmpty
          ? null
          : _imageUrlController.text.trim(),
      'face_shape': _faceShape,
      'hair_type': _hairType,
    };
    if (widget.hairstyle != null) payload['is_active'] = _isActive;
    Navigator.pop(context, payload);
  }

  @override
  Widget build(BuildContext context) {
    final maxWidth = MediaQuery.sizeOf(context).width - 48;
    return AlertDialog(
      title: Text(
        widget.hairstyle == null ? 'Tambah gaya rambut' : 'Edit gaya rambut',
      ),
      content: SizedBox(
        width: maxWidth.clamp(0, 480).toDouble(),
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: _nameController,
                  autofocus: true,
                  maxLength: 100,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Nama gaya rambut',
                  ),
                  validator: (value) => value?.trim().isNotEmpty == true
                      ? null
                      : 'Nama gaya rambut wajib diisi.',
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _descriptionController,
                  maxLines: 3,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'Deskripsi',
                    alignLabelWithHint: true,
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _faceShape,
                  decoration: const InputDecoration(labelText: 'Bentuk wajah'),
                  items: _faceShapeOptions.entries
                      .map(
                        (entry) => DropdownMenuItem(
                          value: entry.key,
                          child: Text(entry.value),
                        ),
                      )
                      .toList(growable: false),
                  validator: (value) =>
                      value == null ? 'Pilih bentuk wajah.' : null,
                  onChanged: (value) => setState(() => _faceShape = value),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _hairType,
                  decoration: const InputDecoration(labelText: 'Jenis rambut'),
                  items: _hairTypeOptions.entries
                      .map(
                        (entry) => DropdownMenuItem(
                          value: entry.key,
                          child: Text(entry.value),
                        ),
                      )
                      .toList(growable: false),
                  validator: (value) =>
                      value == null ? 'Pilih jenis rambut.' : null,
                  onChanged: (value) => setState(() => _hairType = value),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _imageUrlController,
                  keyboardType: TextInputType.url,
                  autocorrect: false,
                  decoration: const InputDecoration(
                    labelText: 'URL foto (opsional)',
                    helperText:
                        'Gunakan tautan foto nyata yang boleh digunakan. '
                        'Upload file belum tersedia.',
                    alignLabelWithHint: true,
                  ),
                  validator: (value) {
                    final text = value?.trim() ?? '';
                    if (text.isEmpty) return null;
                    final uri = Uri.tryParse(text);
                    if (uri == null ||
                        !uri.hasAuthority ||
                        !{'http', 'https'}.contains(uri.scheme.toLowerCase())) {
                      return 'Masukkan URL foto HTTP atau HTTPS yang valid.';
                    }
                    return null;
                  },
                ),
                if (widget.hairstyle != null)
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Tampilkan di katalog customer'),
                    value: _isActive,
                    onChanged: (value) => setState(() => _isActive = value),
                  ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: _submit,
          child: Text(widget.hairstyle == null ? 'Tambah' : 'Simpan'),
        ),
      ],
    );
  }
}

class _ActiveBadge extends StatelessWidget {
  const _ActiveBadge({required this.isActive});

  final bool isActive;

  @override
  Widget build(BuildContext context) {
    final color = isActive ? AppColors.success : AppColors.textSecondary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: isActive ? AppColors.successSurface : AppColors.disabledSurface,
        borderRadius: BorderRadius.circular(AppRadii.badge),
      ),
      child: Text(
        isActive ? 'Aktif' : 'Nonaktif',
        style: Theme.of(context).textTheme.labelSmall
            ?.copyWith(color: color, fontWeight: FontWeight.w700),
      ),
    );
  }
}

class _CategoryChip extends StatelessWidget {
  const _CategoryChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Chip(
      label: Text(label),
      labelStyle: Theme.of(context).textTheme.labelSmall
          ?.copyWith(color: AppColors.textSecondary),
      backgroundColor: AppColors.softBlueGrey,
      visualDensity: VisualDensity.compact,
      padding: EdgeInsets.zero,
      side: BorderSide.none,
    );
  }
}

class _MessageState extends StatelessWidget {
  const _MessageState({
    required this.message,
    required this.actionLabel,
    required this.onAction,
  });

  final String message;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.space24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: AppSpacing.space16),
            FilledButton.tonal(onPressed: onAction, child: Text(actionLabel)),
          ],
        ),
      ),
    );
  }
}
