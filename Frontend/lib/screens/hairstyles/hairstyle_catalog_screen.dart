import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../models/hairstyle.dart';
import '../../services/auth_exception.dart';
import '../../services/customer_api_client.dart';
import '../../widgets/hairstyle_photo.dart';

const _faceShapes = {
  'oval': 'Oval',
  'round': 'Bulat',
  'square': 'Persegi',
  'heart': 'Hati',
  'oblong': 'Lonjong',
  'diamond': 'Diamond',
};

const _hairTypes = {
  'straight': 'Lurus',
  'wavy': 'Bergelombang',
  'curly': 'Keriting',
  'coily': 'Ikal rapat',
};

class HairstyleCatalogScreen extends StatefulWidget {
  const HairstyleCatalogScreen({
    super.key,
    required this.customerApiClient,
  });

  final CustomerApiClient customerApiClient;

  @override
  State<HairstyleCatalogScreen> createState() =>
      _HairstyleCatalogScreenState();
}

class _HairstyleCatalogScreenState extends State<HairstyleCatalogScreen> {
  final _recommendationFormKey = GlobalKey<FormState>();
  late Future<List<Hairstyle>> _hairstyles;
  Hairstyle? _selectedHairstyle;
  String? _faceShape;
  String? _hairType;
  bool _isShowingRecommendations = false;

  @override
  void initState() {
    super.initState();
    _hairstyles = widget.customerApiClient.getHairstyles();
  }

  void _retry() {
    setState(() {
      _hairstyles = _isShowingRecommendations
          ? widget.customerApiClient.getHairstyleRecommendations(
              faceShape: _faceShape!,
              hairType: _hairType!,
            )
          : widget.customerApiClient.getHairstyles();
    });
  }

  void _loadRecommendations() {
    if (!_recommendationFormKey.currentState!.validate()) return;
    setState(() {
      _isShowingRecommendations = true;
      _hairstyles = widget.customerApiClient.getHairstyleRecommendations(
        faceShape: _faceShape!,
        hairType: _hairType!,
      );
    });
  }

  void _showAllHairstyles() {
    setState(() {
      _isShowingRecommendations = false;
      _hairstyles = widget.customerApiClient.getHairstyles();
    });
  }

