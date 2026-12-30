import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/ruangan.dart';
import '../../providers/ruangan_provider.dart';
import '../../theme/app_theme.dart';
import '../../utils/format.dart';

class RuanganScreen extends StatelessWidget {
  const RuanganScreen({super.key, required this.onOpen});

  final ValueChanged<Ruangan> onOpen;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<RuanganProvider>();

    return RefreshIndicator(
      onRefresh: provider.load,
      color: AppColors.brightPurple,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppTheme.edgePadding,
          AppTheme.edgePadding,
          AppTheme.edgePadding,
          24,
        ),
        children: [
          const Text(
            'Ruangan',
            style: TextStyle(
              fontFamily: 'Gilroy',
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: AppColors.textHeading,
              height: 1.2,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Temukan ruang belajar dan kerja yang sesuai',
            style: TextStyle(
              fontFamily: 'Gilroy',
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: AppColors.text,
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            decoration: const InputDecoration(
              hintText: 'Cari nama atau fasilitas ruangan',
              prefixIcon: Icon(Icons.search, size: 20),
              isDense: true,
            ),
            onChanged: provider.setSearch,
          ),
          const SizedBox(height: 12),
          _FilterPanel(provider: provider),
          const SizedBox(height: 16),
          _content(context, provider),
        ],
      ),
    );
  }

  Widget _content(BuildContext context, RuanganProvider provider) {
    switch (provider.status) {
      case RuanganStatus.loading:
        return const _LoadingState();
      case RuanganStatus.error:
        return _ErrorState(
          message: provider.errorMessage ?? 'Gagal memuat daftar ruangan.',
          onRetry: provider.load,
        );
      case RuanganStatus.ready:
        final rooms = provider.filteredRooms;
        if (rooms.isEmpty) {
          return _EmptyState(
            hasFilter: provider.hasActiveFilters,
            onReset: provider.resetFilters,
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '${rooms.length} ruangan',
              style: const TextStyle(
                fontFamily: 'Gilroy',
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.text,
              ),
            ),
            const SizedBox(height: 10),
            ...rooms.map(
              (room) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _RuanganCard(room: room, onOpen: onOpen),
              ),
            ),
          ],
        );
    }
  }
}

class _FilterPanel extends StatelessWidget {
  const _FilterPanel({required this.provider});

  final RuanganProvider provider;

  @override
  Widget build(BuildContext context) {
    final categories = provider.kategoriOptions;
    final facilities = provider.fasilitasOptions;
    final maxKapasitas = provider.kapasitasSliderMax;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(AppTheme.radius),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Filter',
                  style: TextStyle(
                    fontFamily: 'Gilroy',
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textHeading,
                  ),
                ),
              ),
              if (provider.hasActiveFilters)
                InkWell(
                  onTap: provider.resetFilters,
                  borderRadius: BorderRadius.circular(8),
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 4, vertical: 10),
                    child: Text(
                      'Reset',
                      style: TextStyle(
                        fontFamily: 'Gilroy',
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.brightPurple,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          if (categories.length > 1)
            SizedBox(
              height: 36,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: categories.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (_, index) {
                  final item = categories[index];
                  final selected = provider.kategori == item;
                  return ChoiceChip(
                    label: Text(item),
                    selected: selected,
                    showCheckmark: false,
                    onSelected: (_) => provider.setKategori(item),
                    labelStyle: TextStyle(
                      fontFamily: 'Gilroy',
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: selected ? AppColors.white : AppColors.text,
                    ),
                    selectedColor: AppColors.brightPurple,
                    backgroundColor: AppColors.thinPurple,
                    side: BorderSide.none,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                  );
                },
              ),
            ),
          const SizedBox(height: 12),
          Text(
            'Kapasitas: ${provider.kapasitasMin}–${provider.kapasitasMax} orang',
            style: const TextStyle(
              fontFamily: 'Gilroy',
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.textHeading,
            ),
          ),
          if (maxKapasitas > RuanganProvider.kapasitasMinAbsolut)
            RangeSlider(
              values: RangeValues(
                provider.kapasitasMin.toDouble(),
                provider.kapasitasMax.toDouble(),
              ),
              min: RuanganProvider.kapasitasMinAbsolut.toDouble(),
              max: maxKapasitas.toDouble(),
              divisions: maxKapasitas - RuanganProvider.kapasitasMinAbsolut,
              activeColor: AppColors.brightPurple,
              onChanged: (values) {
                provider.setKapasitasMin(values.start.round());
                provider.setKapasitasMax(values.end.round());
              },
            ),
          if (facilities.isNotEmpty) ...[
            const SizedBox(height: 4),
            const Text(
              'Fasilitas',
              style: TextStyle(
                fontFamily: 'Gilroy',
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.textHeading,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: facilities.map((item) {
                final selected = provider.selectedFasilitas.contains(item);
                return FilterChip(
                  label: Text(item),
                  selected: selected,
                  showCheckmark: false,
                  onSelected: (_) => provider.toggleFasilitas(item),
                  labelStyle: TextStyle(
                    fontFamily: 'Gilroy',
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: selected ? AppColors.white : AppColors.text,
                  ),
                  selectedColor: AppColors.brightPurple,
                  backgroundColor: AppColors.thinPurple,
                  side: BorderSide.none,
                  visualDensity: VisualDensity.compact,
                );
              }).toList(),
            ),
          ],
        ],
      ),
    );
  }
}

