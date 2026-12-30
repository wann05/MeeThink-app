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
import '../../widgets/status_badge.dart';
import '../auth/login_screen.dart';
import 'widgets/menu_photo.dart';

class _PaymentMethodOption {
  const _PaymentMethodOption({
    required this.id,
    required this.label,
    required this.description,
    required this.icon,
  });

  final String id;
  final String label;
  final String description;
  final IconData icon;
}

class KeranjangMeeFoodScreen extends StatefulWidget {
  const KeranjangMeeFoodScreen({
    super.key,
    required this.onOrderCreated,
    required this.onOpenRiwayat,
    this.onSessionRejected,
  });

  final FutureOr<void> Function(MeeFoodOrder) onOrderCreated;
  final VoidCallback onOpenRiwayat;
  final VoidCallback? onSessionRejected;

  @override
  State<KeranjangMeeFoodScreen> createState() => _KeranjangMeeFoodScreenState();
}

class _KeranjangMeeFoodScreenState extends State<KeranjangMeeFoodScreen> {
  static const List<_PaymentMethodOption> _methods = [
    _PaymentMethodOption(
      id: 'QRIS',
      label: 'QRIS',
      description: 'Scan QRIS menggunakan aplikasi pembayaran',
      icon: Icons.qr_code_2_outlined,
    ),
    _PaymentMethodOption(
      id: 'Bayar di Kasir',
      label: 'Bayar di Kasir',
      description: 'Lakukan pembayaran langsung di kasir',
      icon: Icons.storefront_outlined,
    ),
  ];

  bool _submitting = false;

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

  Future<void> _handleSubmit(MeeFoodProvider provider) async {
    if (_submitting || provider.submitting) return;

    final auth = _resolveAuth();
    if (auth != null && auth.status != AuthStatus.authenticated) {
      _redirectToLogin();
      return;
    }

    setState(() => _submitting = true);
    try {
      final created = await provider.submitOrder();
      if (!mounted) return;
      if (created != null) {
        await widget.onOrderCreated(created);
      }
    } on SessionRejectedException {
      _redirectToLogin();
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<MeeFoodProvider>();
    final ticket = provider.selectedTicket;
    final items = provider.selectedItems;
    final menuMap = {for (final m in provider.menus) m.id: m};
    final busy = _submitting || provider.submitting;
    final canSubmit = ticket != null &&
        items.isNotEmpty &&
        provider.metodePembayaran.isNotEmpty &&
        !busy;

    return Scaffold(
      backgroundColor: AppColors.thinPurple,
      appBar: AppBar(
        title: const Text('Keranjang MeeFood'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppTheme.edgePadding,
          12,
          AppTheme.edgePadding,
          24,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (ticket != null) ...[
              _DestinationCard(ticket: ticket),
              const SizedBox(height: 12),
            ],
            if (items.isEmpty)
              _EmptyCartCard(
                errorMessage: provider.checkoutError,
                uncertainFailure: provider.uncertainOrderFailure,
                onOpenRiwayat: widget.onOpenRiwayat,
                onBackToMenu: () => Navigator.of(context).pop(),
              )
            else ...[
              _CartItemsCard(
                items: items,
                menuMap: menuMap,
                busy: busy,
                onIncrease: provider.increaseMenu,
                onDecrease: provider.decreaseMenu,
              ),
              const SizedBox(height: 12),
              _PaymentMethodCard(
                methods: _methods,
                selectedMethod: provider.metodePembayaran,
                busy: busy,
                onSelect: provider.setMetodePembayaran,
              ),
              const SizedBox(height: 12),
              _SummaryCard(
                subtotal: provider.subtotal,
                errorMessage: provider.checkoutError,
                uncertainFailure: provider.uncertainOrderFailure,
                busy: busy,
                canSubmit: canSubmit,
                onOpenRiwayat: widget.onOpenRiwayat,
                onSubmit: () => unawaited(_handleSubmit(provider)),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _CardBox extends StatelessWidget {
  const _CardBox({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppTheme.edgePadding),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(AppTheme.radius),
        border: Border.all(color: AppColors.border),
      ),
      child: child,
    );
  }
}

class _DestinationCard extends StatelessWidget {
  const _DestinationCard({required this.ticket});

  final MeeFoodTicket ticket;

  @override
  Widget build(BuildContext context) {
    return _CardBox(
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.thinPurple,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.confirmation_number_outlined,
              size: 20,
              color: AppColors.brightPurple,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Tujuan Pengantaran',
                  style: TextStyle(
                    fontFamily: 'Gilroy',
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: AppColors.text,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${ticket.room} • ${ticket.desk}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'Gilroy',
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textHeading,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          StatusBadge(status: ticket.status),
        ],
      ),
    );
  }
}

class _CartItemsCard extends StatelessWidget {
  const _CartItemsCard({
    required this.items,
    required this.menuMap,
    required this.busy,
    required this.onIncrease,
    required this.onDecrease,
  });

  final List<MeeFoodOrderItem> items;
  final Map<String, MenuItem> menuMap;
  final bool busy;
  final ValueChanged<String> onIncrease;
  final ValueChanged<String> onDecrease;

  @override
  Widget build(BuildContext context) {
    return _CardBox(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Daftar Pesanan (${items.length} menu)',
            style: const TextStyle(
              fontFamily: 'Gilroy',
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppColors.textHeading,
            ),
          ),
          const SizedBox(height: 12),
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const Divider(height: 20),
            _CartItemRow(
              item: items[i],
              menu: menuMap[items[i].menuId],
              busy: busy,
              onIncrease: () => onIncrease(items[i].menuId),
              onDecrease: () => onDecrease(items[i].menuId),
            ),
          ],
        ],
      ),
    );
  }
}

class _CartItemRow extends StatelessWidget {
  const _CartItemRow({
    required this.item,
    required this.menu,
    required this.busy,
    required this.onIncrease,
    required this.onDecrease,
  });

