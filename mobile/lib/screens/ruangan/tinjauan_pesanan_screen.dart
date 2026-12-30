import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../main.dart';
import '../../models/ruangan.dart';
import '../../providers/auth_provider.dart';
import '../../services/api_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/format.dart';
import '../../utils/jadwal.dart';
import '../../widgets/jenis_badge.dart';
import '../auth/login_screen.dart';
import 'detail_pesanan_screen.dart';

class TinjauanPesananResult {
  const TinjauanPesananResult({
    required this.bookingId,
    required this.bookingCode,
    required this.room,
    required this.date,
    required this.startTime,
    required this.endTime,
    required this.duration,
    required this.selectedSeat,
    required this.subtotal,
    required this.biayaLainnya,
    required this.total,
  });

  final String bookingId;
  final String bookingCode;
  final Ruangan room;
  final String date;
  final String startTime;
  final String endTime;
  final int duration;
  final String selectedSeat;
  final int subtotal;
  final int biayaLainnya;
  final int total;
}

class TinjauanPesananScreen extends StatefulWidget {
  const TinjauanPesananScreen({
    super.key,
    required this.pesanan,
    required this.onLanjutkan,
    this.initialResult,
    this.onBookingCreated,
    this.onSessionRejected,
    this.api,
  });

  final DetailPesananResult pesanan;
  final FutureOr<void> Function(TinjauanPesananResult) onLanjutkan;
  final TinjauanPesananResult? initialResult;
  final ValueChanged<TinjauanPesananResult>? onBookingCreated;
  final VoidCallback? onSessionRejected;
  final ApiService? api;

  @override
  State<TinjauanPesananScreen> createState() => _TinjauanPesananScreenState();
}

