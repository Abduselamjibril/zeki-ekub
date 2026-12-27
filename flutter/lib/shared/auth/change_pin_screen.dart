import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/app_strings.dart';
import '../repositories/ekub_repository.dart';

class ChangePinScreen extends ConsumerStatefulWidget {
  const ChangePinScreen({super.key});

  @override
  ConsumerState<ChangePinScreen> createState() => _ChangePinScreenState();
}

class _ChangePinScreenState extends ConsumerState<ChangePinScreen> {
  final _formKey = GlobalKey<FormState>();
  final _currentCtrl = TextEditingController();
  final _newCtrl = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _currentCtrl.dispose();
    _newCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);
    try {
      await ref.read(ekubRepositoryProvider).changePin(
            _currentCtrl.text.trim(),
            _newCtrl.text.trim(),
          );
      if (!mounted) return;
      final s = ref.read(stringsProvider);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.tr('PIN updated successfully.', 'ፒን በተሳካ ሁኔታ ተዘምኗል።'))),
      );
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(stringsProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(s.changePinTitle),
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: 12),
            child: Center(child: LanguageToggleChip(onAppBar: true)),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _currentCtrl,
                keyboardType: TextInputType.number,
                obscureText: true,
                maxLength: 6,
                decoration: InputDecoration(labelText: s.tr('Current PIN', 'የአሁኑ ፒን'), counterText: ''),
                validator: (v) {
                  final val = v?.trim() ?? '';
                  if (val.length < 4 || val.length > 6 || int.tryParse(val) == null) {
                    return s.tr('Enter your 4–6 digit current PIN', 'ባለ 4–6 አሃዝ የአሁኑን ፒንዎን ያስገቡ');
                  }
                  return null;
                },
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _newCtrl,
                keyboardType: TextInputType.number,
                obscureText: true,
                maxLength: 6,
                decoration: InputDecoration(labelText: s.tr('New PIN (4–6 digits)', 'አዲስ ፒን (4–6 አሃዝ)'), counterText: ''),
                validator: (v) {
                  final val = v?.trim() ?? '';
                  if (val.length < 4 || val.length > 6 || int.tryParse(val) == null) {
                    return s.tr('Enter a 4–6 digit new PIN', 'ባለ 4–6 አሃዝ አዲስ ፒን ያስገቡ');
                  }
                  if (val == _currentCtrl.text.trim()) {
                    return s.tr('New PIN must be different from current PIN', 'አዲሱ ፒን ከአሁኑ ፒን የተለየ መሆን አለበት');
                  }
                  return null;
                },
              ),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: _saving ? null : _submit,
                child: _saving
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : Text(s.tr('Update PIN', 'ፒን አዘምን')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
