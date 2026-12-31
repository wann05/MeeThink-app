import 'package:flutter/material.dart';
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

  bool _isEditing = false;
  late TextEditingController _nameController;
  late TextEditingController _phoneController;
  User? _cachedUser;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController();
    _phoneController = TextEditingController();
    _auth = _resolveAuth();
    _syncControllers(_auth?.user);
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

  void _syncControllers(User? user) {
    if (user == null) return;
    _cachedUser = user;
    _nameController.text = user.name;
    _phoneController.text = user.phone;
  }

  Future<void> _loadUser() async {
    final auth = _auth;
    if (auth == null) return;
    await auth.refreshUser();
    if (!mounted) return;
    final user = auth.user;
    if (user != null) {
      setState(() {
        _syncControllers(user);
      });
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    if (_ownsAuth) {
      _auth?.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final user = _cachedUser ?? _auth?.user;

    return Scaffold(
      appBar: AppBar(title: const Text('Profil Saya')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppTheme.edgePadding),
        child: Column(
          children: <Widget>[
            _buildHeader(user),
            const SizedBox(height: 24),
            _buildInfoFields(user),
            const SizedBox(height: 32),
            ElevatedButton(
              onPressed: _isEditing
                  ? null
                  : () => setState(() => _isEditing = true),
              child: _isEditing
                  ? const Text('Simpan Perubahan')
                  : const Text('Edit Profil'),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: _auth == null ? null : () => _auth!.logout(),
              icon: const Icon(Icons.logout_outlined, size: 18),
              label: const Text('Keluar'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(User? user) {
    final photoUrl = user?.profilePicture;
    final name = user?.name ?? 'Nama Saya';
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: theme.colorScheme.shadow,
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              CircleAvatar(
                radius: 56,
                backgroundColor: theme.colorScheme.primaryContainer,
                backgroundImage:
                    photoUrl != null && photoUrl.isNotEmpty
                        ? NetworkImage(photoUrl)
                        : null,
                onBackgroundImageError:
                    photoUrl != null && photoUrl.isNotEmpty
                        ? (_, __) {}
                        : null,
                child: photoUrl == null || photoUrl.isEmpty
                    ? const Icon(Icons.person, size: 56, color: Colors.grey)
                    : null,
              ),
              Positioned(
                bottom: -8,
                right: -8,
                child: _isEditing
                    ? const CircleAvatar(
                        backgroundColor: Colors.white,
                        child: Icon(Icons.edit, size: 18),
                      )
                    : const Tooltip(
                        message: 'Logout',
                        child: Icon(
                          Icons.logout_outlined,
                          size: 18,
                          color: AppColors.text,
                        ),
                      ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            name,
            style: const TextStyle(
              fontFamily: 'Gilroy',
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: AppColors.text,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _buildInfoFields(User? user) {
    if (_isEditing) {
      return Column(
        children: [
          TextField(
            controller: _nameController,
            decoration: const InputDecoration(
              labelText: 'Nama',
              border: OutlineInputBorder(),
            ),
          ),
          TextField(
            controller: _phoneController,
            decoration: const InputDecoration(
              labelText: 'Telepon',
              border: OutlineInputBorder(),
            ),
            keyboardType: TextInputType.phone,
          ),
        ],
      );
    }
    return _buildViewFields(user);
  }

  Widget _buildViewFields(User? user) {
    final joinedAt = user?.joinedAt;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildInfoRow('Nama', user?.name ?? '-'),
        _buildInfoRow('Email', user?.email ?? '-'),
        _buildInfoRow('Telepon', user?.phone ?? '-'),
        _buildInfoRow(
          'Bergabung',
          joinedAt != null ? user!.formatDate(joinedAt) : '-',
        ),
      ],
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$label: ',
            style: const TextStyle(
              fontFamily: 'Gilroy',
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontFamily: 'Gilroy',
                fontSize: 14,
              ),
            ),
          ),
        ],
      ),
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
