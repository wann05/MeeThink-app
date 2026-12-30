import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/meefood.dart';
import '../../providers/meefood_provider.dart';
import '../../theme/app_theme.dart';
import '../../utils/format.dart';
import '../../utils/url_gambar.dart';
import '../../widgets/status_badge.dart';

class MeeFoodScreen extends StatefulWidget {
  const MeeFoodScreen({
    super.key,
    required this.onSwitchToRuangan,
    required this.onOpenRiwayat,
    required this.onOpenKeranjang,
  });

  final VoidCallback onSwitchToRuangan;
  final VoidCallback onOpenRiwayat;
  final VoidCallback onOpenKeranjang;

  @override
  State<MeeFoodScreen> createState() => _MeeFoodScreenState();
}

class _MeeFoodScreenState extends State<MeeFoodScreen> {
  late final TextEditingController _searchController;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController(
      text: context.read<MeeFoodProvider>().searchMenu,
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _resetFilters(MeeFoodProvider provider) {
    _searchController.clear();
    provider.resetMenuFilters();
  }

  Future<void> _showTicketPicker(
    BuildContext context,
    MeeFoodProvider provider,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppTheme.radius + 4),
        ),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.border,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Pilih Tiket Aktif',
                  style: TextStyle(
                    fontFamily: 'Gilroy',
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textHeading,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Mengganti tiket akan mengatur ulang keranjang belanja.',
                  style: TextStyle(
                    fontFamily: 'Gilroy',
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: AppColors.text,
                  ),
                ),
                const SizedBox(height: 12),
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: provider.tickets.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (_, index) {
                      final ticket = provider.tickets[index];
                      final selected = provider.selectedTicket?.id == ticket.id;
                      return _TicketOptionTile(
                        ticket: ticket,
                        selected: selected,
                        onTap: () {
                          provider.selectTicket(ticket);
                          Navigator.of(sheetContext).pop();
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<MeeFoodProvider>();
    final showCartBar = provider.status == MeeFoodLoadStatus.ready &&
        provider.selectedTicket != null &&
        provider.totalItemCount > 0;

    return Column(
      children: [
        Expanded(
          child: RefreshIndicator(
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
                  _MeeFoodHeader(
                    pendingCount: provider.pendingOrderCount,
                    onOpenRiwayat: widget.onOpenRiwayat,
                  ),
                  const SizedBox(height: 16),
                  _buildBody(context, provider),
                ],
              ),
            ),
          ),
        ),
        if (showCartBar)
          _StickyCartBar(
            totalItems: provider.totalItemCount,
            subtotal: provider.subtotal,
            onOpenKeranjang: widget.onOpenKeranjang,
          ),
      ],
    );
  }

  Widget _buildBody(BuildContext context, MeeFoodProvider provider) {
    switch (provider.status) {
      case MeeFoodLoadStatus.loading:
        return const _LoadingState();
      case MeeFoodLoadStatus.error:
        return _ErrorState(
          message: provider.errorMessage ?? 'Gagal memuat data MeeFood.',
          onRetry: provider.load,
        );
      case MeeFoodLoadStatus.ready:
        if (provider.tickets.isEmpty) {
          return _EmptyTiketState(onPesanRuangan: widget.onSwitchToRuangan);
        }

        final selectedTicket = provider.selectedTicket!;
        final filtered = provider.filteredMenus;
        final hasMenuFilter = provider.searchMenu.trim().isNotEmpty ||
            provider.kategoriMenu != 'Semua';

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _SelectedTicketBanner(
              ticket: selectedTicket,
              canSwitch: provider.tickets.length > 1,
              onTap: provider.tickets.length > 1
                  ? () => _showTicketPicker(context, provider)
                  : null,
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _searchController,
              decoration: const InputDecoration(
                hintText: 'Cari nama menu',
                prefixIcon: Icon(Icons.search, size: 20),
                isDense: true,
              ),
              onChanged: provider.setSearchMenu,
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 36,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: MeeFoodProvider.kategoriMenuOptions.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (_, index) {
                  final kategori = MeeFoodProvider.kategoriMenuOptions[index];
                  final selected = provider.kategoriMenu == kategori;
                  return ChoiceChip(
                    label: Text(kategori),
                    selected: selected,
                    showCheckmark: false,
                    onSelected: (_) => provider.setKategoriMenu(kategori),
                    labelStyle: TextStyle(
                      fontFamily: 'Gilroy',
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: selected ? AppColors.white : AppColors.text,
                    ),
                    selectedColor: AppColors.brightPurple,
                    backgroundColor: AppColors.white,
                    side: BorderSide(
                      color:
                          selected ? AppColors.brightPurple : AppColors.border,
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                  );
                },
              ),
            ),
            const SizedBox(height: 16),
            if (provider.menus.isEmpty)
              const _EmptyMenuState(hasFilter: false)
            else if (filtered.isEmpty)
              _EmptyMenuState(
                hasFilter: hasMenuFilter,
                onReset: () => _resetFilters(provider),
              )
            else ...[
              Text(
                '${filtered.length} menu',
                style: const TextStyle(
                  fontFamily: 'Gilroy',
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.text,
                ),
              ),
              const SizedBox(height: 10),
              for (var i = 0; i < filtered.length; i += 2) ...[
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: _MenuCard(
                          menu: filtered[i],
                          qty: provider.cart[filtered[i].id] ?? 0,
                          onSelect: () => provider.selectMenu(filtered[i].id),
                          onIncrease: () =>
                              provider.increaseMenu(filtered[i].id),
                          onDecrease: () =>
                              provider.decreaseMenu(filtered[i].id),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: i + 1 < filtered.length
                            ? _MenuCard(
                                menu: filtered[i + 1],
                                qty: provider.cart[filtered[i + 1].id] ?? 0,
                                onSelect: () =>
                                    provider.selectMenu(filtered[i + 1].id),
                                onIncrease: () =>
                                    provider.increaseMenu(filtered[i + 1].id),
                                onDecrease: () =>
                                    provider.decreaseMenu(filtered[i + 1].id),
                              )
                            : const SizedBox.shrink(),
                      ),
                    ],
                  ),
                ),
                if (i + 2 < filtered.length) const SizedBox(height: 10),
              ],
            ],
          ],
        );
    }
  }
}