  void _openDetails(Hairstyle hairstyle) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => HairstyleDetailScreen(
          hairstyle: hairstyle,
          onSelect: _selectedHairstyle?.id == hairstyle.id
              ? null
              : () {
                  setState(() => _selectedHairstyle = hairstyle);
                  Navigator.of(context).pop();
                },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.coolGrey,
      appBar: AppBar(
        title: const Text('Referensi gaya rambut'),
        backgroundColor: AppColors.pureWhite,
      ),
      body: FutureBuilder<List<Hairstyle>>(
        future: _hairstyles,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(
              child: CircularProgressIndicator(color: AppColors.midnightNavy),
            );
          }
          if (snapshot.hasError) {
            return _buildError(snapshot.error);
          }

          final hairstyles = snapshot.data!;
          if (hairstyles.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Belum ada gaya rambut yang sesuai. Coba kriteria lain '
                  'atau lihat seluruh katalog.',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Temukan gaya yang Anda suka',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        color: AppColors.midnightNavy,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Pilih foto sebagai referensi untuk Anda tunjukkan ke barber.',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: AppColors.royalNavy,
                      ),
                    ),
                    if (_selectedHairstyle case final selected?) ...[
                      const SizedBox(height: 12),
                      _SelectedHairstyleBanner(
                        hairstyle: selected,
                        onClear: () {
                          setState(() => _selectedHairstyle = null);
                        },
                      ),
                    ],
                  ],
                ),
              ),
              _buildRecommendationPanel(context),
              Expanded(
                child: GridView.builder(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                  gridDelegate:
                      const SliverGridDelegateWithMaxCrossAxisExtent(
                        maxCrossAxisExtent: 380,
                        mainAxisExtent: 440,
                        crossAxisSpacing: 16,
                        mainAxisSpacing: 16,
                      ),
                  itemCount: hairstyles.length,
                  itemBuilder: (context, index) {
                    final hairstyle = hairstyles[index];
                    return _HairstyleCard(
                      hairstyle: hairstyle,
                      isSelected: _selectedHairstyle?.id == hairstyle.id,
                      onSelect: () {
                        setState(() {
                          _selectedHairstyle = hairstyle;
                        });
                      },
                      onDetails: () => _openDetails(hairstyle),
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildRecommendationPanel(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Card(
        color: AppColors.pureWhite,
        child: ExpansionTile(
          leading: const Icon(
            Icons.auto_awesome_outlined,
            color: AppColors.oceanBlue,
          ),
          title: const Text('Rekomendasi gaya rambut'),
          subtitle: Text(
            _isShowingRecommendations
                ? 'Hasil untuk ${_faceShapes[_faceShape]} · ${_hairTypes[_hairType]}'
                : 'Sesuaikan dengan bentuk wajah dan jenis rambut',
          ),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Form(
                key: _recommendationFormKey,
                child: Column(
                  children: [
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final faceField = DropdownButtonFormField<String>(
                          initialValue: _faceShape,
                          decoration: const InputDecoration(
                            labelText: 'Bentuk wajah',
                          ),
                          items: _faceShapes.entries
                              .map(
                                (entry) => DropdownMenuItem(
                                  value: entry.key,
                                  child: Text(entry.value),
                                ),
                              )
                              .toList(growable: false),
                          validator: (value) => value == null
                              ? 'Pilih bentuk wajah.'
                              : null,
                          onChanged: (value) =>
                              setState(() => _faceShape = value),
                        );
                        final hairField = DropdownButtonFormField<String>(
                          initialValue: _hairType,
                          decoration: const InputDecoration(
                            labelText: 'Jenis rambut',
                          ),
                          items: _hairTypes.entries
                              .map(
                                (entry) => DropdownMenuItem(
                                  value: entry.key,
                                  child: Text(entry.value),
                                ),
                              )
                              .toList(growable: false),
                          validator: (value) =>
                              value == null ? 'Pilih jenis rambut.' : null,
                          onChanged: (value) =>
                              setState(() => _hairType = value),
                        );
                        if (constraints.maxWidth >= 560) {
                          return Row(
                            children: [
                              Expanded(child: faceField),
                              const SizedBox(width: 12),
                              Expanded(child: hairField),
                            ],
                          );
                        }
                        return Column(
                          children: [
                            faceField,
                            const SizedBox(height: 8),
                            hairField,
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      alignment: WrapAlignment.end,
                      children: [
                        if (_isShowingRecommendations)
                          TextButton(
                            onPressed: _showAllHairstyles,
                            child: const Text('Lihat seluruh katalog'),
                          ),
                        FilledButton.icon(
                          onPressed: _loadRecommendations,
                          icon: const Icon(Icons.search_rounded),
                          label: const Text('Cari rekomendasi'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildError(Object? error) {
    final message = error is AuthException
        ? error.message
        : 'Katalog gaya rambut tidak dapat dimuat. Coba lagi.';
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            ElevatedButton(onPressed: _retry, child: const Text('Coba lagi')),
          ],
        ),
      ),
    );
  }
}

class _SelectedHairstyleBanner extends StatelessWidget {
  const _SelectedHairstyleBanner({
    required this.hairstyle,
    required this.onClear,
  });

  final Hairstyle hairstyle;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.softBlueGrey,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'Referensi dipilih: ${hairstyle.name}. Pilihan ini hanya untuk '
              'halaman ini dan tidak ditambahkan ke reservasi.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: AppColors.midnightNavy,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          TextButton.icon(
            onPressed: onClear,
            icon: const Icon(Icons.close, size: 18),
            label: const Text('Batalkan'),
          ),
        ],
      ),
    );
  }
}

class _HairstyleCard extends StatelessWidget {
  const _HairstyleCard({
    required this.hairstyle,
    required this.isSelected,
    required this.onSelect,
    required this.onDetails,
  });

  final Hairstyle hairstyle;
  final bool isSelected;
  final VoidCallback onSelect;
  final VoidCallback onDetails;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      color: AppColors.pureWhite,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          HairstylePhoto(
            imageUrl: hairstyle.imageUrl,
            hairstyleName: hairstyle.name,
            height: 184,
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 13, 16, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    hairstyle.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: AppColors.midnightNavy,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    hairstyle.description?.trim().isNotEmpty == true
                        ? hairstyle.description!
                        : 'Tidak ada deskripsi untuk gaya ini.',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: AppColors.royalNavy,
                    ),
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
                        child: TextButton.icon(
                          onPressed: onDetails,
                          icon: const Icon(Icons.open_in_new_rounded),
                          label: const Text('Detail'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: isSelected ? null : onSelect,
                          icon: Icon(
                            isSelected
                                ? Icons.check_circle_outline_rounded
                                : Icons.check_rounded,
                          ),
                          label: Text(isSelected ? 'Dipilih' : 'Pilih gaya'),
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

class _CategoryChip extends StatelessWidget {
  const _CategoryChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Chip(
      label: Text(label),
      labelStyle: Theme.of(context).textTheme.labelSmall?.copyWith(
        color: AppColors.royalNavy,
      ),
      backgroundColor: AppColors.coolGrey,
      visualDensity: VisualDensity.compact,
      padding: EdgeInsets.zero,
      side: BorderSide.none,
    );
  }
}

class HairstyleDetailScreen extends StatelessWidget {
  const HairstyleDetailScreen({
    super.key,
    required this.hairstyle,
    this.onSelect,
  });

  final Hairstyle hairstyle;
  final VoidCallback? onSelect;

  @override
  Widget build(BuildContext context) {
    final selected = onSelect == null;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Detail gaya rambut'),
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.deepNavy,
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 820),
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: HairstylePhoto(
                  imageUrl: hairstyle.imageUrl,
                  hairstyleName: hairstyle.name,
                  height: MediaQuery.sizeOf(context).width >= 860 ? 420 : 260,
                ),
              ),
              const SizedBox(height: 20),
              Text(
                hairstyle.name,
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  color: AppColors.deepNavy,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                hairstyle.description?.trim().isNotEmpty == true
                    ? hairstyle.description!
                    : 'Deskripsi belum tersedia.',
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                  color: AppColors.textSecondary,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _CategoryChip(label: hairstyle.faceShapeLabel),
                  _CategoryChip(label: hairstyle.hairTypeLabel),
                ],
              ),
              if (onSelect != null) ...[
                const SizedBox(height: 24),
                FilledButton.icon(
                  onPressed: selected ? null : onSelect,
                  icon: const Icon(Icons.check_rounded),
                  label: Text(selected ? 'Dipilih' : 'Pilih sebagai referensi'),
                ),
                const SizedBox(height: 8),
                Text(
                  'Pilihan ini hanya sebagai referensi dan tidak mengubah '
                  'reservasi.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