class _RuanganCard extends StatelessWidget {
  const _RuanganCard({required this.room, required this.onOpen});

  final Ruangan room;
  final ValueChanged<Ruangan> onOpen;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.white,
      borderRadius: BorderRadius.circular(AppTheme.radius),
      child: InkWell(
        onTap: () => onOpen(room),
        borderRadius: BorderRadius.circular(AppTheme.radius),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppTheme.radius),
            border: Border.all(color: AppColors.border),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: 140,
                child: room.imageUrl == null
                    ? const _RoomPlaceholder()
                    : Image.network(
                        room.imageUrl!,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) =>
                            const _RoomPlaceholder(),
                      ),
              ),
              Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            room.nama.isEmpty ? 'Ruangan' : room.nama,
                            style: const TextStyle(
                              fontFamily: 'Gilroy',
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textHeading,
                            ),
                          ),
                        ),
                        if (!room.isBookable)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.red50,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              room.statusLabel,
                              style: const TextStyle(
                                fontFamily: 'Gilroy',
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                color: AppColors.red600,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    if (room.jenisName.isNotEmpty)
                      Text(
                        room.jenisName,
                        style: const TextStyle(
                          fontFamily: 'Gilroy',
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: AppColors.text,
                        ),
                      ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Icon(
                          Icons.people_outline,
                          size: 15,
                          color: AppColors.text,
                        ),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            room.kapasitasLabel,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamily: 'Gilroy',
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: AppColors.text,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            '${formatRupiah(room.harga)}/jam',
                            textAlign: TextAlign.right,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamily: 'Gilroy',
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: AppColors.brightPurple,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RoomPlaceholder extends StatelessWidget {
  const _RoomPlaceholder();

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.thinPurple,
      alignment: Alignment.center,
      child: const Icon(
        Icons.meeting_room_outlined,
        size: 40,
        color: AppColors.lightPurple,
      ),
    );
  }
}

class _LoadingState extends StatelessWidget {
  const _LoadingState();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _GreyBox(height: 56),
        const SizedBox(height: 12),
        _GreyBox(height: 190),
        const SizedBox(height: 12),
        _GreyBox(height: 190),
      ],
    );
  }
}

class _GreyBox extends StatelessWidget {
  const _GreyBox({required this.height});

  final double height;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      decoration: BoxDecoration(
        color: const Color(0xFFE8E8EE),
        borderRadius: BorderRadius.circular(AppTheme.radius),
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message, required this.onRetry});

  final String message;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 28),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(AppTheme.radius),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: 'Gilroy',
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: AppColors.text,
            ),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: onRetry,
            child: const Text('Coba lagi'),
          ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.hasFilter, required this.onReset});

  final bool hasFilter;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 28),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(AppTheme.radius),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          Text(
            hasFilter
                ? 'Tidak ada ruangan yang cocok'
                : 'Belum ada ruangan',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: 'Gilroy',
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: AppColors.textHeading,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            hasFilter
                ? 'Coba ubah atau reset filter pencarianmu.'
                : 'Ruangan akan tampil di sini setelah tersedia.',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: 'Gilroy',
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: AppColors.text,
            ),
          ),
          if (hasFilter) ...[
            const SizedBox(height: 16),
            OutlinedButton(
              onPressed: onReset,
              child: const Text('Reset filter'),
            ),
          ],
        ],
      ),
    );
  }
}
