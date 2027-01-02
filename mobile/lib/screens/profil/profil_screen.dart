import 'package:flutter/material.dart';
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
class _UbahPasswordDialog extends StatefulWidget {
  const _UbahPasswordDialog({
    required this.auth,
    required this.onForgotPassword,
  });

  final AuthProvider auth;
  final VoidCallback onForgotPassword;

  @override
  State<_UbahPasswordDialog> createState() => _UbahPasswordDialogState();
}

class _UbahPasswordDialogState extends State<_UbahPasswordDialog> {
  final _oldController = TextEditingController();
  final _newController = TextEditingController();
  final _confirmController = TextEditingController();

  bool _obscureOld = true;
  bool _obscureNew = true;
  bool _obscureConfirm = true;
  bool _submitting = false;

  String? _oldError;
  String? _newError;
  String? _confirmError;
  String? _submitError;
  String? _successMessage;

  @override
  void dispose() {
    _oldController.dispose();
    _newController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting) return;
    final oldPw = _oldController.text;
    final newPw = _newController.text;
    final confirmPw = _confirmController.text;

    String? oldErr;
    String? newErr;
    String? confirmErr;

    if (oldPw.trim().isEmpty) {
      oldErr = 'Password lama wajib diisi.';
    }
    if (newPw.trim().isEmpty) {
      newErr = 'Password baru wajib diisi.';
    } else if (newPw.length < 8) {
      newErr = 'Password baru minimal 8 karakter.';
    }
    if (confirmPw.trim().isEmpty) {
      confirmErr = 'Konfirmasi password baru wajib diisi.';
    } else if (newPw != confirmPw) {
      confirmErr = 'Konfirmasi password baru harus sama dengan password baru.';
    }

    setState(() {
      _oldError = oldErr;
      _newError = newErr;
      _confirmError = confirmErr;
      _submitError = null;
      _successMessage = null;
    });

    if (oldErr != null || newErr != null || confirmErr != null) return;

