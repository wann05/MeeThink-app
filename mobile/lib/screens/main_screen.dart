import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/booking.dart';
import '../../models/meefood.dart';
import '../../models/transaksi_riwayat.dart';
import '../../providers/auth_provider.dart';
import '../../providers/beranda_provider.dart';
import '../../providers/meefood_provider.dart';
import '../../providers/riwayat_transaksi_provider.dart';
import '../../providers/ruangan_provider.dart';
import '../../providers/tiket_provider.dart';
import '../../services/api_service.dart';
import '../../theme/app_theme.dart';
import 'beranda/beranda_screen.dart';
import 'meefood/detail_pesanan_meefood_screen.dart';
import 'meefood/keranjang_meefood_screen.dart';
import 'meefood/meefood_screen.dart';
import 'meefood/pembayaran_meefood_screen.dart';
import 'meefood/riwayat_meefood_screen.dart';
import 'profil/profil_screen.dart';
import 'riwayat/riwayat_transaksi_screen.dart';
import 'ruangan/detail_pesanan_screen.dart';
import 'ruangan/detail_ruangan_screen.dart';
import 'ruangan/metode_pembayaran_screen.dart';
import 'ruangan/ruangan_screen.dart';
import 'ruangan/tinjauan_pesanan_screen.dart';
import 'tiket/detail_tiket_screen.dart';
import 'tiket/tiket_screen.dart';
import 'package:flutter_svg/flutter_svg.dart';

