import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/ruangan.dart';
import '../../services/api_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/format.dart';
import '../../utils/jadwal.dart';
import '../../widgets/denah_ruangan.dart';
import '../../widgets/jenis_badge.dart';
import '../../widgets/status_badge.dart';

class DetailPesananResult {
  const DetailPesananResult({
    required this.room,
    required this.date,
    required this.startTime,
    required this.endTime,
    required this.duration,
    required this.selectedSeat,
    required this.total,
  });

  final Ruangan room;
  final String date; // YYYY-MM-DD
  final String startTime;
  final String endTime;
  final int duration;
  final String? selectedSeat;
  final int total;
}

class LangkahPemesanan extends StatelessWidget {
  const LangkahPemesanan({
    super.key,
    this.currentStep = 1,
  });

  final int currentStep;

  static const List<String> _labels = [
    'Detail Pesanan',
    'Tinjauan',
    'Pilih Metode Bayar',
  ];

  @override
  Widget build(BuildContext context) {
    final activeStep = currentStep.clamp(1, _labels.length);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(AppTheme.radius),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < _labels.length; i++)
            Expanded(
              child: _LangkahItem(
                stepNumber: i + 1,
                label: _labels[i],
                isActive: i + 1 == activeStep,
                isCompleted: i + 1 < activeStep,
                showLeftLine: i > 0,
                showRightLine: i < _labels.length - 1,
                leftLineActive: i < activeStep,
                rightLineActive: i + 1 < activeStep,
              ),
            ),
        ],
      ),
    );
  }
}

class _LangkahItem extends StatelessWidget {
  const _LangkahItem({
    required this.stepNumber,
    required this.label,
    required this.isActive,
    required this.isCompleted,
    required this.showLeftLine,
    required this.showRightLine,
    required this.leftLineActive,
    required this.rightLineActive,
  });

  final int stepNumber;
  final String label;
  final bool isActive;
  final bool isCompleted;
  final bool showLeftLine;
  final bool showRightLine;
  final bool leftLineActive;
  final bool rightLineActive;

  @override
  Widget build(BuildContext context) {
    final filled = isActive || isCompleted;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: showLeftLine
                  ? Container(
                      height: 1.5,
                      color: leftLineActive
                          ? AppColors.primary
                          : AppColors.border,
                    )
                  : const SizedBox.shrink(),
            ),
            Container(
              width: 28,
              height: 28,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: filled ? AppColors.primary : AppColors.white,
                border: Border.all(
                  color: filled ? AppColors.primary : AppColors.border,
                ),
              ),
              child: Text(
                '$stepNumber',
                style: TextStyle(
                  fontFamily: 'Gilroy',
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: filled ? AppColors.white : AppColors.text,
                ),
              ),
            ),
            Expanded(
              child: showRightLine
                  ? Container(
                      height: 1.5,
                      color: rightLineActive
                          ? AppColors.primary
                          : AppColors.border,
                    )
                  : const SizedBox.shrink(),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          label,
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontFamily: 'Gilroy',
            fontSize: 11,
            fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
            color: isActive ? AppColors.textHeading : AppColors.text,
            height: 1.25,
          ),
        ),
      ],
    );
  }
}

class DetailPesananScreen extends StatefulWidget {
  const DetailPesananScreen({
    super.key,
    required this.room,
    required this.onLanjutkan,
    this.now,
    this.api,
  });

  final Ruangan room;
  final FutureOr<void> Function(DetailPesananResult) onLanjutkan;
  final DateTime? now;
  final ApiService? api;

  @override
  State<DetailPesananScreen> createState() => _DetailPesananScreenState();
}

class _DetailPesananScreenState extends State<DetailPesananScreen> {
  static const List<String> _defaultCatatanPembayaran = [
    'Pemesanan yang sudah dikonfirmasi tidak dapat dibatalkan.',
    'Pembayaran yang sudah dilakukan tidak dapat dikembalikan.',
    'Pemesanan yang tidak dihadiri tetap dihitung terpakai.',
  ];

  static const List<String> _defaultCatatanPenggunaan = [
    'Meja yang sudah dipesan tidak dapat ditukar dengan meja lain.',
    'Jadwal dan meja yang dipilih saat pemesanan berlaku sampai sesi selesai.',
  ];