class _MeeFoodHeader extends StatelessWidget {
  const _MeeFoodHeader({
    required this.pendingCount,
    required this.onOpenRiwayat,
  });

  final int pendingCount;
  final VoidCallback onOpenRiwayat;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'MeeFood',
                style: TextStyle(
                  fontFamily: 'Gilroy',
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textHeading,
                  height: 1.2,
                ),
              ),
              SizedBox(height: 4),
              Text(
                'Pesan makanan & minuman ke ruanganmu',
                style: TextStyle(
                  fontFamily: 'Gilroy',
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: AppColors.text,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Tooltip(
          message: 'Riwayat pesanan',
          child: Material(
            color: AppColors.white,
            borderRadius: BorderRadius.circular(AppTheme.radius),
            child: InkWell(
              key: const Key('meefood-history-button'),
              onTap: onOpenRiwayat,
              borderRadius: BorderRadius.circular(AppTheme.radius),
              child: Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppTheme.radius),
                  border: Border.all(color: AppColors.border),
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    const Icon(
                      Icons.receipt_long_outlined,
                      size: 22,
                      color: AppColors.textHeading,
                    ),
                    if (pendingCount > 0)
                      Positioned(
                        top: 8,
                        right: 8,
                        child: Container(
                          width: 9,
                          height: 9,
                          decoration: const BoxDecoration(
                            color: AppColors.brightPurple,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _SelectedTicketBanner extends StatelessWidget {
  const _SelectedTicketBanner({
    required this.ticket,
    required this.canSwitch,
    required this.onTap,
  });

  final MeeFoodTicket ticket;
  final bool canSwitch;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.white,
      borderRadius: BorderRadius.circular(AppTheme.radius),
      child: InkWell(
        key: const Key('ticket-selector-card'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppTheme.radius),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppTheme.radius),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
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
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            ticket.room,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamily: 'Gilroy',
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textHeading,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        StatusBadge(status: ticket.status),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${ticket.desk} • ${ticket.tanggalLabel}',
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
              if (canSwitch) ...[
                const SizedBox(width: 6),
                const Text(
                  'Ganti',
                  style: TextStyle(
                    fontFamily: 'Gilroy',
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.brightPurple,
                  ),
                ),
                const Icon(
                  Icons.keyboard_arrow_down,
                  size: 18,
                  color: AppColors.brightPurple,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _TicketOptionTile extends StatelessWidget {
  const _TicketOptionTile({
    required this.ticket,
    required this.selected,
    required this.onTap,
  });

  final MeeFoodTicket ticket;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.thinPurple : AppColors.white,
      borderRadius: BorderRadius.circular(AppTheme.radius),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppTheme.radius),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppTheme.radius),
            border: Border.all(
              color: selected ? AppColors.primary : AppColors.border,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            ticket.room,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamily: 'Gilroy',
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textHeading,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        StatusBadge(status: ticket.status),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${ticket.desk} • ${ticket.tanggalLabel}',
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

class _MenuCard extends StatelessWidget {
  const _MenuCard({
    required this.menu,
    required this.qty,
    required this.onSelect,
    required this.onIncrease,
    required this.onDecrease,
  });

  final MenuItem menu;
  final int qty;
  final VoidCallback onSelect;
  final VoidCallback onIncrease;
  final VoidCallback onDecrease;

  @override
  Widget build(BuildContext context) {
    final selected = qty > 0;

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(AppTheme.radius),
        border: Border.all(
          color: selected ? AppColors.primary : AppColors.border,
          width: selected ? 1.5 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _MenuPhoto(foto: menu.foto, kategori: menu.kategori),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
              decoration: BoxDecoration(
                color: AppColors.thinPurple,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                menu.kategori,
                style: const TextStyle(
                  fontFamily: 'Gilroy',
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: AppColors.brightPurple,
                  height: 1,
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            menu.nama,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontFamily: 'Gilroy',
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: AppColors.textHeading,
              height: 1.25,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            formatRupiah(menu.harga),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontFamily: 'Gilroy',
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: AppColors.brightPurple,
            ),
          ),
          const Spacer(),
          const SizedBox(height: 10),
          if (!selected)
            SizedBox(
              height: 36,
              child: OutlinedButton(
                key: Key('add-menu-${menu.id}'),
                onPressed: onSelect,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(double.infinity, 36),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  side: const BorderSide(color: AppColors.primary),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: const Text(
                  'Tambah',
                  style: TextStyle(
                    fontFamily: 'Gilroy',
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.primary,
                  ),
                ),
              ),
            )
          else
            Container(
              height: 36,
              decoration: BoxDecoration(
                color: AppColors.thinPurple,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: AppColors.primary.withValues(alpha: 0.35),
                ),
              ),
              child: Row(
                children: [
                  Semantics(
                    button: true,
                    label: 'Kurangi ${menu.nama}',
                    child: InkWell(
                      key: Key('dec-menu-${menu.id}'),
                      onTap: onDecrease,
                      borderRadius: const BorderRadius.horizontal(
                        left: Radius.circular(8),
                      ),
                      child: const SizedBox(
                        width: 34,
                        height: 36,
                        child: Icon(
                          Icons.remove,
                          size: 16,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      '$qty',
                      textAlign: TextAlign.center,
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
                    label: 'Tambah ${menu.nama}',
                    child: InkWell(
                      key: Key('inc-menu-${menu.id}'),
                      onTap: qty >= MeeFoodProvider.maxItemQuantity
                          ? null
                          : onIncrease,
                      borderRadius: const BorderRadius.horizontal(
                        right: Radius.circular(8),
                      ),
                      child: SizedBox(
                        width: 34,
                        height: 36,
                        child: Icon(
                          Icons.add,
                          size: 16,
                          color: qty >= MeeFoodProvider.maxItemQuantity
                              ? AppColors.inputPlaceholder
                              : AppColors.primary,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _MenuPhoto extends StatefulWidget {
  const _MenuPhoto({required this.foto, required this.kategori});

  final String foto;
  final String kategori;

  @override
  State<_MenuPhoto> createState() => _MenuPhotoState();
}

class _MenuPhotoState extends State<_MenuPhoto> {
  late String _src;
  bool _triedFallback = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _resetSource();
  }

  @override
  void didUpdateWidget(covariant _MenuPhoto oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.foto != widget.foto) {
      _resetSource();
    }
  }

  void _resetSource() {
    _src = urlGambarDrive(widget.foto);
    _triedFallback = false;
    _failed = _src.isEmpty;
  }

  void _handleError() {
    final direct = urlGambarLangsungDrive(widget.foto);
    if (!_triedFallback && direct.isNotEmpty && direct != _src) {
      setState(() {
        _triedFallback = true;
        _src = direct;
      });
    } else if (!_failed) {
      setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final placeholderIcon = widget.kategori == 'Minuman'
        ? Icons.local_cafe_outlined
        : Icons.restaurant_outlined;

    return Container(
      height: 88,
      decoration: BoxDecoration(
        color: AppColors.thinPurple,
        borderRadius: BorderRadius.circular(8),
      ),
      clipBehavior: Clip.antiAlias,
      child: _failed
          ? Center(
              child: Icon(
                placeholderIcon,
                size: 32,
                color: AppColors.lightPurple,
              ),
            )
          : Image.network(
              _src,
              fit: BoxFit.cover,
              width: double.infinity,
              height: 88,
              errorBuilder: (_, __, ___) {
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (mounted) _handleError();
                });
                return Center(
                  child: Icon(
                    placeholderIcon,
                    size: 32,
                    color: AppColors.lightPurple,
                  ),
                );
              },
            ),
    );
  }
}

class _StickyCartBar extends StatelessWidget {
  const _StickyCartBar({
    required this.totalItems,
    required this.subtotal,
    required this.onOpenKeranjang,
  });

  final int totalItems;
  final int subtotal;
  final VoidCallback onOpenKeranjang;

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;
    return Container(
      padding: EdgeInsets.fromLTRB(
        AppTheme.edgePadding,
        12,
        AppTheme.edgePadding,
        12 + bottomInset,
      ),
      decoration: const BoxDecoration(
        color: AppColors.white,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$totalItems item',
                  style: const TextStyle(
                    fontFamily: 'Gilroy',
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: AppColors.text,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  formatRupiah(subtotal),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'Gilroy',
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textHeading,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          SizedBox(
            width: 152,
            child: FilledButton(
              key: const Key('view-cart-button'),
              onPressed: onOpenKeranjang,
              child: const Text('Lihat Keranjang'),
            ),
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
    return const Column(
      children: [
        _GreyBox(height: 64),
        SizedBox(height: 14),
        _GreyBox(height: 48),
        SizedBox(height: 14),
        _GreyBox(height: 210),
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

class _EmptyTiketState extends StatelessWidget {
  const _EmptyTiketState({required this.onPesanRuangan});

  final VoidCallback onPesanRuangan;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(AppTheme.radius),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          Image.asset('assets/images/tiket-gagal.png', width: 160),
          const SizedBox(height: 16),
          const Text(
            'Kamu belum punya tiket aktif',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Gilroy',
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: AppColors.textHeading,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Pemesanan MeeFood memerlukan tiket ruangan yang sudah dibayar dan belum berakhir.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Gilroy',
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: AppColors.text,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: onPesanRuangan,
            child: const Text('Pesan ruangan'),
          ),
        ],
      ),
    );
  }
}

class _EmptyMenuState extends StatelessWidget {
  const _EmptyMenuState({required this.hasFilter, this.onReset});

  final bool hasFilter;
  final VoidCallback? onReset;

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
            hasFilter ? 'Menu tidak ditemukan' : 'Belum ada menu tersedia',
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
                ? 'Coba ubah atau reset filter pencarian menu.'
                : 'Menu makanan dan minuman akan tampil di sini.',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: 'Gilroy',
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: AppColors.text,
            ),
          ),
          if (hasFilter && onReset != null) ...[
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
