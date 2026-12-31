import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/transaksi_riwayat.dart';
import '../../providers/riwayat_transaksi_provider.dart';
import '../../theme/app_theme.dart';
import '../../utils/format.dart';
import '../../widgets/jenis_badge.dart';
import '../../widgets/pembayaran/payment_components.dart';
import '../../widgets/status_badge.dart';

class RiwayatTransaksiScreen extends StatefulWidget {
  const RiwayatTransaksiScreen({
    super.key,
    required this.onOpenPesanan,
  });

  final FutureOr<void> Function(TransaksiRiwayat) onOpenPesanan;

  @override
  State<RiwayatTransaksiScreen> createState() => _RiwayatTransaksiScreenState();
}

class _RiwayatTransaksiScreenState extends State<RiwayatTransaksiScreen> {
  late final TextEditingController _searchController;
  String? _openingId;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController(
      text: context.read<RiwayatTransaksiProvider>().searchQuery,
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _resetFilters(RiwayatTransaksiProvider provider) {
    _searchController.clear();
    provider.resetFilters();
  }

  Future<void> _handleOpenPesanan(TransaksiRiwayat item) async {
    if (_openingId != null) return;
    setState(() => _openingId = item.id);
    try {
      await widget.onOpenPesanan(item);
    } finally {
      if (mounted) {
        setState(() => _openingId = null);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<RiwayatTransaksiProvider>();

    return Scaffold(
      backgroundColor: AppColors.thinPurple,
      appBar: AppBar(title: const Text('Riwayat Transaksi')),
      body: RefreshIndicator(
        onRefresh: provider.load,
        color: AppColors.brightPurple,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(
            AppTheme.edgePadding,
            12,
            AppTheme.edgePadding,
            24,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Pantau seluruh transaksi booking ruangan dan MeeFood kamu di sini',
                style: TextStyle(
                  fontFamily: 'Gilroy',
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: AppColors.text,
                ),
              ),
              const SizedBox(height: 14),
              _buildBody(provider),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBody(RiwayatTransaksiProvider provider) {
    switch (provider.status) {
      case RiwayatTransaksiStatus.loading:
        return const _LoadingState();
      case RiwayatTransaksiStatus.error:
        return PaymentCard(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Column(
              children: [
                Text(
                  provider.errorMessage ?? 'Gagal memuat riwayat transaksi.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontFamily: 'Gilroy',
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: AppColors.text,
                  ),
                ),
                const SizedBox(height: 14),
                FilledButton(
                  onPressed: provider.load,
                  child: const Text('Coba lagi'),
                ),
              ],
            ),
          ),
        );
      case RiwayatTransaksiStatus.ready:
        final filtered = provider.filteredItems;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _SummaryRow(
              total: provider.totalCount,
              berhasil: provider.berhasilCount,
              menunggu: provider.menungguCount,
            ),
            const SizedBox(height: 14),
            TextField(
              key: const Key('transaksi-search-field'),
              controller: _searchController,
              decoration: const InputDecoration(
                hintText: 'Cari kode transaksi atau ruangan',
                prefixIcon: Icon(Icons.search, size: 20),
                isDense: true,
              ),
              onChanged: provider.setSearchQuery,
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 36,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (var i = 0;
                        i < RiwayatTransaksiProvider.filterOptions.length;
                        i++) ...[
                      if (i > 0) const SizedBox(width: 8),
                      _filterChip(
                        provider,
                        RiwayatTransaksiProvider.filterOptions[i],
                      ),
                    ],
                    if (provider.hasFilters) ...[
                      const SizedBox(width: 8),
                      ActionChip(
                        key: const Key('transaksi-reset-chip'),
                        label: const Text('Reset'),
                        avatar: const Icon(
                          Icons.refresh,
                          size: 16,
                          color: AppColors.primary,
                        ),
                        onPressed: () => _resetFilters(provider),
                        labelStyle: const TextStyle(
                          fontFamily: 'Gilroy',
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppColors.primary,
                        ),
                        backgroundColor: AppColors.white,
                        side: const BorderSide(color: AppColors.border),
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            if (filtered.isEmpty)
              PaymentCard(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 20),
                  child: Column(
                    children: [
                      const Icon(
                        Icons.receipt_long_outlined,
                        size: 40,
                        color: AppColors.text,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        provider.items.isEmpty
                            ? 'Belum ada transaksi.'
                            : 'Transaksi tidak ditemukan',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontFamily: 'Gilroy',
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textHeading,
                        ),
                      ),
                      if (provider.hasFilters) ...[
                        const SizedBox(height: 12),
                        OutlinedButton(
                          key: const Key('transaksi-empty-reset-button'),
                          onPressed: () => _resetFilters(provider),
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 40),
                            padding: const EdgeInsets.symmetric(horizontal: 18),
                          ),
                          child: const Text('Reset filter'),
                        ),
                      ],
                    ],
                  ),
                ),
              )
            else
              for (var i = 0; i < filtered.length; i++) ...[
                _TransaksiCard(
                  item: filtered[i],
                  opening: _openingId == filtered[i].id,
                  disableAll: _openingId != null,
                  onOpenPesanan: () =>
                      unawaited(_handleOpenPesanan(filtered[i])),
                ),
                if (i < filtered.length - 1) const SizedBox(height: 12),
              ],
          ],
        );
    }
  }

