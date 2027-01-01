from pathlib import Path
p = Path('lib/screens/auth/register_screen.dart')
s = p.read_text(encoding='utf-8')
old = """                            const SizedBox(height: 20),
                            SizedBox(
                              height: 48,
                              child: FilledButton(
                                onPressed: _submitting ? null : _submit,
                                style: FilledButton.styleFrom(
                                  backgroundColor: AppColors.brightPurple,
                                  disabledBackgroundColor: AppColors.brightPurple.withValues(alpha: 0.6),
                                  textStyle: const TextStyle(fontFamily: 'Gilroy', fontSize: 14, fontWeight: FontWeight.w500),
                                ),
                                child: Text(_submitting ? 'Memproses...' : 'Daftar'),
                              ),
                            ),
                            const SizedBox(height: 24),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Text(
                                  'Sudah punya akun? ',
                                  style: TextStyle(fontFamily: 'Gilroy', fontSize: 12, fontWeight: FontWeight.w500, color: AppColors.linkText),
                                ),
                                InkWell(
                                  onTap: () => Navigator.of(context).pop(),
                                  borderRadius: BorderRadius.circular(8),
                                  child: const Padding(
                                    padding: EdgeInsets.symmetric(horizontal: 2, vertical: 16),
                                    child: Text(
                                      'Masuk',
                                      style: TextStyle(
                                        fontFamily: 'Gilroy',
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.brightPurple,
                                        decoration: TextDecoration.underline,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),"""
new = """                            const SizedBox(height: 20),
                            SizedBox(
                              height: 48,
                              child: FilledButton(
                                onPressed: _submitting ? null : _submit,
                                style: FilledButton.styleFrom(
                                  backgroundColor: AppColors.brightPurple,
                                  disabledBackgroundColor: AppColors.brightPurple.withValues(alpha: 0.6),
                                  textStyle: const TextStyle(fontFamily: 'Gilroy', fontSize: 14, fontWeight: FontWeight.w500),
                                ),
                                child: Text(_submitting ? 'Memproses...' : 'Daftar'),
                              ),
                            ),
                            const SizedBox(height: 20),
                            const Row(
                              children: [
                                Expanded(child: Divider(color: Color(0xFFE5E5E5))),
                                Padding(
                                  padding: EdgeInsets.symmetric(horizontal: 12),
                                  child: Text('Atau', style: TextStyle(fontFamily: 'Gilroy', fontSize: 12, fontWeight: FontWeight.w500, color: Color(0xFF888888))),
                                ),
                                Expanded(child: Divider(color: Color(0xFFE5E5E5))),
                              ],
                            ),
                            const SizedBox(height: 20),
                            SizedBox(
                              height: 48,
                              child: OutlinedButton.icon(
                                onPressed: (_submitting || _googleSubmitting) ? null : _submitGoogle,
                                style: OutlinedButton.styleFrom(
                                  backgroundColor: AppColors.white,
                                  side: const BorderSide(color: AppColors.inputBorder),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(48)),
                                  textStyle: const TextStyle(fontFamily: 'Gilroy', fontSize: 14, fontWeight: FontWeight.w500),
                                ),
                                icon: _googleSubmitting
                                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                                    : Image.network(
                                        'https://www.gstatic.com/firebasejs/ui/2.0.0/images/auth/google.svg',
                                        width: 18,
                                        height: 18,
                                        errorBuilder: (_, __, ___) => const Icon(Icons.g_mobiledata, color: AppColors.textHeading),
                                      ),
                                label: const Text('Daftar dengan Google', style: TextStyle(color: AppColors.textHeading)),
                              ),
                            ),
                            const SizedBox(height: 20),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Text(
                                  'Sudah punya akun? ',
                                  style: TextStyle(fontFamily: 'Gilroy', fontSize: 12, fontWeight: FontWeight.w500, color: AppColors.linkText),
                                ),
                                InkWell(
                                  onTap: () => Navigator.of(context).pop(),
                                  borderRadius: BorderRadius.circular(8),
                                  child: const Padding(
                                    padding: EdgeInsets.symmetric(horizontal: 2, vertical: 16),
                                    child: Text(
                                      'Masuk',
                                      style: TextStyle(
                                        fontFamily: 'Gilroy',
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.brightPurple,
                                        decoration: TextDecoration.underline,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),"""
assert old in s, 'not found'
p.write_text(s.replace(old, new), encoding='utf-8')
print('ok')