  late final ApiService _api;
  late DateTime _date;
  late String _startTime;
  late String _endTime;
  String? _selectedSeat;
  List<String> _occupiedCodes = const [];
  List<String> _catatanPembayaran = _defaultCatatanPembayaran;
  List<String> _catatanPenggunaan = _defaultCatatanPenggunaan;
  bool _loadingOccupied = false;
  bool _submitting = false;
  int _occupiedRequestId = 0;

  DateTime get _now => widget.now ?? DateTime.now();

  int get _duration => jamKe(_endTime) - jamKe(_startTime);

  bool get _isValidTime => _duration > 0;

  int get _total => _isValidTime ? widget.room.harga * _duration : 0;

  bool get _canContinue =>
      _selectedSeat != null && _isValidTime && !_submitting;

  bool get _isIndividual {
    final lower = widget.room.jenisName.toLowerCase();
    return widget.room.jenisId == '1' ||
        lower.contains('individual') ||
        lower.contains('individu');
  }

  @override
  void initState() {
    super.initState();
    _api = _resolveApi();
    final initial = jadwalAwal(_now);
    _date = initial.date;
    _startTime = initial.startTime;
    _endTime = initial.endTime;
    _loadOccupied();
    _loadCatatan();
  }

  ApiService _resolveApi() {
    if (widget.api != null) return widget.api!;
    try {
      return context.read<ApiService>();
    } on ProviderNotFoundException {
      return ApiService();
    }
  }

  List<String> _pecahCatatan(dynamic value) {
    if (value is List) {
      return value
          .map((line) => line?.toString().trim() ?? '')
          .where((line) => line.isNotEmpty)
          .toList();
    }
    return (value?.toString() ?? '')
        .split(RegExp(r'\r?\n'))
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .toList();
  }

  Future<void> _loadOccupied() async {
    if (!_isValidTime) {
      if (mounted) {
        setState(() {
          _occupiedCodes = const [];
          _loadingOccupied = false;
        });
      }
      return;
    }

    final requestId = ++_occupiedRequestId;
    setState(() => _loadingOccupied = true);

    try {
      final path =
          '/ruangan/${widget.room.id}/ketersediaan'
          '?date=${formatTanggalInput(_date)}'
          '&startTime=$_startTime&endTime=$_endTime';
      final resp = await _api.request(path);
      if (!mounted || requestId != _occupiedRequestId) return;

      final data = resp['data'];
      final rawCodes = data is Map<String, dynamic>
          ? data['occupiedUnitCodes']
          : resp['occupiedUnitCodes'];
      final codes = rawCodes is List
          ? rawCodes
              .map((e) => e.toString().trim())
              .where((e) => e.isNotEmpty)
              .toList()
          : const <String>[];

      setState(() {
        _occupiedCodes = codes;
        if (_selectedSeat != null && _occupiedCodes.contains(_selectedSeat)) {
          _selectedSeat = null;
        }
      });
    } on SessionRejectedException {
      if (!mounted || requestId != _occupiedRequestId) return;
      Navigator.of(context).popUntil((route) => route.isFirst);
    } catch (_) {
      if (!mounted || requestId != _occupiedRequestId) return;
      setState(() {
        _occupiedCodes = const [];
      });
    } finally {
      if (mounted && requestId == _occupiedRequestId) {
        setState(() => _loadingOccupied = false);
      }
    }
  }

  Future<void> _loadCatatan() async {
    try {
      final resp = await _api.request('/ruangan/catatan-reservasi');
      if (!mounted) return;
      final data = resp['data'] is Map<String, dynamic>
          ? resp['data'] as Map<String, dynamic>
          : resp;
      final pembayaran = _pecahCatatan(data['catatan_pembayaran']);
      final penggunaan = _pecahCatatan(data['catatan_penggunaan']);
      setState(() {
        if (pembayaran.isNotEmpty) _catatanPembayaran = pembayaran;
        if (penggunaan.isNotEmpty) _catatanPenggunaan = penggunaan;
      });
    } on SessionRejectedException {
      if (!mounted) return;
      Navigator.of(context).popUntil((route) => route.isFirst);
    } catch (_) {
      // keep local fallback notes
    }
  }

  void _onDateChanged(DateTime next) {
    final jadwalBaru = sesuaikanSaatGantiTanggal(
      nextDate: next,
      startTime: _startTime,
      endTime: _endTime,
      now: _now,
    );
    setState(() {
      _date = jadwalBaru.date;
      _startTime = jadwalBaru.startTime;
      _endTime = jadwalBaru.endTime;
    });
    _loadOccupied();
  }

