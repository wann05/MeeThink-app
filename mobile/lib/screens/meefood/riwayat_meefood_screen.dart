import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../main.dart';
import '../../models/meefood.dart';
import '../../providers/auth_provider.dart';
import '../../providers/meefood_provider.dart';
import '../../services/api_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/format.dart';
import '../../widgets/pembayaran/payment_components.dart';
import '../../widgets/status_badge.dart';
import '../auth/login_screen.dart';

class RiwayatMeeFoodScreen extends StatefulWidget {
  const RiwayatMeeFoodScreen({
    super.key,
    required this.onOpenDetail,
    required this.onOpenPembayaran,
    this.onSessionRejected,
    this.nowProvider,
    this.loadOnInit = true,
  });

  final ValueChanged<MeeFoodOrder> onOpenDetail;
  final ValueChanged<MeeFoodOrder> onOpenPembayaran;
  final VoidCallback? onSessionRejected;
  final DateTime Function()? nowProvider;
  final bool loadOnInit;

  @override
  State<RiwayatMeeFoodScreen> createState() => _RiwayatMeeFoodScreenState();
}

class _RiwayatMeeFoodScreenState extends State<RiwayatMeeFoodScreen> {
  late final TextEditingController _searchController;

  @override
  void initState() {
    super.initState();
    final provider = context.read<MeeFoodProvider>();
    _searchController = TextEditingController(text: provider.searchOrders);
    if (widget.loadOnInit) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_refreshOrders());
      });
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  AuthProvider? _resolveAuth() {
    try {
      return context.read<AuthProvider>();
    } on ProviderNotFoundException {
      return null;
    }
  }

  void _redirectToLogin() {
    if (!mounted) return;
    if (widget.onSessionRejected != null) {
      widget.onSessionRejected!();
      return;
    }

    final insideApp =
        context.findAncestorWidgetOfExactType<MeethinkApp>() != null;
    if (insideApp) {
      Navigator.of(context).popUntil((route) => route.isFirst);
      return;
    }

    final auth = _resolveAuth();
    if (auth != null) {
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute<void>(builder: (_) => const LoginScreen()),
        (route) => false,
      );
    }
  }

  Future<void> _refreshOrders() async {
    try {
      await context.read<MeeFoodProvider>().loadOrders();
    } on SessionRejectedException {
      _redirectToLogin();
    }
  }

  void _resetFilters(MeeFoodProvider provider) {
    _searchController.clear();
    provider.resetOrderFilters();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<MeeFoodProvider>();
    final now = widget.nowProvider?.call() ?? provider.currentNow;
    final filtered = provider.filteredOrders;

    return Scaffold(
      backgroundColor: AppColors.thinPurple,
      appBar: AppBar(title: const Text('Riwayat MeeFood')),
      body: RefreshIndicator(
        onRefresh: _refreshOrders,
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
              TextField(
                key: const Key('riwayat-search-field'),
                controller: _searchController,
                decoration: const InputDecoration(
                  hintText: 'Cari kode pesanan, nama, atau meja',
                  prefixIcon: Icon(Icons.search, size: 20),
                  isDense: true,
                ),
                onChanged: provider.setSearchOrders,
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 36,
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (var i = 0;
                          i < MeeFoodProvider.statusOrderOptions.length;
                          i++) ...[
                        if (i > 0) const SizedBox(width: 8),
                        _statusFilterChip(
                          provider,
                          MeeFoodProvider.statusOrderOptions[i],
                        ),
                      ],
                      if (provider.hasOrderFilters) ...[
                        const SizedBox(width: 8),
                        ActionChip(
                          key: const Key('riwayat-reset-filter-chip'),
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
              _buildBody(provider, filtered, now),
            ],
          ),
        ),
      ),
    );
  }

  Widget _statusFilterChip(MeeFoodProvider provider, String option) {
    final selected = provider.statusOrders == option;
    return ChoiceChip(
      key: Key('riwayat-status-$option'),
      label: Text(option),
      selected: selected,
      showCheckmark: false,
      onSelected: (_) => provider.setStatusOrders(option),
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

  Widget _buildBody(
    MeeFoodProvider provider,
    List<MeeFoodOrder> filtered,
    DateTime now,
  ) {
    if (provider.ordersLoading && provider.orders.isEmpty) {
      return const PaymentCard(
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: 28),
          child: Column(
            children: [
              SizedBox(
                width: 28,
                height: 28,
                child: CircularProgressIndicator(strokeWidth: 2.5),
              ),
              SizedBox(height: 12),
              Text(
                'Memuat pesanan...',
                style: TextStyle(
                  fontFamily: 'Gilroy',
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textHeading,
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (provider.ordersError != null && provider.orders.isEmpty) {
      return PaymentCard(
        child: Column(
          children: [
            const Icon(
              Icons.error_outline,
              size: 36,
              color: AppColors.red600,
            ),
            const SizedBox(height: 10),
            const Text(
              'Gagal memuat pesanan',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Gilroy',
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: AppColors.textHeading,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              provider.ordersError!,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: 'Gilroy',
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: AppColors.text,
              ),
            ),
            const SizedBox(height: 14),
            OutlinedButton(
              onPressed: () => unawaited(_refreshOrders()),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, 40),
                padding: const EdgeInsets.symmetric(horizontal: 18),
              ),
              child: const Text('Coba Lagi'),
            ),
          ],
        ),
      );
    }

    if (provider.orders.isEmpty) {
      return PaymentCard(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Column(
            children: [
              Image.asset(
                'assets/images/meefood-kosong.png',
                width: 160,
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => const Icon(
                  Icons.receipt_long_outlined,
                  size: 64,
                  color: AppColors.text,
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'Kamu belum punya pesanan',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Gilroy',
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textHeading,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Pesanan makanan dan minuman kamu akan muncul di sini.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Gilroy',
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: AppColors.text,
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (filtered.isEmpty) {
      return PaymentCard(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Column(
            children: [
              const Icon(
                Icons.search_off_outlined,
                size: 40,
                color: AppColors.text,
              ),
              const SizedBox(height: 10),
              const Text(
                'Pesanan tidak ditemukan',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Gilroy',
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textHeading,
                ),
              ),
              const SizedBox(height: 12),
              OutlinedButton(
                key: const Key('riwayat-empty-reset-button'),
                onPressed: () => _resetFilters(provider),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 40),
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                ),
                child: const Text('Reset filter'),
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (provider.ordersError != null) ...[
          PaymentErrorBanner(message: provider.ordersError!),
          const SizedBox(height: 12),
        ],
        for (var i = 0; i < filtered.length; i++) ...[
          _OrderCard(
            order: filtered[i],
            now: now,
            onOpenDetail: () => widget.onOpenDetail(filtered[i]),
            onOpenPembayaran: () => widget.onOpenPembayaran(filtered[i]),
          ),
          if (i < filtered.length - 1) const SizedBox(height: 12),
        ],
      ],
    );
  }
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({
    required this.order,
    required this.now,
    required this.onOpenDetail,
    required this.onOpenPembayaran,
  });

  final MeeFoodOrder order;
  final DateTime now;
  final VoidCallback onOpenDetail;
  final VoidCallback onOpenPembayaran;

  @override
  Widget build(BuildContext context) {
    final effectiveStatus = order.effectiveStatusAt(now);
    final canPayQris = order.canPayQrisAt(now);
    final previewItems = order.items.take(2).toList(growable: false);
    final extraCount = order.items.length - previewItems.length;

    return Material(
      color: AppColors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.radius),
        side: const BorderSide(color: AppColors.border),
      ),
      child: InkWell(
        onTap: onOpenDetail,
        borderRadius: BorderRadius.circular(AppTheme.radius),
        child: Padding(
          padding: const EdgeInsets.all(AppTheme.edgePadding),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      order.id,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'Gilroy',
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textHeading,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  StatusBadge(status: effectiveStatus, variant: 'order'),
                ],
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  _MetaChip(
                    icon: Icons.calendar_today_outlined,
                    text: formatTanggal(order.createdAt),
                  ),
                  _MetaChip(
                    icon: order.isQris
                        ? Icons.qr_code_2_outlined
                        : Icons.storefront_outlined,
                    text: order.metodePembayaran,
                  ),
                  _MetaChip(
                    icon: Icons.table_restaurant_outlined,
                    text: '${order.namaPemesan} • ${order.meja}',
                  ),
                ],
              ),
              if (previewItems.isNotEmpty) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.thinPurple,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final item in previewItems)
                        Text(
                          '${item.nama} (${item.jumlah}x)',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: 'Gilroy',
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: AppColors.textHeading,
                            height: 1.4,
                          ),
                        ),
                      if (extraCount > 0)
                        Text(
                          '+$extraCount menu lainnya',
                          style: const TextStyle(
                            fontFamily: 'Gilroy',
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: AppColors.text,
                            height: 1.4,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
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
                          formatRupiah(order.total),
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
                  if (canPayQris) ...[
                    FilledButton.icon(
                      key: Key('pay-order-${order.id}'),
                      onPressed: onOpenPembayaran,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 36),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      icon: const Icon(Icons.qr_code_2_outlined, size: 16),
                      label: const Text('Bayar'),
                    ),
                    const SizedBox(width: 8),
                  ],
                  OutlinedButton(
                    key: Key('detail-order-${order.id}'),
                    onPressed: onOpenDetail,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 36),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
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

class _MetaChip extends StatelessWidget {
  const _MetaChip({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: AppColors.text),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            text,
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
    );
  }
}
