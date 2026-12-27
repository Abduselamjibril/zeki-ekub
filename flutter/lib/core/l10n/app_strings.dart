import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

enum AppLanguage {
  en,
  am;

  String get code => this == en ? 'en' : 'am';
  String get label => this == en ? 'English' : 'አማርኛ';
  String get shortLabel => this == en ? 'EN' : 'አማ';
}

class LocaleController extends StateNotifier<AppLanguage> {
  LocaleController() : super(AppLanguage.en) {
    _load();
  }

  static const _key = 'zeki_ekub_lang';
  static const _storage = FlutterSecureStorage();

  Future<void> _load() async {
    try {
      final saved = await _storage.read(key: _key);
      if (saved == 'am') {
        state = AppLanguage.am;
      }
    } catch (_) {}
  }

  Future<void> toggle() async {
    final next = state == AppLanguage.en ? AppLanguage.am : AppLanguage.en;
    state = next;
    try {
      await _storage.write(key: _key, value: next.code);
    } catch (_) {}
  }

  Future<void> setLanguage(AppLanguage lang) async {
    state = lang;
    try {
      await _storage.write(key: _key, value: lang.code);
    } catch (_) {}
  }
}

final languageProvider = StateNotifierProvider<LocaleController, AppLanguage>((ref) {
  return LocaleController();
});

final stringsProvider = Provider<AppStrings>((ref) {
  return AppStrings(ref.watch(languageProvider));
});

class AppStrings {
  const AppStrings(this.lang);

  final AppLanguage lang;
  bool get isAm => lang == AppLanguage.am;

  String tr(String en, String am) => isAm ? am : en;

  // Brand & Auth
  String get appName => tr('Zeki Ekub', 'ዘኪ እቁብ');
  String get signInSubtitle => tr(
        'Sign in with your phone number and PIN',
        'በስልክ ቁጥርዎ እና ፒን ይግቡ',
      );
  String get phoneLabel => tr('Phone Number', 'ስልክ ቁጥር');
  String get pinLabel => tr('PIN (4–6 digits)', 'ፒን (ከ4–6 አሃዝ)');
  String get signIn => tr('Sign In', 'ግባ');
  String get changePin => tr('Change PIN', 'ፒን ቀይር');
  String get logout => tr('Logout', 'ውጣ');
  String get notifications => tr('Notifications', 'ማሳወቂያዎች');
  String get noNotifications => tr('No notifications yet.', 'እስካሁን ምንም ማሳወቂያ የለም።');
  String get markAllHint => tr('Tap an unread item to mark it read', 'ያልተነበበውን ለማንበብ ይንኩት');

  // Collector Dashboard
  String get collectorSubtitle => tr('Collector Portal', 'የሰብሳቢ ዳሽቦርድ');
  String get collectionOverview => tr('Collection Overview', 'የስብሰባ ማጠቃለያ');
  String get collected => tr('Collected', 'የተሰበሰበ');
  String get expected => tr('Expected', 'የሚጠበቅ');
  String get commissionEarned => tr('Commission', 'ኮሚሽን');
  String get activeDone => tr('Active / Done', 'ንቁ / የተጠናቀቀ');
  String get actionQueues => tr('Action Queues & Workflows', 'የስራ ዝርዝሮች');
  String get ekubsAndProofs => tr('Ekubs & Payment Verification', 'እቁቦች እና የክፍያ ማረጋገጫ');
  String get memberRegistry => tr('Member Registry', 'የአባላት መዝገብ');
  String get memberRegistrySub => tr('Register, search & update members', 'አባላትን ይመዝግቡ፣ ይፈልጉ እና ያሻሽሉ');
  String get specialClaims => tr('Special Claim Requests', 'ልዩ የእጣ ጥያቄዎች');
  String get individualCredit => tr('Individual Credit & Ledger', 'የግል ብድር እና መዝገብ');
  String get payoutsAndDisputes => tr('Payouts & Disputes', 'ክፍያዎች እና አለመግባባቶች');
  String get overdueInstalments => tr('Overdue Instalments', 'ያለፈባቸው ክፍያዎች');

