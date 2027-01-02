import pathlib

p = pathlib.Path('lib/screens/profil/profil_screen.dart')
s = p.read_text(encoding='utf-8')
idx = s.find('class _UbahPasswordDialog')
assert idx > 0
bottom = s[idx:]
bottom = bottom.replace('_cardShape()', '_dialogShape()')

top = r"""import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../models/user.dart';
import '../../providers/auth_provider.dart';
import '../../services/api_service.dart';
import '../../theme/app_theme.dart';

class ProfilScreen extends StatefulWidget {
  const ProfilScreen({super.key, this.api});

  final ApiService? api;

  @override
  State<ProfilScreen> createState() => _ProfilScreenState();
}

class _ProfilScreenState extends State<ProfilScreen> {
  AuthProvider? _auth;
  bool _ownsAuth = false;
  User? _cachedUser;

  @override
  void initState() {
    super.initState();
    _auth = _resolveAuth();
    _cachedUser = _auth?.user;
    if (_auth != null) {
      _loadUser();
    }
  }

  AuthProvider? _resolveAuth() {
    try {
      return context.read<AuthProvider>();
    } on ProviderNotFoundException {
      // Fallback to ApiService if AuthProvider is not mounted above.
    }

    ApiService? api = widget.api;
    if (api == null) {
      try {
        api = context.read<ApiService>();
      } on ProviderNotFoundException {
        return null;
      }
    }

    _ownsAuth = true;
    return AuthProvider(apiService: api);
  }

  Future<void> _loadUser() async {
    final auth = _auth;
    if (auth == null) return;
    await auth.refreshUser();
    if (!mounted) return;
    final user = auth.user;
    if (user != null) {
      setState(() => _cachedUser = user);
    }
  }

  @override
  void dispose() {
    if (_ownsAuth) {
      _auth?.dispose();
    }
    super.dispose();
  }

  void _openInformasiPribadi() {
    final auth = _auth;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _InformasiPribadiScreen(
          auth: auth,
          initialUser: _cachedUser ?? auth?.user,
          onUserUpdated: (user) {
            if (!mounted) return;
            setState(() => _cachedUser = user);
          },
        ),
      ),
    );
  }

  Future<void> _openChangePasswordDialog() async {
    final auth = _auth;
    if (auth == null) return;
    await showDialog<void>(
      context: context,
      builder: (_) => _UbahPasswordDialog(
        auth: auth,
        onForgotPassword: () {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Fitur lupa password di aplikasi belum tersedia. Silakan gunakan halaman web MeeThink.',
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _openChangeEmailDialog() async {
    final auth = _auth;
    if (auth == null) return;
    final currentEmail = (_cachedUser ?? auth.user)?.email ?? '';
    final updated = await showDialog<User>(
      context: context,
      builder: (_) => _UbahEmailDialog(
        auth: auth,
        currentEmail: currentEmail,
      ),
    );
    if (updated != null && mounted) {
      setState(() => _cachedUser = updated);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Email berhasil diperbarui.')),
      );
    }
  }

  Future<void> _openHelpSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.white,
      elevation: 0,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => const _PusatBantuanSheet(),
    );
  }

  Future<void> _openLogoutDialog() async {
    final auth = _auth;
    if (auth == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.white,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        shape: _dialogShape(),
        title: const Text(
          'Keluar dari Akun?',
          style: TextStyle(
            fontFamily: 'Gilroy',
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: AppColors.textHeading,
          ),
        ),
        content: const Text(
          'Kamu perlu login kembali untuk mengakses akun meeThink.',
          style: TextStyle(
            fontFamily: 'Gilroy',
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: AppColors.text,
            height: 1.4,
          ),
        ),
        actions: [
          TextButton(
            key: const Key('cancel-logout-button'),
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            key: const Key('confirm-logout-button'),
            style: FilledButton.styleFrom(minimumSize: const Size(0, 42)),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Keluar'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await auth.logout();
    }
  }

  Future<void> _openDeleteAccountDialog() async {
    final auth = _auth;
    if (auth == null) return;
    await showDialog<void>(
      context: context,
      builder: (_) => _HapusAkunDialog(auth: auth),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = _auth?.user ?? _cachedUser;
    final name = (user?.name ?? '').trim().isNotEmpty ? user!.name : 'Nama Pengguna';
    final email = (user?.email ?? '').trim().isNotEmpty ? user!.email : 'email@contoh.com';

    return Scaffold(
      backgroundColor: const Color(0xFFF5F6FA),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 32, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Profil',
                style: TextStyle(
                  fontFamily: 'Gilroy',
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textHeading,
                ),
              ),
              const SizedBox(height: 16),
              _CardShell(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                child: Row(
                  children: [
                    _ProfileAvatar(user: user),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamily: 'Gilroy',
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textHeading,
                              height: 1.3,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            email,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamily: 'Gilroy',
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: AppColors.text,
                              height: 1.3,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              const _GroupTitle('Pengaturan Akun'),
              const SizedBox(height: 10),
              _CardShell(
                child: Column(
                  children: [
                    _MenuRow(
                      key: const Key('profil-informasi-pribadi-tile'),
                      icon: LucideIcons.userRound,
                      label: 'Informasi Pribadi',
                      onTap: _openInformasiPribadi,
                    ),
                    _MenuRow(
                      key: const Key('profil-ubah-password-tile'),
                      icon: LucideIcons.lockKeyhole,
                      label: 'Ubah Password',
                      onTap: _auth == null ? null : _openChangePasswordDialog,
                    ),
                    _MenuRow(
                      key: const Key('profil-ubah-email-tile'),
                      icon: LucideIcons.mail,
                      label: 'Ubah Email',
                      onTap: _auth == null ? null : _openChangeEmailDialog,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              const _GroupTitle('Bantuan'),
              const SizedBox(height: 10),
              _CardShell(
                child: Column(
                  children: [
                    _MenuRow(
                      key: const Key('profil-pusat-bantuan-tile'),
                      icon: LucideIcons.circleQuestionMark,
                      label: 'Pusat Bantuan',
                      onTap: _openHelpSheet,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              const _GroupTitle('Akun'),
              const SizedBox(height: 10),
              _CardShell(
                child: Column(
                  children: [
                    _MenuRow(
                      key: const Key('profil-logout-tile'),
                      icon: LucideIcons.logOut,
                      label: 'Keluar',
                      onTap: _auth == null ? null : _openLogoutDialog,
                    ),
                    _MenuRow(
                      key: const Key('profil-hapus-akun-button'),
                      icon: LucideIcons.trash2,
                      label: 'Hapus Akun',
                      danger: true,
                      onTap: _auth == null ? null : _openDeleteAccountDialog,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InformasiPribadiScreen extends StatefulWidget {
  const _InformasiPribadiScreen({
    required this.auth,
    required this.initialUser,
    required this.onUserUpdated,
  });

  final AuthProvider? auth;
  final User? initialUser;
  final ValueChanged<User> onUserUpdated;

  @override
  State<_InformasiPribadiScreen> createState() => _InformasiPribadiScreenState();
}

class _InformasiPribadiScreenState extends State<_InformasiPribadiScreen> {
  late TextEditingController _nameController;
  late TextEditingController _phoneController;
  User? _user;
  bool _isEditing = false;

  @override
  void initState() {
    super.initState();
    _user = widget.initialUser ?? widget.auth?.user;
    _nameController = TextEditingController(text: _user?.name ?? '');
    _phoneController = TextEditingController(text: _user?.phone ?? '');
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  void _syncControllers(User? user) {
    _user = user;
    _nameController.text = user?.name ?? '';
    _phoneController.text = user?.phone ?? '';
  }

  void _toggleEdit() {
    if (_isEditing) {
      final current = _user;
      if (current != null) {
        final updated = current.copyWith(
          name: _nameController.text.trim().isEmpty ? current.name : _nameController.text.trim(),
          phone: _phoneController.text.trim(),
        );
        _syncControllers(updated);
        widget.onUserUpdated(updated);
        widget.auth?.setUser(updated);
      }
      setState(() => _isEditing = false);
    } else {
      _syncControllers(_user);
      setState(() => _isEditing = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = _user ?? widget.auth?.user;
    final joinedAt = user?.joinedAt;
    final joinedText = joinedAt != null ? _formatDate(joinedAt) : '-';

    return Scaffold(
      backgroundColor: const Color(0xFFF5F6FA),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 32, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  InkWell(
                    onTap: () => Navigator.of(context).maybePop(),
                    borderRadius: BorderRadius.circular(20),
                    child: const Padding(
                      padding: EdgeInsets.all(4),
                      child: Icon(LucideIcons.chevronLeft, size: 24, color: AppColors.textHeading),
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Expanded(
                    child: Text(
                      'Informasi Pribadi',
                      style: TextStyle(
                        fontFamily: 'Gilroy',
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textHeading,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _CardShell(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
                child: Column(
                  children: [
                    _InfoRow(label: 'Nama', value: _isEditing ? null : (user?.name ?? '-'), controller: _isEditing ? _nameController : null),
                    const Divider(height: 1, color: Color(0xFFF0F0F2)),
                    _InfoRow(label: 'Email', value: user?.email ?? '-'),
                    const Divider(height: 1, color: Color(0xFFF0F0F2)),
                    _InfoRow(label: 'Telepon', value: _isEditing ? null : ((user?.phone ?? '').isEmpty ? '-' : user!.phone), controller: _isEditing ? _phoneController : null, keyboardType: TextInputType.phone),
                    const Divider(height: 1, color: Color(0xFFF0F0F2)),
                    _InfoRow(label: 'Bergabung', value: joinedText),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                height: 48,
                child: FilledButton(
                  onPressed: _toggleEdit,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(24),
                    ),
                    textStyle: const TextStyle(
                      fontFamily: 'Gilroy',
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(_isEditing ? LucideIcons.check : LucideIcons.pencil, size: 18, color: Colors.white),
                      const SizedBox(width: 8),
                      Text(_isEditing ? 'Simpan' : 'Edit Profil'),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProfileAvatar extends StatelessWidget {
  const _ProfileAvatar({required this.user});

  final User? user;

  @override
  Widget build(BuildContext context) {
    final photoUrl = user?.profilePicture;
    final hasPhoto = photoUrl != null && photoUrl.isNotEmpty;
    final initials = _initials(user?.name);

    return Container(
      width: 52,
      height: 52,
      decoration: const BoxDecoration(
        color: Color(0xFFF0EEFF),
        shape: BoxShape.circle,
      ),
      clipBehavior: Clip.antiAlias,
      alignment: Alignment.center,
      child: hasPhoto
          ? Image.network(
              photoUrl,
              width: 52,
              height: 52,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => _InitialsText(initials: initials),
            )
          : _InitialsText(initials: initials),
    );
  }
}

class _InitialsText extends StatelessWidget {
  const _InitialsText({required this.initials});
  final String initials;

  @override
  Widget build(BuildContext context) {
    return Text(
      initials,
      style: const TextStyle(
        fontFamily: 'Gilroy',
        fontSize: 16,
        fontWeight: FontWeight.w700,
        color: Color(0xFF5B3FD9),
      ),
    );
  }
}

String _initials(String? name) {
  final trimmed = (name ?? '').trim();
  if (trimmed.isEmpty) return 'U';
  final parts = trimmed.split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
  if (parts.length == 1) {
    final first = parts.first;
    return first.substring(0, first.length >= 2 ? 2 : 1).toUpperCase();
  }
  return (parts[0][0] + parts[1][0]).toUpperCase();
}

class _CardShell extends StatelessWidget {
  const _CardShell({required this.child, this.padding});

  final Widget child;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(20),
      ),
      padding: padding ?? const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: child,
    );
  }
}

class _GroupTitle extends StatelessWidget {
  const _GroupTitle(this.title);
  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Text(
        title,
        style: const TextStyle(
          fontFamily: 'Gilroy',
          fontSize: 16,
          fontWeight: FontWeight.w700,
          color: AppColors.textHeading,
        ),
      ),
    );
  }
}

class _MenuRow extends StatelessWidget {
  const _MenuRow({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.danger = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final color = danger ? const Color(0xFFDC2626) : AppColors.textHeading;
    return InkWell(
      onTap: onTap,
      child: SizedBox(
        height: 48,
        child: Row(
          children: [
            Icon(icon, size: 20, color: color),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontFamily: 'Gilroy',
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: color,
                ),
              ),
            ),
            Icon(LucideIcons.chevronRight, size: 18, color: color),
          ],
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.label,
    this.value,
    this.controller,
    this.keyboardType,
  });

  final String label;
  final String? value;
  final TextEditingController? controller;
  final TextInputType? keyboardType;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Row(
        children: [
          SizedBox(
            width: 96,
            child: Text(
              label,
              style: const TextStyle(
                fontFamily: 'Gilroy',
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: AppColors.text,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: controller != null
                ? TextField(
                    controller: controller,
                    keyboardType: keyboardType,
                    textAlign: TextAlign.right,
                    style: const TextStyle(
                      fontFamily: 'Gilroy',
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textHeading,
                    ),
                    decoration: const InputDecoration(
                      isDense: true,
                      contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      border: OutlineInputBorder(),
                    ),
                  )
                : Text(
                    value ?? '-',
                    textAlign: TextAlign.right,
                    style: const TextStyle(
                      fontFamily: 'Gilroy',
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textHeading,
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

String _formatDate(String raw) {
  final dt = DateTime.tryParse(raw);
  if (dt == null) return raw;
  const months = [
    'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
    'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember'
  ];
  final d = dt.toLocal();
  return '${d.day} ${months[d.month - 1]} ${d.year}';
}

RoundedRectangleBorder _dialogShape() => RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(20),
      side: const BorderSide(color: AppColors.border),
    );

BoxDecoration _cardDecoration() => BoxDecoration(
      color: AppColors.white,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: AppColors.border),
    );
"""

p.write_text(top + bottom, encoding='utf-8')
print('ok', len(top + bottom))
