import 'dart:async';

import 'package:flutter/material.dart';

import '../../models/ruangan.dart';
import '../../theme/app_theme.dart';
import '../../utils/format.dart';
import '../../widgets/jenis_badge.dart';
import '../../widgets/status_badge.dart';

class DetailRuanganScreen extends StatefulWidget {
  const DetailRuanganScreen({
    super.key,
    required this.room,
    required this.onPesan,
  });

  final Ruangan room;
  final FutureOr<void> Function(Ruangan) onPesan;

  @override
  State<DetailRuanganScreen> createState() => _DetailRuanganScreenState();
}

class _DetailRuanganScreenState extends State<DetailRuanganScreen> {
  final PageController _galleryController = PageController();
  int _galleryPage = 0;
  bool _submitting = false;

  @override
  void dispose() {
    _galleryController.dispose();
    super.dispose();
  }

  Future<void> _handlePesan() async {
    if (_submitting || !widget.room.isBookable) return;
    setState(() => _submitting = true);
    try {
      await widget.onPesan(widget.room);
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final room = widget.room;
    final photos = room.photos;

    return Scaffold(
      backgroundColor: AppColors.thinPurple,
      appBar: AppBar(
        title: const Text('Detail Ruangan'),
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.only(bottom: 16),
              children: [
                SizedBox(
                  height: 220,
                  child: photos.isEmpty
                      ? const _GalleryPlaceholder()
                      : PageView.builder(
                          controller: _galleryController,
                          itemCount: photos.length,
                          onPageChanged: (index) {
                            setState(() => _galleryPage = index);
                          },
                          itemBuilder: (_, index) => Image.network(
                            photos[index],
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) =>
                                const _GalleryPlaceholder(),
                          ),
                        ),
                ),
                if (photos.length > 1)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(photos.length, (index) {
                        final active = index == _galleryPage;
                        return AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          width: active ? 16 : 6,
                          height: 6,
                          decoration: BoxDecoration(
                            color: active
                                ? AppColors.brightPurple
                                : AppColors.border,
                            borderRadius: BorderRadius.circular(3),
                          ),
                        );
                      }),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppTheme.edgePadding,
                    16,
                    AppTheme.edgePadding,
                    0,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _HeaderCard(room: room),
                      const SizedBox(height: 12),
                      if (room.caption.isNotEmpty || room.deskripsi.isNotEmpty)
                        _SectionCard(
                          title: 'Deskripsi',
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (room.caption.isNotEmpty)
                                Text(
                                  room.caption,
                                  style: const TextStyle(
                                    fontFamily: 'Gilroy',
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textHeading,
                                    height: 1.4,
                                  ),
                                ),
                              if (room.caption.isNotEmpty &&
                                  room.deskripsi.isNotEmpty)
                                const SizedBox(height: 6),
                              if (room.deskripsi.isNotEmpty)
                                Text(
                                  room.deskripsi,
                                  style: const TextStyle(
                                    fontFamily: 'Gilroy',
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                    color: AppColors.text,
                                    height: 1.5,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      if (room.fasilitas.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        _SectionCard(
                          title: 'Fasilitas',
                          child: Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: room.fasilitas.map((item) {
                              return Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.thinPurple,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.check_circle_outline,
                                      size: 14,
                                      color: AppColors.brightPurple,
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      item,
                                      style: const TextStyle(
                                        fontFamily: 'Gilroy',
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.textHeading,
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                      ],
                      if (room.aturanPenggunaan.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        _SectionCard(
                          title: 'Aturan Penggunaan',
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              for (var i = 0;
                                  i < room.aturanPenggunaan.length;
                                  i++)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 4),
                                  child: Text(
                                    '${i + 1}. ${room.aturanPenggunaan[i]}',
                                    style: const TextStyle(
                                      fontFamily: 'Gilroy',
                                      fontSize: 13,
                                      fontWeight: FontWeight.w500,
                                      color: AppColors.text,
                                      height: 1.5,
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
              ],
            ),
          ),
          _BottomBar(
            bookable: room.isBookable,
            submitting: _submitting,
            onPressed: _handlePesan,
          ),
        ],
      ),
    );
  }
}

class _HeaderCard extends StatelessWidget {
  const _HeaderCard({required this.room});

  final Ruangan room;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(AppTheme.radius),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            room.nama.isEmpty ? 'Ruangan' : room.nama,
            style: const TextStyle(
              fontFamily: 'Gilroy',
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: AppColors.textHeading,
              height: 1.2,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (room.jenisName.isNotEmpty)
                JenisBadge(jenis: room.jenisName),
              room.isBookable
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
                        room.statusLabel,
                        style: const TextStyle(
                          fontFamily: 'Gilroy',
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          height: 1,
                          color: AppColors.emerald700,
                        ),
                      ),
                    )
                  : StatusBadge(status: room.statusLabel),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              const Icon(
                Icons.people_outline,
                size: 18,
                color: AppColors.text,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  room.kapasitasLabel,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'Gilroy',
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: AppColors.text,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            '${formatRupiah(room.harga)} / jam',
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
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(AppTheme.radius),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontFamily: 'Gilroy',
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppColors.textHeading,
            ),
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({
    required this.bookable,
    required this.submitting,
    required this.onPressed,
  });

  final bool bookable;
  final bool submitting;
  final VoidCallback onPressed;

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
        border: Border(
          top: BorderSide(color: AppColors.border),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!bookable)
            const Padding(
              padding: EdgeInsets.only(bottom: 8),
              child: Text(
                'Ruangan ini sedang tidak dapat dipesan.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Gilroy',
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: AppColors.text,
                ),
              ),
            ),
          FilledButton(
            onPressed: bookable && !submitting ? onPressed : null,
            child: Text(submitting ? 'Menyiapkan...' : 'Pesan Sekarang'),
          ),
        ],
      ),
    );
  }
}

class _GalleryPlaceholder extends StatelessWidget {
  const _GalleryPlaceholder();

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.thinPurple,
      alignment: Alignment.center,
      child: const Icon(
        Icons.meeting_room_outlined,
        size: 56,
        color: AppColors.lightPurple,
      ),
    );
  }
}
