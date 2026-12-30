import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../models/booking.dart';
import '../../providers/tiket_provider.dart';
import '../../theme/app_theme.dart';
import '../../utils/format.dart';
import '../../widgets/pembayaran/payment_components.dart';
import '../../widgets/status_badge.dart';
import 'widgets/tiket_gagal_view.dart';

class TiketScreen extends StatefulWidget {
  const TiketScreen({
    super.key,
    required this.onSwitchToRuangan,
    required this.onOpenDetail,
    required this.onPayTicket,
    this.nowProvider,
  });

  final VoidCallback onSwitchToRuangan;
  final ValueChanged<Booking> onOpenDetail;
  final FutureOr<void> Function(Booking) onPayTicket;
  final DateTime Function()? nowProvider;

  @override
  State<TiketScreen> createState() => _TiketScreenState();
}

class _TiketScreenState extends State<TiketScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  late final TextEditingController _searchController;
  int _tabIndex = 0;
  String? _payingBookingId;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() {
      if (!_tabController.indexIsChanging && _tabIndex != _tabController.index) {
        setState(() => _tabIndex = _tabController.index);
      }
    });
    _searchController = TextEditingController(
      text: context.read<TiketProvider>().searchHistory,
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    _tabController.dispose();
    super.dispose();
  }

  void _switchTab(int index) {
    if (_tabController.index != index) {
      _tabController.animateTo(index);
    }
    if (_tabIndex != index) {
      setState(() => _tabIndex = index);
    }
  }

  Future<void> _handlePayTap(Booking booking) async {
    if (_payingBookingId != null) return;
    setState(() => _payingBookingId = booking.bookingId);
    try {
      await widget.onPayTicket(booking);
    } finally {
      if (mounted) {
        setState(() => _payingBookingId = null);
      }
    }
  }

  void _resetFilters(TiketProvider provider) {
    _searchController.clear();
    provider.resetHistoryFilters();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<TiketProvider>();
    final now = widget.nowProvider?.call() ?? provider.currentNow;

    return RefreshIndicator(
      onRefresh: provider.load,
      color: AppColors.brightPurple,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
          AppTheme.edgePadding,
          AppTheme.edgePadding,
          AppTheme.edgePadding,
          24,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Tiket',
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
              'Temukan tiket aktifmu di sini dan gunakan untuk check-in saat tiba di meeThink',
              style: TextStyle(
                fontFamily: 'Gilroy',
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: AppColors.text,
              ),
            ),
            const SizedBox(height: 16),
            _buildBody(provider, now),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(TiketProvider provider, DateTime now) {
    switch (provider.status) {
      case TiketLoadStatus.loading:
        return const _LoadingPlaceholder();
      case TiketLoadStatus.error:
        return _ErrorState(
          message: provider.errorMessage ?? 'Gagal memuat tiket.',
          onRetry: provider.load,
        );
      case TiketLoadStatus.ready:
        if (!provider.hasTickets) {
          return TiketGagalView(onReservasi: widget.onSwitchToRuangan);
        }

        final active = provider.activeTickets;
        final historyAll = provider.historyTickets;
        final historyFiltered = provider.filteredHistoryTickets;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: AppColors.white,
                borderRadius: BorderRadius.circular(AppTheme.radius),
                border: Border.all(color: AppColors.border),
              ),
              child: TabBar(
                controller: _tabController,
                onTap: (index) => setState(() => _tabIndex = index),
                indicator: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(9),
                ),
                indicatorSize: TabBarIndicatorSize.tab,
                dividerColor: Colors.transparent,
                labelColor: AppColors.white,
                unselectedLabelColor: AppColors.text,
                labelStyle: const TextStyle(
                  fontFamily: 'Gilroy',
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
                unselectedLabelStyle: const TextStyle(
                  fontFamily: 'Gilroy',
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
                tabs: const [
                  Tab(key: Key('tiket-tab-aktif'), text: 'Aktif', height: 40),
                  Tab(key: Key('tiket-tab-riwayat'), text: 'Riwayat', height: 40),
                ],
              ),
            ),
            const SizedBox(height: 14),
            if (_tabIndex == 0)
              _buildActiveTab(active, now)
            else
              _buildHistoryTab(provider, historyAll, historyFiltered, now),
          ],
        );
    }
  }

  Widget _buildActiveTab(List<Booking> active, DateTime now) {
    if (active.isEmpty) {
      return PaymentCard(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            children: [
              Image.asset(
                'assets/images/tiket-gagal.png',
                width: 160,
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => const Icon(
                  Icons.confirmation_number_outlined,
                  size: 56,
                  color: AppColors.text,
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'Kamu belum punya tiket aktif',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Gilroy',
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textHeading,
                ),
              ),
              const SizedBox(height: 14),
              FilledButton(
                key: const Key('tiket-aktif-pesan-button'),
                onPressed: widget.onSwitchToRuangan,
                child: const Text('Pesan ruangan'),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                key: const Key('tiket-aktif-lihat-riwayat-button'),
                onPressed: () => _switchTab(1),
                child: const Text('Lihat Riwayat'),
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < active.length; i++) ...[
          _ActiveTicketCard(
            booking: active[i],
            now: now,
            busyPay: _payingBookingId == active[i].bookingId,
            disableAllPay: _payingBookingId != null,
            onTap: () => widget.onOpenDetail(active[i]),
            onPay: () => unawaited(_handlePayTap(active[i])),
          ),
          if (i < active.length - 1) const SizedBox(height: 12),
        ],
      ],
    );
  }

  Widget _buildHistoryTab(
    TiketProvider provider,
    List<Booking> historyAll,
    List<Booking> historyFiltered,
    DateTime now,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          key: const Key('tiket-history-search'),
          controller: _searchController,
          decoration: const InputDecoration(
            hintText: 'Cari tiket, ruangan, atau nomor meja',
            prefixIcon: Icon(Icons.search, size: 20),
            isDense: true,
          ),
          onChanged: provider.setSearchHistory,
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 36,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (var i = 0;
                    i < TiketProvider.statusHistoryOptions.length;
                    i++) ...[
                  if (i > 0) const SizedBox(width: 8),
                  _statusChip(provider, TiketProvider.statusHistoryOptions[i]),
                ],
                if (provider.hasHistoryFilters) ...[
                  const SizedBox(width: 8),
                  ActionChip(
                    key: const Key('tiket-reset-filter-chip'),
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
        if (historyFiltered.isEmpty)
          PaymentCard(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Column(
                children: [
                  Image.asset(
                    'assets/images/tiket-kosong.png',
                    width: 160,
                    fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) => const Icon(
                      Icons.receipt_long_outlined,
                      size: 56,
                      color: AppColors.text,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    historyAll.isEmpty && !provider.hasHistoryFilters
                        ? 'Belum ada riwayat tiket'
                        : 'Tiket tidak ditemukan',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontFamily: 'Gilroy',
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textHeading,
                    ),
                  ),
                  if (provider.hasHistoryFilters) ...[
                    const SizedBox(height: 12),
                    OutlinedButton(
                      key: const Key('tiket-empty-reset-button'),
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
          for (var i = 0; i < historyFiltered.length; i++) ...[
            _HistoryTicketCard(
              booking: historyFiltered[i],
              now: now,
              onTap: () => widget.onOpenDetail(historyFiltered[i]),
            ),
            if (i < historyFiltered.length - 1) const SizedBox(height: 12),
          ],
      ],
    );
  }

  Widget _statusChip(TiketProvider provider, String option) {
    final selected = provider.statusHistory == option;
    return ChoiceChip(
      key: Key('tiket-status-$option'),
      label: Text(option),
      selected: selected,
      showCheckmark: false,
      onSelected: (_) => provider.setStatusHistory(option),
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

class _ActiveTicketCard extends StatelessWidget {
  const _ActiveTicketCard({
    required this.booking,
    required this.now,
    required this.busyPay,
    required this.disableAllPay,
    required this.onTap,
    required this.onPay,
  });

  final Booking booking;
  final DateTime now;
  final bool busyPay;
  final bool disableAllPay;
  final VoidCallback onTap;
  final VoidCallback onPay;

  @override
  Widget build(BuildContext context) {
    final effectiveStatus = booking.effectiveStatusAt(now);
    final isPending = effectiveStatus == 'Pending';
    final canShowQr = booking.canShowQrAt(now);
    final batasBayar = isPending ? formatBatasBayarWib(booking.expiresAt) : '';

    return Material(
      color: AppColors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.radius),
        side: const BorderSide(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            key: Key('active-ticket-${booking.bookingId}'),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _TicketQrThumb(
                    qrToken: booking.qrToken,
                    available: canShowQr,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    booking.ruangan,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontFamily: 'Gilroy',
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.textHeading,
                                      height: 1.25,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    booking.kursi,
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
                            ),
                            const SizedBox(width: 8),
                            StatusBadge(status: effectiveStatus),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${formatTanggal(booking.tanggalPenggunaan)} • ${booking.mulai} - ${booking.selesai}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontFamily: 'Gilroy',
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                  color: AppColors.text,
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
          if (isPending)
            Container(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
              decoration: const BoxDecoration(
                color: AppColors.thinPurple,
                border: Border(top: BorderSide(color: AppColors.border)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    batasBayar.isNotEmpty
                        ? batasBayar
                        : 'Selesaikan pembayaran agar QR check-in tersedia.',
                    style: const TextStyle(
                      fontFamily: 'Gilroy',
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: AppColors.text,
                    ),
                  ),
                  const SizedBox(height: 8),
                  FilledButton.icon(
                    key: Key('pay-ticket-${booking.bookingId}'),
                    onPressed: disableAllPay ? null : onPay,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(double.infinity, 40),
                    ),
                    icon: const Icon(Icons.wallet_outlined, size: 18),
                    label: Text(busyPay ? 'Memuat...' : 'Bayar Sekarang'),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _TicketQrThumb extends StatelessWidget {
  const _TicketQrThumb({
    required this.qrToken,
    required this.available,
  });

  final String qrToken;
  final bool available;

  @override
  Widget build(BuildContext context) {
    if (available && qrToken.isNotEmpty) {
      return Container(
        width: 54,
        height: 54,
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppColors.border),
        ),
        child: QrImageView(
          data: qrToken,
          version: QrVersions.auto,
          size: 46,
          backgroundColor: AppColors.white,
          eyeStyle: const QrEyeStyle(
            eyeShape: QrEyeShape.square,
            color: AppColors.textHeading,
          ),
          dataModuleStyle: const QrDataModuleStyle(
            dataModuleShape: QrDataModuleShape.square,
            color: AppColors.textHeading,
          ),
        ),
      );
    }

    return Semantics(
      label: 'QR belum tersedia',
      child: Container(
        width: 54,
        height: 54,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: AppColors.red50,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppColors.red500.withValues(alpha: 0.25)),
        ),
        child: const Icon(
          Icons.close,
          size: 24,
          color: AppColors.red600,
        ),
      ),
    );
  }
}

class _HistoryTicketCard extends StatelessWidget {
  const _HistoryTicketCard({
    required this.booking,
    required this.now,
    required this.onTap,
  });

  final Booking booking;
  final DateTime now;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final effectiveStatus = booking.effectiveStatusAt(now);
    final totalText = booking.grossAmount != null
        ? formatRupiah(booking.grossAmount!)
        : '-';

    return Material(
      color: AppColors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.radius),
        side: const BorderSide(color: AppColors.border),
      ),
      child: InkWell(
        key: Key('history-ticket-${booking.bookingId}'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppTheme.radius),
        child: Padding(
          padding: const EdgeInsets.all(14),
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
                          booking.ruangan,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: 'Gilroy',
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textHeading,
                            height: 1.25,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          booking.kursi,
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
                  ),
                  const SizedBox(width: 8),
                  StatusBadge(status: effectiveStatus),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 10,
                runSpacing: 4,
                children: [
                  Text(
                    booking.id,
                    style: const TextStyle(
                      fontFamily: 'Gilroy',
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.text,
                    ),
                  ),
                  Text(
                    '${formatTanggal(booking.tanggalPenggunaan)} • ${booking.mulai} - ${booking.selesai}',
                    style: const TextStyle(
                      fontFamily: 'Gilroy',
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: AppColors.text,
                    ),
                  ),
                ],
              ),
              const Divider(height: 18),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Total Harga',
                          style: TextStyle(
                            fontFamily: 'Gilroy',
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: AppColors.text,
                          ),
                        ),
                        Text(
                          totalText,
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
                  OutlinedButton(
                    key: Key('detail-ticket-${booking.bookingId}'),
                    onPressed: onTap,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 36),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: const Text('Detail'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LoadingPlaceholder extends StatelessWidget {
  const _LoadingPlaceholder();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _GreyBox(height: 48),
        const SizedBox(height: 14),
        _GreyBox(height: 132),
        const SizedBox(height: 12),
        _GreyBox(height: 132),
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
    return PaymentCard(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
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
      ),
    );
  }
}