class _TinjauanPesananScreenState extends State<TinjauanPesananScreen> {
  late final ApiService _api;
  TinjauanPesananResult? _createdResult;
  bool _submitting = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _api = _resolveApi();
    _createdResult = widget.initialResult;
  }

  ApiService _resolveApi() {
    if (widget.api != null) return widget.api!;
    try {
      return context.read<ApiService>();
    } on ProviderNotFoundException {
      return ApiService();
    }
  }

  AuthProvider? _resolveAuth() {
    try {
      return context.read<AuthProvider>();
    } on ProviderNotFoundException {
      return null;
    }
  }

  Ruangan get _room => widget.pesanan.room;

  String get _selectedSeat => (widget.pesanan.selectedSeat ?? '').trim();

  int get _duration {
    if (widget.pesanan.duration > 0) return widget.pesanan.duration;
    final diff =
        jamKe(widget.pesanan.endTime) - jamKe(widget.pesanan.startTime);
    return diff > 0 ? diff : 0;
  }

  int get _subtotal {
    if (widget.pesanan.total > 0) return widget.pesanan.total;
    if (_room.harga > 0 && _duration > 0) return _room.harga * _duration;
    return 0;
  }

  int get _biayaLainnya => 0;

  int get _totalBayar => (_subtotal + _biayaLainnya).clamp(0, 1 << 62);

  bool get _isIndividual {
    final lower = _room.jenisName.toLowerCase();
    return _room.jenisId == '1' ||
        lower.contains('individual') ||
        lower.contains('individu');
  }

  String get _roomType {
    if (_room.jenisName.isNotEmpty) return _room.jenisName;
    if (_room.categoryName.isNotEmpty) return _room.categoryName;
    return '-';
  }

  String get _formattedWaktu {
    final start = widget.pesanan.startTime;
    final end = widget.pesanan.endTime;
    if (start.isEmpty || end.isEmpty) return '-';
    return '${start.replaceAll(':', '.')} - ${end.replaceAll(':', '.')}';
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
      return;
    }

    setState(() {
      _errorMessage = const SessionRejectedException().message;
    });
  }

  Future<void> _handlePilihMetodeBayar() async {
    if (_submitting) return;

    final auth = _resolveAuth();
    if (auth != null && auth.status != AuthStatus.authenticated) {
      _redirectToLogin();
      return;
    }

    if (_selectedSeat.isEmpty || _duration < 1) {
      setState(() {
        _errorMessage =
            'Data reservasi belum lengkap. Silakan kembali ke halaman sebelumnya.';
      });
      return;
    }

    setState(() {
      _submitting = true;
      _errorMessage = null;
    });

    try {
      var result = _createdResult;
      if (result == null) {
        final response = await _api.request(
          '/reservasi',
          method: 'POST',
          body: {
            'ruanganId': _room.id,
            'date': widget.pesanan.date,
            'startTime': widget.pesanan.startTime,
            'endTime': widget.pesanan.endTime,
            'unitCode': _selectedSeat,
          },
        );
        if (!mounted) return;

        final data = response['data'] is Map<String, dynamic>
            ? response['data'] as Map<String, dynamic>
            : response;
        final bookingId = data['id']?.toString().trim() ?? '';
        if (bookingId.isEmpty) {
          throw ApiException('Respons reservasi tidak valid');
        }

        result = TinjauanPesananResult(
          bookingId: bookingId,
          bookingCode: data['bookingCode']?.toString().trim() ?? '',
          room: _room,
          date: widget.pesanan.date,
          startTime: widget.pesanan.startTime,
          endTime: widget.pesanan.endTime,
          duration: _duration,
          selectedSeat: _selectedSeat,
          subtotal: _subtotal,
          biayaLainnya: _biayaLainnya,
          total: _totalBayar,
        );
        _createdResult = result;
        widget.onBookingCreated?.call(result);
      }

      await widget.onLanjutkan(result);
    } on SessionRejectedException {
      _redirectToLogin();
    } on ApiException catch (e) {
      if (mounted) setState(() => _errorMessage = e.message);
    } on RefreshUnavailableException catch (e) {
      if (mounted) setState(() => _errorMessage = e.message);
    } catch (_) {
      if (mounted) setState(() => _errorMessage = 'Gagal menyimpan booking.');
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.thinPurple,
      appBar: AppBar(
        title: const Text('Tinjauan Pesanan'),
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
            const LangkahPemesanan(currentStep: 2),
            const SizedBox(height: 12),
            _ringkasanCard(),
            const SizedBox(height: 12),
            _rincianHargaCard(),
          ],
        ),
      ),
    );
  }

  Widget _ringkasanCard() {
    final unitLabel = _isIndividual ? 'Nomor meja' : 'Kode ruangan';
    final dateText = formatTanggal(parseDate(widget.pesanan.date));

    return _TinjauanCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Ringkasan Reservasi',
            style: TextStyle(
              fontFamily: 'Gilroy',
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppColors.textHeading,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            _room.nama.isEmpty ? 'Ruangan' : _room.nama,
            style: const TextStyle(
              fontFamily: 'Gilroy',
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: AppColors.textHeading,
            ),
          ),
          if (_room.jenisName.isNotEmpty) ...[
            const SizedBox(height: 6),
            JenisBadge(jenis: _room.jenisName),
          ],
          const Divider(height: 24),
          _InfoRow(label: 'Jenis ruangan', value: _roomType),
          const SizedBox(height: 8),
          _InfoRow(
            label: unitLabel,
            value: _selectedSeat.isEmpty ? '-' : _selectedSeat,
          ),
          const SizedBox(height: 8),
          _InfoRow(label: 'Tanggal', value: dateText),
          const SizedBox(height: 8),
          _InfoRow(label: 'Waktu', value: _formattedWaktu),
          const SizedBox(height: 8),
          _InfoRow(
            label: 'Durasi',
            value: _duration > 0 ? '$_duration jam' : '-',
          ),
        ],
      ),
    );
  }

  Widget _rincianHargaCard() {
    return _TinjauanCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Rincian Harga',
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
                _InfoRow(
                  label: 'Subtotal',
                  value: formatRupiah(_subtotal),
                ),
                const SizedBox(height: 6),
                _InfoRow(
                  label: 'Biaya lainnya',
                  value: formatRupiah(_biayaLainnya),
                ),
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
                    const SizedBox(width: 12),
                    Flexible(
                      child: Text(
                        formatRupiah(_totalBayar),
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
          if (_errorMessage != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.red50,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: AppColors.red500.withValues(alpha: 0.3),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.error_outline,
                    size: 18,
                    color: AppColors.red600,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _errorMessage!,
                      style: const TextStyle(
                        fontFamily: 'Gilroy',
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: AppColors.red600,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _submitting ? null : _handlePilihMetodeBayar,
            child: Text(_submitting ? 'Menyimpan...' : 'Pilih Metode Bayar'),
          ),
        ],
      ),
    );
  }
}

class _TinjauanCard extends StatelessWidget {
  const _TinjauanCard({required this.child});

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

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.start,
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
