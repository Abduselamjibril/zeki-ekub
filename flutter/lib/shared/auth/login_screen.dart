import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/zeki_logo.dart';
import '../repositories/ekub_repository.dart';
import 'auth_provider.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _phoneCtrl = TextEditingController();
  final _pinCtrl = TextEditingController();
  bool _obscurePin = true;
  String? _versionInfo;

  @override
  void initState() {
    super.initState();
    _loadVersion();
  }

  Future<void> _loadVersion() async {
    try {
      final versions = await ref.read(ekubRepositoryProvider).fetchAppVersions();
      final info = versions['member'] ?? versions['collector'];
      if (mounted && info is Map) {
        setState(() {
          _versionInfo = 'v${info['version_name'] ?? '1.0.0'}';
        });
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _phoneCtrl.dispose();
    _pinCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    await ref.read(authProvider.notifier).login(
          _phoneCtrl.text.trim(),
          _pinCtrl.text.trim(),
        );
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    final s = ref.watch(stringsProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: isDark
                ? const [Color(0xFF0B1C16), Color(0xFF0E1412)]
                : const [Color(0xFFEAF4F0), Color(0xFFF3F6F4)],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    ThemeToggleButton(),
                    SizedBox(width: 8),
                    LanguageToggleChip(),
                  ],
                ),
              ),
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(24),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 420),
                      child: Card(
                        elevation: 2,
                        shadowColor: const Color(0xFF0F6B4E).withValues(alpha: 0.12),
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Form(
                            key: _formKey,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                const Center(child: ZekiLogo(size: 82)),
                                const SizedBox(height: 16),
                                Text(
                                  s.appName,
                                  textAlign: TextAlign.center,
                                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                                        fontWeight: FontWeight.bold,
                                        color: Theme.of(context).colorScheme.primary,
                                      ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  s.signInSubtitle,
                                  textAlign: TextAlign.center,
                                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                                      ),
                                ),
                                const SizedBox(height: 24),
                                if (auth.error != null) ...[
                                  Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: isDark ? Colors.red.shade900.withValues(alpha: 0.35) : Colors.red.shade50,
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(color: isDark ? Colors.red.shade700 : Colors.red.shade200),
                                    ),
                                    child: Text(
                                      auth.error!,
                                      style: TextStyle(color: isDark ? Colors.red.shade200 : Colors.red.shade800),
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                ],
                                TextFormField(
                                  controller: _phoneCtrl,
                                  keyboardType: TextInputType.phone,
                                  maxLength: 13,
                                  decoration: InputDecoration(
                                    labelText: s.phoneLabel,
                                    hintText: '09xxxxxxxx',
                                    prefixIcon: const Icon(Icons.phone),
                                    counterText: '',
                                  ),
                                  validator: (v) {
                                    if (v == null || v.trim().isEmpty) {
                                      return s.tr('Enter your mobile number', 'ስልክ ቁጥርዎን ያስገቡ');
                                    }
                                    return null;
                                  },
                                ),
                                const SizedBox(height: 14),
                                TextFormField(
                                  controller: _pinCtrl,
                                  keyboardType: TextInputType.number,
                                  obscureText: _obscurePin,
                                  maxLength: 6,
                                  decoration: InputDecoration(
                                    labelText: s.pinLabel,
                                    prefixIcon: const Icon(Icons.lock_outline),
                                    counterText: '',
                                    suffixIcon: IconButton(
                                      onPressed: () => setState(() => _obscurePin = !_obscurePin),
                                      icon: Icon(_obscurePin ? Icons.visibility : Icons.visibility_off),
                                    ),
                                  ),
                                  validator: (v) {
                                    final val = v?.trim() ?? '';
                                    if (val.length < 4 || val.length > 6 || int.tryParse(val) == null) {
                                      return s.tr('Enter a 4 to 6 digit PIN', 'ባለ 4 እስከ 6 አሃዝ ፒን ያስገቡ');
                                    }
                                    return null;
                                  },
                                ),
                                const SizedBox(height: 20),
                                FilledButton(
                                  onPressed: auth.isChecking ? null : _submit,
                                  child: auth.isChecking
                                      ? const SizedBox(
                                          height: 20,
                                          width: 20,
                                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                        )
                                      : Text(s.signIn),
                                ),
                                if (_versionInfo != null) ...[
                                  const SizedBox(height: 14),
                                  Text(
                                    'Zeki Ekub $_versionInfo',
                                    textAlign: TextAlign.center,
                                    style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.grey),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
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