    setState(() => _submitting = true);
    try {
      await widget.auth.changePassword(
        oldPassword: oldPw,
        newPassword: newPw,
        confirmPassword: confirmPw,
      );
      if (!mounted) return;
      _oldController.clear();
      _newController.clear();
      _confirmController.clear();
      setState(() => _successMessage = 'Password berhasil diperbarui.');
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.code == 'WRONG_PASSWORD') {
        setState(() => _oldError = e.message);
      } else if (e.code == 'GOOGLE_ACCOUNT') {
        setState(
          () => _submitError =
              '${e.message} Gunakan tombol lupa password di bawah ini.',
        );
      } else {
        setState(() => _submitError = e.message);
      }
    } on RefreshUnavailableException catch (e) {
      if (!mounted) return;
      setState(() => _submitError = e.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _submitError = 'Gagal memperbarui password.');
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.white,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      shape: _dialogShape(),
      title: const Text(
        'Ubah Password',
        style: TextStyle(
          fontFamily: 'Gilroy',
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: AppColors.textHeading,
        ),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              key: const Key('old-password-field'),
              controller: _oldController,
              obscureText: _obscureOld,
              decoration: InputDecoration(
                labelText: 'Password Lama',
                errorText: _oldError,
                suffixIcon: IconButton(
                  onPressed: () => setState(() => _obscureOld = !_obscureOld),
                  icon: Icon(
                    _obscureOld ? Icons.visibility : Icons.visibility_off,
                    size: 18,
                  ),
                ),
              ),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: _submitting ? null : widget.onForgotPassword,
                child: const Text('Lupa password lama?'),
              ),
            ),
            TextField(
              key: const Key('new-password-field'),
              controller: _newController,
              obscureText: _obscureNew,
              decoration: InputDecoration(
                labelText: 'Password Baru',
                errorText: _newError,
                suffixIcon: IconButton(
                  onPressed: () => setState(() => _obscureNew = !_obscureNew),
                  icon: Icon(
                    _obscureNew ? Icons.visibility : Icons.visibility_off,
                    size: 18,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('confirm-password-field'),
              controller: _confirmController,
              obscureText: _obscureConfirm,
              decoration: InputDecoration(
                labelText: 'Konfirmasi Password Baru',
                errorText: _confirmError,
                suffixIcon: IconButton(
                  onPressed: () =>
                      setState(() => _obscureConfirm = !_obscureConfirm),
                  icon: Icon(
                    _obscureConfirm ? Icons.visibility : Icons.visibility_off,
                    size: 18,
                  ),
                ),
              ),
            ),
            if (_submitError != null) ...[
              const SizedBox(height: 12),
              Text(
                _submitError!,
                style: const TextStyle(
                  fontFamily: 'Gilroy',
                  color: AppColors.red600,
                  fontSize: 13,
                ),
              ),
            ],
            if (_successMessage != null) ...[
              const SizedBox(height: 12),
              Text(
                _successMessage!,
                style: const TextStyle(
                  fontFamily: 'Gilroy',
                  color: AppColors.emerald700,
                  fontSize: 13,
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _submitting ? null : () => Navigator.of(context).pop(),
          child: const Text('Tutup'),
        ),
        FilledButton(
          key: const Key('submit-change-password-button'),
          style: FilledButton.styleFrom(minimumSize: const Size(0, 42)),
          onPressed: _submitting ? null : _submit,
          child: Text(_submitting ? 'Memproses...' : 'Simpan'),
        ),
      ],
    );
  }
}

class _UbahEmailDialog extends StatefulWidget {
  const _UbahEmailDialog({
    required this.auth,
    required this.currentEmail,
  });

  final AuthProvider auth;
  final String currentEmail;

  @override
  State<_UbahEmailDialog> createState() => _UbahEmailDialogState();
}

class _UbahEmailDialogState extends State<_UbahEmailDialog> {
  static final RegExp _emailPattern = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');
  static final RegExp _otpPattern = RegExp(r'^\d{6}$');

  final _emailController = TextEditingController();
  final _otpController = TextEditingController();

  bool _otpStep = false;
  bool _loading = false;
  String? _emailError;
  String? _otpError;
  String? _submitError;
  String? _infoMessage;

  @override
  void dispose() {
    _emailController.dispose();
    _otpController.dispose();
    super.dispose();
  }

  Future<void> _sendOtp() async {
    if (_loading) return;
    final target = _emailController.text.trim();
    String? err;
    if (target.isEmpty) {
      err = 'Email baru wajib diisi.';
    } else if (!_emailPattern.hasMatch(target)) {
      err = 'Format email tidak valid.';
    }

    setState(() {
      _emailError = err;
      _submitError = null;
      _infoMessage = null;
    });
    if (err != null) return;

    setState(() => _loading = true);
    try {
      await widget.auth.requestEmailChange(target);
      if (!mounted) return;
      _otpController.clear();
      setState(() {
        _otpStep = true;
        _otpError = null;
        _infoMessage = 'Kode OTP telah dikirim ke $target.';
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _submitError = e.message);
    } on RefreshUnavailableException catch (e) {
      if (!mounted) return;
      setState(() => _submitError = e.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _submitError = 'Gagal mengirim kode OTP.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _confirmOtp() async {
    if (_loading) return;
    final kode = _otpController.text.trim();
    if (!_otpPattern.hasMatch(kode)) {
      setState(() {
        _otpError = 'Kode OTP harus 6 digit angka.';
        _submitError = null;
      });
      return;
    }

    setState(() {
      _otpError = null;
      _submitError = null;
      _loading = true;
    });
    try {
      final updated = await widget.auth.confirmEmailChange(kode);
      if (!mounted) return;
      Navigator.of(context).pop(updated);
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.code == 'INVALID_OTP' ||
          e.code == 'OTP_EXPIRED' ||
          e.code == 'OTP_NOT_FOUND') {
        setState(() => _otpError = e.message);
      } else {
        setState(() => _submitError = e.message);
      }
    } on RefreshUnavailableException catch (e) {
      if (!mounted) return;
      setState(() => _submitError = e.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _submitError = 'Gagal memperbarui email.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.white,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      shape: _dialogShape(),
      title: const Text(
        'Ubah Email',
        style: TextStyle(
          fontFamily: 'Gilroy',
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: AppColors.textHeading,
        ),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Email Saat Ini',
              style: TextStyle(
                fontFamily: 'Gilroy',
                fontSize: 12,
                color: AppColors.text,
              ),
            ),
            const SizedBox(height: 4),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.thinPurple,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.border),
              ),
              child: Text(
                widget.currentEmail.isEmpty ? '-' : widget.currentEmail,
                style: const TextStyle(
                  fontFamily: 'Gilroy',
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textHeading,
                ),
              ),
            ),
            const SizedBox(height: 12),
            if (!_otpStep)
              TextField(
                key: const Key('new-email-field'),
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                decoration: InputDecoration(
                  labelText: 'Email Baru',
                  hintText: 'Masukkan alamat email baru',
                  errorText: _emailError,
                ),
              )
            else ...[
              if (_infoMessage != null) ...[
                Text(
                  _infoMessage!,
                  style: const TextStyle(
                    fontFamily: 'Gilroy',
                    fontSize: 12,
                    color: AppColors.emerald700,
                  ),
                ),
                const SizedBox(height: 10),
              ],
              TextField(
                key: const Key('email-otp-field'),
                controller: _otpController,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: 'Kode OTP',
                  hintText: 'Masukkan 6 digit kode OTP',
                  errorText: _otpError,
                ),
              ),
            ],
            if (_submitError != null) ...[
              const SizedBox(height: 10),
              Text(
                _submitError!,
                style: const TextStyle(
                  fontFamily: 'Gilroy',
                  color: AppColors.red600,
                  fontSize: 13,
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _loading ? null : () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        if (_otpStep)
          TextButton(
            key: const Key('resend-email-otp-button'),
            onPressed: _loading ? null : _sendOtp,
            child: const Text('Kirim Ulang'),
          ),
        FilledButton(
          key: Key(
            _otpStep ? 'confirm-email-otp-button' : 'send-email-otp-button',
          ),
          style: FilledButton.styleFrom(minimumSize: const Size(0, 42)),
          onPressed: _loading ? null : (_otpStep ? _confirmOtp : _sendOtp),
          child: Text(
            _loading
                ? 'Memproses...'
                : (_otpStep ? 'Konfirmasi Email' : 'Kirim Kode OTP'),
          ),
        ),
      ],
    );
  }
}

class _HapusAkunDialog extends StatefulWidget {
  const _HapusAkunDialog({required this.auth});

  final AuthProvider auth;

  @override
  State<_HapusAkunDialog> createState() => _HapusAkunDialogState();
}

class _HapusAkunDialogState extends State<_HapusAkunDialog> {
  bool _deleting = false;
  String? _error;

  Future<void> _confirmDelete() async {
    if (_deleting) return;
    setState(() {
      _deleting = true;
      _error = null;
    });
    try {
      await widget.auth.deleteAccount();
      if (!mounted) return;
      Navigator.of(context).pop();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } on RefreshUnavailableException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'Gagal menghapus akun.');
    } finally {
      if (mounted) setState(() => _deleting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.white,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      shape: _dialogShape(),
      title: const Text(
        'Hapus Akun?',
        style: TextStyle(
          fontFamily: 'Gilroy',
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: AppColors.textHeading,
        ),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Akun dan data akses kamu akan dihapus permanen. Tindakan ini tidak dapat dibatalkan.',
            style: TextStyle(
              fontFamily: 'Gilroy',
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: AppColors.text,
              height: 1.4,
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(
              _error!,
              style: const TextStyle(
                fontFamily: 'Gilroy',
                color: AppColors.red600,
                fontSize: 13,
              ),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          key: const Key('cancel-hapus-akun-button'),
          onPressed: _deleting ? null : () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        FilledButton(
          key: const Key('confirm-hapus-akun-button'),
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.red600,
            minimumSize: const Size(0, 42),
          ),
          onPressed: _deleting ? null : _confirmDelete,
          child: Text(_deleting ? 'Menghapus...' : 'Hapus Akun'),
        ),
      ],
    );
  }
}

class _PusatBantuanSheet extends StatelessWidget {
  const _PusatBantuanSheet();

  static const String _supportEmail = 'supportmeethink@gmail.com';
  static const String _supportWa = '+62 813 6331 4897';
  static const String _supportAddress = 'Surabaya, Indonesia';
  static const String _supportHours = 'Senin – Jumat, 08.00 – 17.00 WIB';

  static const List<({String q, String a})> _faqs = [
    (
      q: 'Berapa lama batas waktu pembayaran?',
      a: 'Pembayaran reservasi ruangan harus diselesaikan dalam ±15 menit, sedangkan pesanan MeeFood dengan QRIS berlaku ±10 menit.',
    ),
    (
      q: 'Bagaimana proses check-in?',
      a: 'Tunjukkan kode QR pada detail tiket di tab Tiket kepada petugas saat tiba di lokasi.',
    ),
    (
      q: 'Bagaimana cara memesan MeeFood?',
      a: 'Pemesanan MeeFood memerlukan tiket yang sudah dibayar dan belum berakhir. Pilih menu lalu bayar via QRIS atau Bayar di Kasir.',
    ),
    (
      q: 'Email OTP tidak kunjung sampai?',
      a: 'Periksa folder spam/sampah, pastikan alamat email benar, lalu tunggu 60 detik sebelum mengirim ulang.',
    ),
  ];

  void _copy(BuildContext context, String label, String value) {
    Clipboard.setData(ClipboardData(text: value));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$label disalin')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.78,
        minChildSize: 0.45,
        maxChildSize: 0.92,
        builder: (sheetContext, scrollController) {
          return ListView(
            controller: scrollController,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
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
                'Pusat Bantuan',
                style: TextStyle(
                  fontFamily: 'Gilroy',
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textHeading,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Berikut panduan singkat dan kontak dukungan MeeThink.',
                style: TextStyle(
                  fontFamily: 'Gilroy',
                  fontSize: 13,
                  color: AppColors.text,
                ),
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.thinPurple,
                  borderRadius: BorderRadius.circular(AppTheme.radius),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Kontak Dukungan',
                      style: TextStyle(
                        fontFamily: 'Gilroy',
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textHeading,
                      ),
                    ),
                    const SizedBox(height: 8),
                    _ContactRow(
                      icon: Icons.email_outlined,
                      label: _supportEmail,
                      onCopy: () => _copy(sheetContext, 'Email', _supportEmail),
                    ),
                    _ContactRow(
                      icon: Icons.phone_outlined,
                      label: _supportWa,
                      onCopy: () =>
                          _copy(sheetContext, 'Nomor WhatsApp', _supportWa),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      '$_supportAddress • $_supportHours',
                      style: TextStyle(
                        fontFamily: 'Gilroy',
                        fontSize: 12,
                        color: AppColors.text,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Pertanyaan Umum (FAQ)',
                style: TextStyle(
                  fontFamily: 'Gilroy',
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textHeading,
                ),
              ),
              const SizedBox(height: 8),
              Container(
                decoration: _cardDecoration(),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    for (var i = 0; i < _faqs.length; i++) ...[
                      if (i > 0)
                        const Divider(height: 1, color: AppColors.border),
                      ExpansionTile(
                        tilePadding: const EdgeInsets.symmetric(horizontal: 14),
                        childrenPadding:
                            const EdgeInsets.fromLTRB(14, 0, 14, 12),
                        shape: const Border(),
                        collapsedShape: const Border(),
                        title: Text(
                          _faqs[i].q,
                          style: const TextStyle(
                            fontFamily: 'Gilroy',
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textHeading,
                          ),
                        ),
                        children: [
                          Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              _faqs[i].a,
                              style: const TextStyle(
                                fontFamily: 'Gilroy',
                                fontSize: 13,
                                color: AppColors.text,
                                height: 1.4,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 14),
              OutlinedButton(
                onPressed: () => Navigator.of(sheetContext).pop(),
                child: const Text('Tutup'),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _ContactRow extends StatelessWidget {
  const _ContactRow({
    required this.icon,
    required this.label,
    required this.onCopy,
  });

  final IconData icon;
  final String label;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 16, color: AppColors.primary),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            label,
            style: const TextStyle(
              fontFamily: 'Gilroy',
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.textHeading,
            ),
          ),
        ),
        IconButton(
          tooltip: 'Salin',
          visualDensity: VisualDensity.compact,
          onPressed: onCopy,
          icon: const Icon(Icons.copy_outlined, size: 16),
        ),
      ],
    );
  }
}

extension UserX on User {
  String formatDate(String d) {
    final date = DateTime.tryParse(d);
    if (date == null) return '-';
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  }
}