  Widget _filterChip(RiwayatTransaksiProvider provider, String option) {
    final selected = provider.selectedFilter == option;
    return ChoiceChip(
      key: Key('transaksi-filter-$option'),
      label: Text(option),
      selected: selected,
      showCheckmark: false,
      onSelected: (_) => provider.setFilter(option),
      labelStyle: TextStyle(
        fontFamily: 'Gilroy',
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: selected ? AppColors.white : AppColors.text,
      ),
      selectedColor: AppColors.brightPurple,
      backgroundColor: AppColors.white,
      side: BorderSide(
        color: selected ? AppColors.brightPurple : AppColors.border,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 10),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.total,
    required this.berhasil,
    required this.menunggu,
  });

  final int total;
  final int berhasil;
  final int menunggu;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(AppTheme.radius),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          _SummaryCell(label: 'Total', value: '$total'),
          _SummaryDivider(),
          _SummaryCell(
            label: 'Berhasil',
            value: '$berhasil',
            color: AppColors.emerald700,
          ),
          _SummaryDivider(),
          _SummaryCell(
            label: 'Menunggu',
            value: '$menunggu',
            color: AppColors.amber700,
          ),
        ],
      ),
    );
  }
}

class _SummaryDivider extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 30,
      color: AppColors.border,
    );
  }
}

class _SummaryCell extends StatelessWidget {
  const _SummaryCell({
    required this.label,
    required this.value,
    this.color = AppColors.textHeading,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              fontFamily: 'Gilroy',
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontFamily: 'Gilroy',
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: AppColors.text,
            ),
          ),
        ],
      ),
    );
  }
}

class _TransaksiCard extends StatelessWidget {
  const _TransaksiCard({
    required this.item,
    required this.opening,
    required this.disableAll,
    required this.onOpenPesanan,
  });

  final TransaksiRiwayat item;
  final bool opening;
  final bool disableAll;
  final VoidCallback onOpenPesanan;

  String get _normalizedStatus =>
      item.status == 'Kedaluwarsa' ? 'Kadaluwarsa' : item.status;

  String? get _subtitle {
    if (item.booking != null && item.booking!.ruangan.isNotEmpty) {
      return item.booking!.ruangan;
    }
    if (item.pesanan != null && item.pesanan!.kode.isNotEmpty) {
      return 'Pesanan ${item.pesanan!.kode} • Meja ${item.pesanan!.meja}';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final canOpen = item.isTiket || item.isMeeFood;
    final subtitle = _subtitle;

    return PaymentCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.id,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'Gilroy',
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textHeading,
                      ),
                    ),
                    const SizedBox(height: 6),
                    JenisBadge(jenis: item.jenis),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              StatusBadge(status: _normalizedStatus, variant: 'user-tiket'),
            ],
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 10),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: 'Gilroy',
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.textHeading,
              ),
            ),
          ],
          const SizedBox(height: 6),
          Text(
            '${formatTanggal(item.tanggal)} • ${item.metode}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontFamily: 'Gilroy',
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: AppColors.text,
            ),
          ),
          const Divider(height: 20),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Total',
                      style: TextStyle(
                        fontFamily: 'Gilroy',
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: AppColors.text,
                      ),
                    ),
                    Text(
                      formatRupiah(item.total),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'Gilroy',
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppColors.brightPurple,
                      ),
                    ),
                  ],
                ),
              ),
              if (canOpen)
                OutlinedButton(
                  key: Key('lihat-pesanan-${item.id}'),
                  onPressed: disableAll ? null : onOpenPesanan,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 36),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: Text(opening ? 'Memuat...' : 'Lihat Pesanan'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LoadingState extends StatelessWidget {
  const _LoadingState();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: const [
        _GreyBox(height: 70),
        SizedBox(height: 14),
        _GreyBox(height: 44),
        SizedBox(height: 14),
        _GreyBox(height: 140),
        SizedBox(height: 12),
        _GreyBox(height: 140),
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