  // Member Home
  String get memberSubtitle => tr('Member Portal', 'የአባል ገጽ');
  String get claimProposals => tr('Claim Proposals', 'የእጣ ሀሳቦች');
  String get creditRequests => tr('Credit Requests', 'የብድር ጥያቄዎች');
  String get myPayouts => tr('My Payouts', 'የእኔ ክፍያዎች');
  String get myEkubs => tr('My Ekubs', 'የእኔ እቁቦች');
  String get noEkubsEnrolled => tr('You are not enrolled in any Ekub yet.', 'እስካሁን በማንኛውም እቁብ አልተመዘገቡም።');
  String get nextDue => tr('Next due', 'ቀጣይ ክፍያ');
  String get paid => tr('Paid', 'የተከፈለ');
  String get rounds => tr('rounds', 'ዙሮች');

  // Inner Pages & Tabs
  String get ekubsTitle => tr('Ekubs', 'እቁቦች');
  String get newEkub => tr('New Ekub', 'አዲስ እቁብ');
  String get ekubManagement => tr('Ekub Management', 'የእቁብ አስተዳደር');
  String get ekubDetails => tr('Ekub Details', 'የእቁብ ዝርዝር');
  String get registerMember => tr('Register Member', 'አባል መዝግብ');
  String get searchMembersHint => tr('Search by name or phone (min 2 chars)...', 'በስም ወይም በስልክ ይፈልጉ...');
  String get membersAndSetup => tr('Members & Setup', 'አባላት እና ቅንብር');
  String get proofQueue => tr('Proof Queue', 'የክፍያ ማረጋገጫዎች');
  String get roundMatrix => tr('Round Matrix', 'የዙር ሰንጠረዥ');
  String get instalmentsTab => tr('Instalments', 'ክፍያዎች');
  String get drawsAndHistory => tr('Draws & History', 'እጣዎች እና ታሪክ');
  String get submissionsTab => tr('Submissions', 'የተላኩ ክፍያዎች');
  String get groupWinnersTab => tr('Group Winners', 'የቡድን አሸናፊዎች');
  String get awaitingConfirmation => tr('Awaiting Confirmation', 'ማረጋገጫ የሚጠብቁ');
  String get disputedTab => tr('Disputed', 'አለመግባባት');
  String get resolutionRecordedTab => tr('Resolution Recorded', 'መፍትሄ የተመዘገበ');
  String get confirmedTab => tr('Confirmed', 'የተረጋገጡ');
  String get creditRequestsTab => tr('Credit Requests', 'የብድር ጥያቄዎች');
  String get activeCreditLedgerTab => tr('Active Credit Ledger', 'ንቁ የብድር መዝገብ');
  String get inPersonRequest => tr('In-Person Request', 'በአካል / በስልክ ጥያቄ');
  String get requestArrangement => tr('Request Arrangement', 'ልዩ ጥያቄ አቅርብ');
  String get requestEarlyCredit => tr('Request Early Credit', 'ቀድሞ ብድር ጠይቅ');
  String get drawReadinessTitle => tr('Draw Readiness', 'የእጣ ዝግጁነት');
  String get changePinTitle => tr('Change PIN (Optional)', 'ፒን ቀይር (አማራጭ)');

  // Common
  String get retry => tr('Retry', 'እንደገና ሞክር');
  String get cancel => tr('Cancel', 'ሰርዝ');
  String get save => tr('Save', 'አስቀምጥ');
  String get submit => tr('Submit', 'ላክ');
}

class LanguageToggleChip extends ConsumerWidget {
  const LanguageToggleChip({super.key, this.onAppBar = false});

  final bool onAppBar;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lang = ref.watch(languageProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = onAppBar
        ? Colors.white.withValues(alpha: 0.16)
        : (isDark ? Theme.of(context).colorScheme.surfaceContainerHighest : Colors.grey.shade100);
    final fg = onAppBar
        ? Colors.white
        : (isDark ? Theme.of(context).colorScheme.primary : const Color(0xFF0F6B4E));
    final border = onAppBar
        ? Colors.white38
        : Theme.of(context).colorScheme.primary.withValues(alpha: 0.35);

    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: () => ref.read(languageProvider.notifier).toggle(),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.translate, size: 15, color: fg),
            const SizedBox(width: 5),
            Text(
              lang == AppLanguage.en ? 'EN | አማ' : 'አማ | EN',
              style: TextStyle(
                color: fg,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