  void _onStartChanged(String? next) {
    if (next == null || next == _startTime) return;
    final nextHour = jamKe(next);
    final endHour = jamKe(_endTime);
    var nextEnd = _endTime;
    if (nextHour >= endHour) {
      final advanced = (nextHour + 1).clamp(8, 22);
      nextEnd = '${advanced.toString().padLeft(2, '0')}:00';
    }
    setState(() {
      _startTime = next;
      _endTime = nextEnd;
    });
    _loadOccupied();
  }

  void _onEndChanged(String? next) {
    if (next == null || next == _endTime) return;
    if (jamKe(next) <= jamKe(_startTime)) return;
    setState(() => _endTime = next);
    _loadOccupied();
  }

  void _onSeatSelected(String seatId) {
    if (_occupiedCodes.contains(seatId)) return;
    setState(() => _selectedSeat = seatId);
  }

  Future<void> _onContinue() async {
    if (_submitting) return;
    if (!_isValidTime) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Durasi minimal 1 jam')),
      );
      return;
    }
    if (_selectedSeat == null) return;

    final result = DetailPesananResult(
      room: widget.room,
      date: formatTanggalInput(_date),
      startTime: _startTime,
      endTime: _endTime,
      duration: _duration,
      selectedSeat: _selectedSeat,
      total: _total,
    );
    setState(() => _submitting = true);
    try {
      await widget.onLanjutkan(result);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _pickDate() async {
    final today = hariJakarta(_now);
    final initialDate = _date.isBefore(today) ? today : _date;
    final picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: today,
      lastDate: today.add(const Duration(days: 365)),
    );
    if (picked != null) _onDateChanged(picked);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.thinPurple,
      appBar: AppBar(
        title: const Text('Detail Pesanan'),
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
            const LangkahPemesanan(currentStep: 1),
            const SizedBox(height: 12),
            _detailRuanganSection(),
            const SizedBox(height: 12),
            _jadwalSection(),
            const SizedBox(height: 12),
            _denahSection(),
            const SizedBox(height: 12),
            _catatanSection(),
            const SizedBox(height: 12),
            _summaryCard(),
          ],
        ),
      ),
    );
  }

  Widget _detailRuanganSection() {
    return _SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.room.nama.isEmpty ? 'Ruangan' : widget.room.nama,
            style: const TextStyle(
              fontFamily: 'Gilroy',
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: AppColors.textHeading,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (widget.room.jenisName.isNotEmpty)
                JenisBadge(jenis: widget.room.jenisName),
              widget.room.isBookable
                  ? Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.emerald50,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        widget.room.statusLabel,
                        style: const TextStyle(
                          fontFamily: 'Gilroy',
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          height: 1,
                          color: AppColors.emerald700,
                        ),
                      ),
                    )
                  : StatusBadge(status: widget.room.statusLabel),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            widget.room.kapasitasLabel,
            style: const TextStyle(
              fontFamily: 'Gilroy',
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: AppColors.text,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '${formatRupiah(widget.room.harga)} / jam',
            style: const TextStyle(
              fontFamily: 'Gilroy',
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: AppColors.brightPurple,
            ),
          ),
        ],
      ),
    );
  }

  Widget _jadwalSection() {
    final now = _now;

    return _SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Jadwal Penggunaan',
            style: TextStyle(
              fontFamily: 'Gilroy',
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppColors.textHeading,
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Tanggal',
            style: TextStyle(
              fontFamily: 'Gilroy',
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.textHeading,
            ),
          ),
          const SizedBox(height: 6),
          InkWell(
            key: const Key('date-picker-button'),
            onTap: _pickDate,
            borderRadius: BorderRadius.circular(AppTheme.radius),
            child: Container(
              height: 48,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: AppColors.white,
                borderRadius: BorderRadius.circular(AppTheme.radius),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.calendar_today_outlined,
                    size: 18,
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      formatTanggalTampil(_date),
                      style: const TextStyle(
                        fontFamily: 'Gilroy',
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: AppColors.textHeading,
                      ),
                    ),
                  ),
                  const Icon(
                    Icons.keyboard_arrow_down,
                    size: 20,
                    color: AppColors.text,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Jam Mulai',
                      style: TextStyle(
                        fontFamily: 'Gilroy',
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textHeading,
                      ),
                    ),
                    const SizedBox(height: 6),
                    DropdownButtonFormField<String>(
                      key: ValueKey('start-$_startTime'),
                      initialValue: _startTime,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        isDense: true,
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 12,
                        ),
                      ),
                      items: jamOptions.map((t) {
                        final disabled = jamSudahLewat(_date, t, now);
                        return DropdownMenuItem<String>(
                          value: t,
                          enabled: !disabled,
                          child: Text(
                            t,
                            style: TextStyle(
                              fontFamily: 'Gilroy',
                              fontSize: 14,
                              color: disabled
                                  ? AppColors.inputPlaceholder
                                  : AppColors.textHeading,
                            ),
                          ),
                        );
                      }).toList(),
                      onChanged: _onStartChanged,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Jam Selesai',
                      style: TextStyle(
                        fontFamily: 'Gilroy',
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textHeading,
                      ),
                    ),
                    const SizedBox(height: 6),
                    DropdownButtonFormField<String>(
                      key: ValueKey('end-$_endTime'),
                      initialValue: _endTime,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        isDense: true,
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 12,
                        ),
                      ),
                      items: jamOptions.map((t) {
                        final disabled = jamKe(t) <= jamKe(_startTime);
                        return DropdownMenuItem<String>(
                          value: t,
                          enabled: !disabled,
                          child: Text(
                            t,
                            style: TextStyle(
                              fontFamily: 'Gilroy',
                              fontSize: 14,
                              color: disabled
                                  ? AppColors.inputPlaceholder
                                  : AppColors.textHeading,
                            ),
                          ),
                        );
                      }).toList(),
                      onChanged: _onEndChanged,
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (!_isValidTime)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text(
                'Jam selesai harus lebih besar dari jam mulai.',
                style: TextStyle(
                  fontFamily: 'Gilroy',
                  fontSize: 12,
                  color: AppColors.red600,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _denahSection() {
    return _SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  _isIndividual ? 'Pilih Meja' : 'Pilih Unit Ruangan',
                  style: const TextStyle(
                    fontFamily: 'Gilroy',
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textHeading,
                  ),
                ),
              ),
              if (_loadingOccupied)
                const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
            ],
          ),
          const SizedBox(height: 10),
          DenahRuanganWidget(
            room: widget.room,
            selectedSeat: _selectedSeat,
            onSeatSelected: _onSeatSelected,
            occupiedCodes: _occupiedCodes,
          ),
        ],
      ),
    );
  }

  Widget _catatanSection() {
    return _SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Catatan Reservasi',
            style: TextStyle(
              fontFamily: 'Gilroy',
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppColors.textHeading,
            ),
          ),
          const SizedBox(height: 10),
          _noteSection('Pembayaran', _catatanPembayaran),
          const SizedBox(height: 10),
          _noteSection('Penggunaan Ruangan', _catatanPenggunaan),
        ],
      ),
    );
  }

  Widget _noteSection(String title, List<String> lines) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontFamily: 'Gilroy',
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: AppColors.textHeading,
          ),
        ),
        const SizedBox(height: 4),
        for (final line in lines)
          Padding(
            padding: const EdgeInsets.only(bottom: 3),
            child: Text(
              line,
              style: const TextStyle(
                fontFamily: 'Gilroy',
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: AppColors.text,
                height: 1.4,
              ),
            ),
          ),
      ],
    );
  }

  Widget _summaryCard() {
    final unitLabel = _isIndividual ? 'Meja' : 'Kode Ruangan';
    final selectedText = _selectedSeat ?? '-';

    return _SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Ringkasan',
            style: TextStyle(
              fontFamily: 'Gilroy',
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppColors.textHeading,
            ),
          ),
          const SizedBox(height: 10),
          _SummaryRow(label: 'Tanggal', value: formatTanggalTampil(_date)),
          const SizedBox(height: 6),
          _SummaryRow(label: 'Jam', value: '$_startTime - $_endTime'),
          const SizedBox(height: 6),
          _SummaryRow(
            label: 'Durasi',
            value: _isValidTime ? '$_duration jam' : '-',
          ),
          const SizedBox(height: 6),
          _SummaryRow(label: unitLabel, value: selectedText),
          const Divider(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Total',
                style: TextStyle(
                  fontFamily: 'Gilroy',
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textHeading,
                ),
              ),
              Text(
                formatRupiah(_total),
                style: const TextStyle(
                  fontFamily: 'Gilroy',
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: AppColors.brightPurple,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _canContinue ? _onContinue : null,
            child: Text(_submitting ? 'Menyiapkan...' : 'Lanjutkan'),
          ),
        ],
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.child});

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

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({required this.label, required this.value});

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
            overflow: TextOverflow.ellipsis,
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
