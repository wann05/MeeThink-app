import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/meefood.dart';
import '../../providers/meefood_provider.dart';
import '../../theme/app_theme.dart';
import '../../utils/format.dart';
import '../../widgets/pembayaran/payment_components.dart';
import '../../widgets/status_badge.dart';

class DetailPesananMeeFoodScreen extends StatelessWidget {
  const DetailPesananMeeFoodScreen({
    super.key,
    required this.order,
    required this.onContinuePayment,
    this.nowProvider,
  });

  final MeeFoodOrder order;
  final ValueChanged<MeeFoodOrder> onContinuePayment;
  final DateTime Function()? nowProvider;

  MeeFoodProvider? _resolveProvider(BuildContext context) {
    try {
      return context.watch<MeeFoodProvider>();
    } on ProviderNotFoundException {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = _resolveProvider(context);
    var currentOrder = order;
    if (provider != null) {
      for (final candidate in provider.orders) {
        if (candidate.id == order.id) {
          currentOrder = candidate;
          break;
        }
      }
    }

    final now = nowProvider?.call() ?? provider?.currentNow ?? DateTime.now();
    final effectiveStatus = currentOrder.effectiveStatusAt(now);
    final canPayQris = currentOrder.canPayQrisAt(now);
    final isKasirPending =
        !currentOrder.isQris && effectiveStatus == 'Menunggu Pembayaran';
    final txCode = currentOrder.transactionCode.isNotEmpty
        ? currentOrder.transactionCode
        : (currentOrder.midtransOrderId?.isNotEmpty == true
            ? currentOrder.midtransOrderId!
            : '-');

    return Scaffold(
      backgroundColor: AppColors.thinPurple,
      appBar: AppBar(title: const Text('Detail Pesanan')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            AppTheme.edgePadding,
            12,
            AppTheme.edgePadding,
            24,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PaymentCard(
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
                              const Text(
                                'Kode Pesanan',
                                style: TextStyle(
                                  fontFamily: 'Gilroy',
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                  color: AppColors.text,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                currentOrder.id,
                                style: const TextStyle(
                                  fontFamily: 'Gilroy',
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textHeading,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        StatusBadge(status: effectiveStatus, variant: 'order'),
                      ],
                    ),
                    const Divider(height: 22),
                    PaymentSummaryRow(label: 'Kode Transaksi', value: txCode),
                    const SizedBox(height: 8),
                    PaymentSummaryRow(
                      label: 'Nama Pemesan',
                      value: currentOrder.namaPemesan,
                    ),
                    const SizedBox(height: 8),
                    PaymentSummaryRow(
                      label: 'Nomor Meja / Ruangan',
                      value: currentOrder.meja,
                    ),
                    const SizedBox(height: 8),
                    PaymentSummaryRow(
                      label: 'Tanggal Pesanan',
                      value: formatTanggal(currentOrder.createdAt),
                    ),
                    const SizedBox(height: 8),
                    PaymentSummaryRow(
                      label: 'Metode Pembayaran',
                      value: currentOrder.metodePembayaran,
                    ),
                    const SizedBox(height: 8),
                    PaymentSummaryRow(
                      label: 'Status Pembayaran',
                      value: effectiveStatus,
                    ),
                    const Divider(height: 22),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Total Pembayaran',
                          style: TextStyle(
                            fontFamily: 'Gilroy',
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textHeading,
                          ),
                        ),
                        Flexible(
                          child: Text(
                            formatRupiah(currentOrder.total),
                            textAlign: TextAlign.right,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamily: 'Gilroy',
                              fontSize: 18,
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
              const SizedBox(height: 12),
              PaymentCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Rincian MeeFood',
                      style: TextStyle(
                        fontFamily: 'Gilroy',
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textHeading,
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (currentOrder.items.isEmpty)
                      const Text(
                        'Belum ada rincian item.',
                        style: TextStyle(
                          fontFamily: 'Gilroy',
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: AppColors.text,
                        ),
                      )
                    else
                      for (var i = 0; i < currentOrder.items.length; i++) ...[
                        _DetailMenuItemRow(item: currentOrder.items[i]),
                        if (i < currentOrder.items.length - 1)
                          const Divider(height: 18),
                      ],
                  ],
                ),
              ),
              if (canPayQris) ...[
                const SizedBox(height: 16),
                FilledButton.icon(
                  key: const Key('continue-payment-button'),
                  onPressed: () => onContinuePayment(currentOrder),
                  icon: const Icon(Icons.qr_code_2_outlined, size: 18),
                  label: const Text('Lanjutkan Pembayaran'),
                ),
              ] else if (isKasirPending) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.amber50,
                    borderRadius: BorderRadius.circular(AppTheme.radius),
                    border: Border.all(
                      color: AppColors.amber700.withValues(alpha: 0.25),
                    ),
                  ),
                  child: const Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.storefront_outlined,
                        size: 18,
                        color: AppColors.amber700,
                      ),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Silakan lakukan pembayaran langsung di kasir. Status pesanan akan diperbarui setelah dikonfirmasi kasir.',
                          style: TextStyle(
                            fontFamily: 'Gilroy',
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: AppColors.amber700,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ],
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

class _DetailMenuItemRow extends StatelessWidget {
  const _DetailMenuItemRow({required this.item});

  final MeeFoodOrderItem item;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                item.nama,
                style: const TextStyle(
                  fontFamily: 'Gilroy',
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textHeading,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '${item.jumlah} x ${formatRupiah(item.harga)}',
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
        const SizedBox(width: 12),
        Text(
          formatRupiah(item.subtotal),
          style: const TextStyle(
            fontFamily: 'Gilroy',
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: AppColors.textHeading,
          ),
        ),
      ],
    );
  }
}
