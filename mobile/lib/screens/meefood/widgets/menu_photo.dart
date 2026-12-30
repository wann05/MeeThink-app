import 'package:flutter/material.dart';

import '../../../theme/app_theme.dart';
import '../../../utils/url_gambar.dart';

class MenuPhoto extends StatefulWidget {
  const MenuPhoto({
    super.key,
    required this.foto,
    required this.kategori,
    this.width,
    this.height = 88,
    this.borderRadius = 8,
    this.iconSize = 32,
  });

  final String foto;
  final String kategori;
  final double? width;
  final double height;
  final double borderRadius;
  final double iconSize;

  @override
  State<MenuPhoto> createState() => _MenuPhotoState();
}

class _MenuPhotoState extends State<MenuPhoto> {
  late String _src;
  bool _triedFallback = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _resetSource();
  }

  @override
  void didUpdateWidget(covariant MenuPhoto oldWidget) {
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
      width: widget.width,
      height: widget.height,
      decoration: BoxDecoration(
        color: AppColors.thinPurple,
        borderRadius: BorderRadius.circular(widget.borderRadius),
      ),
      clipBehavior: Clip.antiAlias,
      child: _failed
          ? Center(
              child: Icon(
                placeholderIcon,
                size: widget.iconSize,
                color: AppColors.lightPurple,
              ),
            )
          : Image.network(
              _src,
              fit: BoxFit.cover,
              width: widget.width ?? double.infinity,
              height: widget.height,
              errorBuilder: (_, __, ___) {
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (mounted) _handleError();
                });
                return Center(
                  child: Icon(
                    placeholderIcon,
                    size: widget.iconSize,
                    color: AppColors.lightPurple,
                  ),
                );
              },
            ),
    );
  }
}