class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  int _index = 0;
  late final ApiService api;
  late final BerandaProvider _berandaProvider;
  late final RuanganProvider _ruanganProvider;
  late final MeeFoodProvider _meefoodProvider;
  late final TiketProvider _tiketProvider;
  bool _meefoodLoaded = false;
  bool _tiketLoaded = false;
  final Map<String, TinjauanPesananResult> _pendingBookings = {};
  final Map<String, PembayaranChargeInfo> _pendingPayments = {};

  String _bookingDraftKey(DetailPesananResult pesanan) =>
      '${pesanan.room.id}|${pesanan.date}|${pesanan.startTime}|'
      '${pesanan.endTime}|${pesanan.selectedSeat ?? ''}';

  void _clearDraftAndPopToRoot(String draftKey, String bookingId) {
    _pendingBookings.remove(draftKey);
    _pendingPayments.remove(bookingId);
    _tiketProvider.load();
    _berandaProvider.load();
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  @override
  void initState() {
    super.initState();
    api = context.read<ApiService>();
    _berandaProvider = BerandaProvider(api: api);
    _berandaProvider.load();
    _ruanganProvider = RuanganProvider(api: api);
    _ruanganProvider.load();
    _meefoodProvider = MeeFoodProvider(api: api);
    _tiketProvider = TiketProvider(api: api);
  }

  @override
  void dispose() {
    _tiketProvider.dispose();
    _meefoodProvider.dispose();
    _ruanganProvider.dispose();
    _berandaProvider.dispose();
    super.dispose();
  }

  void _selectTab(int value) {
    setState(() => _index = value);
    if (value == 2 &&
        (!_meefoodLoaded ||
            (_meefoodProvider.status == MeeFoodLoadStatus.ready &&
                _meefoodProvider.tickets.isEmpty))) {
      _meefoodLoaded = true;
      _meefoodProvider.load();
    }
    if (value == 3 && !_tiketLoaded) {
      _tiketLoaded = true;
      _tiketProvider.load();
    }
  }

  void _showComingSoon(String label, [BuildContext? targetContext]) {
    ScaffoldMessenger.of(
      targetContext ?? context,
    ).showSnackBar(SnackBar(content: Text('$label segera hadir')));
  }

  static const List<String> _labels = [
    'Beranda',
    'Ruangan',
    'MeeFood',
    'Tiket',
    'Profil',
  ];

  static const List<IconData> _icons = [
    Icons.home_outlined,
    Icons.meeting_room_outlined,
    Icons.restaurant_menu_outlined,
    Icons.confirmation_number_outlined,
    Icons.person_outline,
  ];

  Widget _profil() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppTheme.edgePadding),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Profil segera hadir',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Gilroy',
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: AppColors.text,
              ),
            ),
            const SizedBox(height: 24),
            OutlinedButton.icon(
              onPressed: () => context.read<AuthProvider>().logout(),
              icon: const Icon(Icons.logout_outlined, size: 18),
              label: const Text('Keluar'),
            ),
          ],
        ),
      ),
    );
  }

  MaterialPageRoute<void> _buildRiwayatMeeFoodRoute() {
    return MaterialPageRoute<void>(
      settings: const RouteSettings(name: '/meefood/riwayat'),
      builder: (riwayatContext) =>
          ChangeNotifierProvider<MeeFoodProvider>.value(
            value: _meefoodProvider,
            child: RiwayatMeeFoodScreen(
              onOpenDetail: (order) =>
                  _openDetailPesananMeeFood(riwayatContext, order),
              onOpenPembayaran: (order) => Navigator.of(
                riwayatContext,
              ).push(_buildPembayaranMeeFoodRoute(order, riwayatOnStack: true)),
            ),
          ),
    );
  }

  void _openDetailPesananMeeFood(BuildContext fromContext, MeeFoodOrder order) {
    unawaited(
      Navigator.of(fromContext).push(
        MaterialPageRoute<void>(
          builder: (detailContext) =>
              ChangeNotifierProvider<MeeFoodProvider>.value(
                value: _meefoodProvider,
                child: DetailPesananMeeFoodScreen(
                  order: order,
                  onContinuePayment: (selectedOrder) =>
                      Navigator.of(detailContext).push(
                        _buildPembayaranMeeFoodRoute(
                          selectedOrder,
                          riwayatOnStack: true,
                        ),
                      ),
                ),
              ),
        ),
      ),
    );
  }

  MaterialPageRoute<void> _buildPembayaranMeeFoodRoute(
    MeeFoodOrder order, {
    required bool riwayatOnStack,
  }) {
    return MaterialPageRoute<void>(
      builder: (payContext) => ChangeNotifierProvider<MeeFoodProvider>.value(
        value: _meefoodProvider,
        child: PembayaranMeeFoodScreen(
          order: order,
          onOpenRiwayat: () {
            if (riwayatOnStack) {
              Navigator.of(payContext).popUntil(
                (route) =>
                    route.settings.name == '/meefood/riwayat' || route.isFirst,
              );
            } else {
              unawaited(
                Navigator.of(
                  payContext,
                ).pushReplacement(_buildRiwayatMeeFoodRoute()),
              );
            }
          },
          onFinish: () =>
              Navigator.of(payContext).popUntil((route) => route.isFirst),
        ),
      ),
    );
  }

  Future<TinjauanPesananResult?> _buildTiketPayment(Booking booking) async {
    try {
      final detail = await _tiketProvider.fetchDetail(booking.bookingId);
      final b = detail.booking;
      final date = b.startAt != null
          ? '${b.startAt!.year.toString().padLeft(4, '0')}-${b.startAt!.month.toString().padLeft(2, '0')}-${b.startAt!.day.toString().padLeft(2, '0')}'
          : '';
      return TinjauanPesananResult(
        bookingId: b.bookingId,
        bookingCode: b.id,
        room: detail.toRuanganFallback(),
        date: date,
        startTime: b.mulai.replaceAll('.', ':'),
        endTime: b.selesai.replaceAll('.', ':'),
        duration: detail.durationHours > 0 ? detail.durationHours : 0,
        selectedSeat: b.kursi,
        subtotal: detail.subtotalAmount,
        biayaLainnya: 0,
        total: detail.subtotalAmount,
      );
    } catch (e) {
      if (!mounted) return null;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
      return null;
    }
  }

  Future<void> _openTicketPayment(
    Booking booking,
    BuildContext fromContext,
  ) async {
    final pesanan = await _buildTiketPayment(booking);
    if (pesanan == null || !fromContext.mounted) return;
    final initialMidtransOrderId = (booking.midtransOrderId ?? '').trim();
    final initialInfo =
        (initialMidtransOrderId.isNotEmpty || booking.expiresAt != null)
            ? PembayaranChargeInfo(
                bookingId: booking.bookingId,
                midtransOrderId: initialMidtransOrderId,
                channel: '',
                paymentType: '',
                grossAmount: (booking.grossAmount ?? 0).round(),
                paymentStatus:
                    booking.paymentStatus ?? 'menunggu_pembayaran',
                expiresAt: booking.expiresAt,
                vaNumber: '',
                paymentCode: '',
                qrUrl: '',
                qrString: '',
                ticketActive: false,
              )
            : null;
    await Navigator.of(fromContext).push(
      MaterialPageRoute<void>(
        builder: (_) => MetodePembayaranScreen(
          pesanan: pesanan,
          initialPaymentInfo: initialInfo,
          initialMidtransOrderId: initialMidtransOrderId.isNotEmpty
              ? initialMidtransOrderId
              : null,
          onSuccess: () {
            _tiketProvider.load();
            _berandaProvider.load();
            Navigator.of(fromContext).maybePop();
          },
          onExpired: () {
            _tiketProvider.load();
            _berandaProvider.load();
            Navigator.of(fromContext).maybePop();
          },
        ),
      ),
    );
    await _tiketProvider.load();
    await _berandaProvider.load();
  }

  void _openRiwayatTransaksi() {
    final provider = RiwayatTransaksiProvider(api: api);
    unawaited(provider.load());
    unawaited(
      Navigator.of(context)
          .push(
            MaterialPageRoute<void>(
              builder: (riwayatContext) =>
                  ChangeNotifierProvider<RiwayatTransaksiProvider>.value(
                value: provider,
                child: RiwayatTransaksiScreen(
                  onOpenPesanan: (tx) =>
                      _openPesananDariTransaksi(riwayatContext, tx),
                ),
              ),
            ),
          )
          .whenComplete(provider.dispose),
    );
  }

  Future<void> _openPesananDariTransaksi(
    BuildContext fromContext,
    TransaksiRiwayat tx,
  ) async {
    try {
      if (tx.isTiket) {
        final targetCode = (tx.booking?.kode ?? '').trim();
        final sourceCode = tx.kodeSumber.trim();
        final response = await api.request('/reservasi');
        final data = response['data'];
        Booking? matched;
        if (data is List) {
          for (final raw in data.whereType<Map<String, dynamic>>()) {
            final booking = Booking.fromApi(raw);
            if ((targetCode.isNotEmpty && booking.id == targetCode) ||
                (sourceCode.isNotEmpty &&
                    (booking.id == sourceCode ||
                        booking.bookingId == sourceCode)) ||
                (tx.id.isNotEmpty &&
                    (booking.midtransOrderId == tx.id ||
                        booking.transactionCode == tx.id))) {
              matched = booking;
              break;
            }
          }
        }
        if (!fromContext.mounted) return;
        if (matched == null) {
          ScaffoldMessenger.of(fromContext).showSnackBar(
            const SnackBar(
              content: Text('Data tiket tidak ditemukan. Tarik ke bawah untuk memuat ulang.'),
            ),
          );
          return;
        }
        await Navigator.of(fromContext).push(
          MaterialPageRoute<void>(
            builder: (detailContext) =>
                ChangeNotifierProvider<TiketProvider>.value(
              value: _tiketProvider,
              child: DetailTiketScreen(
                bookingId: matched!.bookingId,
                onPayTicket: (b) => _openTicketPayment(b, detailContext),
              ),
            ),
          ),
        );
        return;
      }

      if (tx.isMeeFood) {
        final targetCode = (tx.pesanan?.kode ?? '').trim();
        final sourceCode = tx.kodeSumber.trim();
        final response = await api.request('/meefood/orders');
        final data = response['data'];
        MeeFoodOrder? matched;
        if (data is List) {
          for (final raw in data.whereType<Map<String, dynamic>>()) {
            final order = MeeFoodOrder.fromApi(raw);
            if ((targetCode.isNotEmpty && order.id == targetCode) ||
                (sourceCode.isNotEmpty &&
                    (order.id == sourceCode || order.pesananId == sourceCode)) ||
                (tx.id.isNotEmpty &&
                    (order.transactionCode == tx.id ||
                        order.midtransOrderId == tx.id))) {
              matched = order;
              break;
            }
          }
        }
        if (!fromContext.mounted) return;
        if (matched == null) {
          ScaffoldMessenger.of(fromContext).showSnackBar(
            const SnackBar(
              content: Text('Data pesanan MeeFood tidak ditemukan. Tarik ke bawah untuk memuat ulang.'),
            ),
          );
          return;
        }
        await Navigator.of(fromContext).push(
          MaterialPageRoute<void>(
            builder: (detailContext) =>
                ChangeNotifierProvider<MeeFoodProvider>.value(
              value: _meefoodProvider,
              child: DetailPesananMeeFoodScreen(
                order: matched!,
                onContinuePayment: (selectedOrder) =>
                    Navigator.of(detailContext).push(
                  _buildPembayaranMeeFoodRoute(
                    selectedOrder,
                    riwayatOnStack: false,
                  ),
                ),
              ),
            ),
          ),
        );
      }
    } catch (e) {
      if (!fromContext.mounted) return;
      ScaffoldMessenger.of(fromContext).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    }
  }

  Widget _body(int index) {
    if (index == 0) {
      return BerandaScreen(
        onSwitchTab: _selectTab,
        onComingSoon: () => _showComingSoon('Halaman ini'),
        onOpenRiwayat: _openRiwayatTransaksi,
      );
    }
    if (index == 2) {
      return MeeFoodScreen(
        onSwitchToRuangan: () => _selectTab(1),
        onOpenRiwayat: () =>
            Navigator.of(context).push(_buildRiwayatMeeFoodRoute()),
        onOpenKeranjang: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (keranjangContext) =>
                ChangeNotifierProvider<MeeFoodProvider>.value(
                  value: _meefoodProvider,
                  child: KeranjangMeeFoodScreen(
                    onOpenRiwayat: () => Navigator.of(
                      keranjangContext,
                    ).push(_buildRiwayatMeeFoodRoute()),
                    onOrderCreated: (created) {
                      unawaited(
                        Navigator.of(keranjangContext).pushReplacement(
                          _buildPembayaranMeeFoodRoute(
                            created,
                            riwayatOnStack: false,
                          ),
                        ),
                      );
                    },
                  ),
                ),
          ),
        ),
      );
    }
    if (index == 1) {
      return RuanganScreen(
        onOpen: (room) => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (detailContext) => DetailRuanganScreen(
              room: room,
              onPesan: (selectedRoom) => Navigator.of(detailContext).push(
                MaterialPageRoute<void>(
                  builder: (pesananContext) => DetailPesananScreen(
                    room: selectedRoom,
                    onLanjutkan: (pesanan) async {
                      final draftKey = _bookingDraftKey(pesanan);
                      await Navigator.of(pesananContext).push(
                        MaterialPageRoute<void>(
                          builder: (tinjauanContext) => TinjauanPesananScreen(
                            pesanan: pesanan,
                            initialResult: _pendingBookings[draftKey],
                            onBookingCreated: (created) {
                              _pendingBookings[draftKey] = created;
                            },
                            onLanjutkan: (tinjauan) =>
                                Navigator.of(tinjauanContext).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => MetodePembayaranScreen(
                                      pesanan: tinjauan,
                                      initialPaymentInfo:
                                          _pendingPayments[tinjauan.bookingId],
                                      onPaymentUpdated: (info) {
                                        _pendingPayments[tinjauan.bookingId] =
                                            info;
                                      },
                                      onSuccess: () => _clearDraftAndPopToRoot(
                                        draftKey,
                                        tinjauan.bookingId,
                                      ),
                                      onExpired: () => _clearDraftAndPopToRoot(
                                        draftKey,
                                        tinjauan.bookingId,
                                      ),
                                    ),
                                  ),
                                ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }
    if (index == 3) {
      return TiketScreen(
        onSwitchToRuangan: () => _selectTab(1),
        onOpenDetail: (booking) => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (detailContext) =>
                ChangeNotifierProvider<TiketProvider>.value(
                  value: _tiketProvider,
                  child: DetailTiketScreen(
                    bookingId: booking.bookingId,
                    onPayTicket: (b) => _openTicketPayment(b, detailContext),
                  ),
                ),
          ),
        ),
        onPayTicket: (booking) => _openTicketPayment(booking, context),
      );
    }
    if (index == 4) {
      return ProfilScreen(api: api);
    }
    return _profil();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<BerandaProvider>.value(value: _berandaProvider),
        ChangeNotifierProvider<RuanganProvider>.value(value: _ruanganProvider),
        ChangeNotifierProvider<MeeFoodProvider>.value(value: _meefoodProvider),
        ChangeNotifierProvider<TiketProvider>.value(value: _tiketProvider),
      ],
      child: Scaffold(
        backgroundColor: AppColors.thinPurple,
        body: SafeArea(child: _body(_index)),
        bottomNavigationBar: BottomNavigationBar(
          backgroundColor: AppColors.white,
          elevation: 0,
          type: BottomNavigationBarType.fixed,
          currentIndex: _index,
          onTap: _selectTab,
          selectedItemColor: AppColors.brightPurple,
          unselectedItemColor: AppColors.text,
          showSelectedLabels: true,
          showUnselectedLabels: true,
          selectedLabelStyle: const TextStyle(
            fontFamily: 'Gilroy',
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
          unselectedLabelStyle: const TextStyle(
            fontFamily: 'Gilroy',
            fontSize: 11,
            fontWeight: FontWeight.w500,
          ),
          items: List.generate(
            _labels.length,
            (i) => BottomNavigationBarItem(
              icon: i == 3
                  ? SvgPicture.asset(
                      'assets/icons/lucide-extended--ticket-percent-filled.svg',
                      width: 22,
                      height: 22,
                      colorFilter: ColorFilter.mode(
                        _index == i ? AppColors.brightPurple : AppColors.text,
                        BlendMode.srcATop,
                      ),
                    )
                  : Icon(_icons[i], size: 22),
              label: _labels[i],
            ),
          ),
        ),
      ),
    );
  }
}