  final MeeFoodOrderItem item;
  final MenuItem? menu;
  final bool busy;
  final VoidCallback onIncrease;
  final VoidCallback onDecrease;

  @override
  Widget build(BuildContext context) {
    final canIncrement = !busy && item.jumlah < MeeFoodProvider.maxItemQuantity;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        MenuPhoto(
          foto: menu?.foto ?? '',
          kategori: menu?.kategori ?? 'Makanan',
          width: 56,
          height: 56,
          borderRadius: 8,
          iconSize: 22,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                item.nama,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontFamily: 'Gilroy',
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textHeading,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '${formatRupiah(item.harga)} / porsi',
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
                  Container(
                    height: 32,
                    decoration: BoxDecoration(
                      color: AppColors.thinPurple,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: AppColors.primary.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Semantics(
                          button: true,
                          label: 'Kurangi ${item.nama}',
                          child: InkWell(
                            key: Key('dec-cart-${item.menuId}'),
                            onTap: busy ? null : onDecrease,
                            borderRadius: const BorderRadius.horizontal(
                              left: Radius.circular(8),
                            ),
                            child: SizedBox(
                              width: 32,
                              height: 32,
                              child: Icon(
                                Icons.remove,
                                size: 15,
                                color: busy
                                    ? AppColors.inputPlaceholder
                                    : AppColors.primary,
                              ),
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          child: Text(
                            '${item.jumlah}',
                            style: const TextStyle(
                              fontFamily: 'Gilroy',
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textHeading,
                            ),
                          ),
                        ),
                        Semantics(
                          button: true,
                          label: 'Tambah ${item.nama}',
                          child: InkWell(
                            key: Key('inc-cart-${item.menuId}'),
                            onTap: canIncrement ? onIncrease : null,
                            borderRadius: const BorderRadius.horizontal(
                              right: Radius.circular(8),
                            ),
                            child: SizedBox(
                              width: 32,
                              height: 32,
                              child: Icon(
                                Icons.add,
                                size: 15,
                                color: canIncrement
                                    ? AppColors.primary
                                    : AppColors.inputPlaceholder,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      formatRupiah(item.subtotal),
                      textAlign: TextAlign.right,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'Gilroy',
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textHeading,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PaymentMethodCard extends StatelessWidget {
  const _PaymentMethodCard({
    required this.methods,
    required this.selectedMethod,
    required this.busy,
    required this.onSelect,
  });

  final List<_PaymentMethodOption> methods;
  final String selectedMethod;
  final bool busy;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    return _CardBox(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Metode Pembayaran',
            style: TextStyle(
              fontFamily: 'Gilroy',
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppColors.textHeading,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Pilih salah satu metode pembayaran.',
            style: TextStyle(
              fontFamily: 'Gilroy',
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: AppColors.text,
            ),
          ),
          const SizedBox(height: 12),
          for (var i = 0; i < methods.length; i++) ...[
            if (i > 0) const SizedBox(height: 10),
            _MethodTile(
              option: methods[i],
              selected: selectedMethod == methods[i].id,
              disabled: busy,
              onTap: () => onSelect(methods[i].id),
            ),
          ],
        ],
      ),
    );
  }
}

class _MethodTile extends StatelessWidget {
  const _MethodTile({
    required this.option,
    required this.selected,
    required this.disabled,
    required this.onTap,
  });

  final _PaymentMethodOption option;
  final bool selected;
  final bool disabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected
          ? AppColors.primary.withValues(alpha: 0.08)
          : AppColors.thinPurple,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        key: Key('meefood-method-${option.id}'),
        onTap: disabled ? null : onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: selected ? AppColors.primary : Colors.transparent,
              width: 1.5,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.white,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColors.border),
                ),
                child: Icon(
                  option.icon,
                  size: 20,
                  color: selected ? AppColors.primary : AppColors.textHeading,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      option.label,
                      style: const TextStyle(
                        fontFamily: 'Gilroy',
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textHeading,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      option.description,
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
              if (selected) ...[
                const SizedBox(width: 8),
                const Icon(
                  Icons.check_circle,
                  size: 20,
                  color: AppColors.primary,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.subtotal,
    required this.errorMessage,
    required this.uncertainFailure,
    required this.busy,
    required this.canSubmit,
    required this.onOpenRiwayat,
    required this.onSubmit,
  });

  final int subtotal;
  final String? errorMessage;
  final bool uncertainFailure;
  final bool busy;
  final bool canSubmit;
  final VoidCallback onOpenRiwayat;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    return _CardBox(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Ringkasan Pembayaran',
            style: TextStyle(
              fontFamily: 'Gilroy',
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppColors.textHeading,
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.thinPurple,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Column(
              children: [
                _InfoRow(label: 'Subtotal', value: formatRupiah(subtotal)),
                const SizedBox(height: 6),
                _InfoRow(label: 'Biaya lainnya', value: formatRupiah(0)),
                const Divider(height: 22),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Total Bayar',
                      style: TextStyle(
                        fontFamily: 'Gilroy',
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textHeading,
                      ),
                    ),
                    Flexible(
                      child: Text(
                        formatRupiah(subtotal),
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
          if (errorMessage != null) ...[
            const SizedBox(height: 12),
            _CheckoutErrorBanner(
              message: errorMessage!,
              uncertainFailure: uncertainFailure,
              onOpenRiwayat: onOpenRiwayat,
            ),
          ],
          const SizedBox(height: 16),
          FilledButton(
            key: const Key('submit-meefood-order-button'),
            onPressed: canSubmit ? onSubmit : null,
            child: Text(busy ? 'Memproses...' : 'Pesan Sekarang'),
          ),
        ],
      ),
    );
  }
}

class _CheckoutErrorBanner extends StatelessWidget {
  const _CheckoutErrorBanner({
    required this.message,
    required this.uncertainFailure,
    required this.onOpenRiwayat,
  });

  final String message;
  final bool uncertainFailure;
  final VoidCallback onOpenRiwayat;

  @override
  Widget build(BuildContext context) {
    final bgColor = uncertainFailure ? AppColors.amber50 : AppColors.red50;
    final fgColor = uncertainFailure ? AppColors.amber700 : AppColors.red600;
    final borderColor = fgColor.withValues(alpha: 0.35);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                uncertainFailure ? Icons.warning_amber_rounded : Icons.error_outline,
                size: 18,
                color: fgColor,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  message,
                  style: TextStyle(
                    fontFamily: 'Gilroy',
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: fgColor,
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ),
          if (uncertainFailure) ...[
            const SizedBox(height: 10),
            OutlinedButton.icon(
              key: const Key('check-history-after-error-button'),
              onPressed: onOpenRiwayat,
              style: OutlinedButton.styleFrom(
                backgroundColor: AppColors.white,
                foregroundColor: fgColor,
                side: BorderSide(color: borderColor),
                minimumSize: const Size(double.infinity, 40),
              ),
              icon: const Icon(Icons.receipt_long_outlined, size: 18),
              label: const Text('Cek Riwayat'),
            ),
          ],
        ],
      ),
    );
  }
}

class _EmptyCartCard extends StatelessWidget {
  const _EmptyCartCard({
    required this.errorMessage,
    required this.uncertainFailure,
    required this.onOpenRiwayat,
    required this.onBackToMenu,
  });

  final String? errorMessage;
  final bool uncertainFailure;
  final VoidCallback onOpenRiwayat;
  final VoidCallback onBackToMenu;

  @override
  Widget build(BuildContext context) {
    return _CardBox(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (errorMessage != null) ...[
            _CheckoutErrorBanner(
              message: errorMessage!,
              uncertainFailure: uncertainFailure,
              onOpenRiwayat: onOpenRiwayat,
            ),
            const SizedBox(height: 16),
          ],
          const Icon(
            Icons.shopping_bag_outlined,
            size: 48,
            color: AppColors.lightPurple,
          ),
          const SizedBox(height: 12),
          const Text(
            'Keranjang masih kosong',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Gilroy',
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: AppColors.textHeading,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Tambahkan makanan atau minuman dari daftar menu terlebih dahulu.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Gilroy',
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: AppColors.text,
            ),
          ),
          const SizedBox(height: 16),
          OutlinedButton(
            onPressed: onBackToMenu,
            child: const Text('Kembali ke Menu'),
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontFamily: 'Gilroy',
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: AppColors.text,
          ),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: const TextStyle(
              fontFamily: 'Gilroy',
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.textHeading,
            ),
          ),
        ),
      ],
    );
  }
}
