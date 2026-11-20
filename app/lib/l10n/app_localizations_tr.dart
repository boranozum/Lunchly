// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Turkish (`tr`).
class AppLocalizationsTr extends AppLocalizations {
  AppLocalizationsTr([String locale = 'tr']) : super(locale);

  @override
  String get appTitle => 'Lunchly';

  @override
  String get signInTitle => 'Giriş yap';

  @override
  String get signInSubtitle => 'E-posta adresine bir giriş kodu göndereceğiz.';

  @override
  String get emailLabel => 'E-posta';

  @override
  String get emailInvalid => 'Geçerli bir e-posta adresi gir.';

  @override
  String get sendCode => 'Kod gönder';

  @override
  String get codeTitle => 'Kodu gir';

  @override
  String codeSentTo(String email) {
    return '$email adresine gönderilen kodu gir.';
  }

  @override
  String get codeLabel => 'Giriş kodu';

  @override
  String get codeInvalid => 'Kod 6 haneli olmalı.';

  @override
  String get verify => 'Doğrula';

  @override
  String get resendCode => 'Kodu tekrar gönder';

  @override
  String get changeEmail => 'E-postayı değiştir';

  @override
  String get inviteCodeLabel => 'Davet kodu';

  @override
  String get displayNameLabel => 'Adın';

  @override
  String get fieldRequired => 'Bu alan zorunlu.';

  @override
  String get join => 'Katıl';

  @override
  String get signOut => 'Çıkış yap';

  @override
  String homeGreeting(String name) {
    return 'Merhaba, $name!';
  }

  @override
  String get homeComingSoon => 'Günlük anket yakında burada olacak.';

  @override
  String get roleAdmin => 'Yönetici';

  @override
  String get roleMember => 'Üye';

  @override
  String get retry => 'Tekrar dene';

  @override
  String get errorGeneric => 'Bir şeyler ters gitti. Tekrar dene.';

  @override
  String get errorNetwork =>
      'Sunucuya ulaşılamadı. İnternet bağlantını kontrol et.';

  @override
  String get errorCodeExpired => 'Kod hatalı veya süresi dolmuş.';

  @override
  String get errorRateLimit =>
      'Çok fazla deneme yapıldı. Biraz bekleyip tekrar dene.';

  @override
  String get errorInvalidInviteCode => 'Davet kodu hatalı.';

  @override
  String get profileSetupTitle => 'Hoş geldin!';

  @override
  String get profileSetupSubtitle => 'Grup arkadaşlarının göreceği adını gir.';

  @override
  String get continueButton => 'Devam';

  @override
  String get welcomeSubtitle =>
      'Başlamak için bir grup oluştur ya da davet koduyla bir gruba katıl.';

  @override
  String get createGroup => 'Grup oluştur';

  @override
  String get joinGroup => 'Gruba katıl';

  @override
  String get groupNameLabel => 'Grup adı';

  @override
  String get create => 'Oluştur';

  @override
  String get cancel => 'Vazgeç';

  @override
  String get switchGroup => 'Grup değiştir';

  @override
  String get leaveGroup => 'Gruptan ayrıl';

  @override
  String leaveGroupConfirm(String name) {
    return '\"$name\" grubundan ayrılmak istediğine emin misin? Tekrar katılmak için davet kodu gerekir.';
  }

  @override
  String get leave => 'Ayrıl';

  @override
  String get copy => 'Kopyala';

  @override
  String get copied => 'Kopyalandı';

  @override
  String get errorGroupLimit => 'En fazla 10 gruba üye olabilirsin.';

  @override
  String get errorGroupFull => 'Bu grup dolu (en fazla 50 üye).';

  @override
  String get errorLastAdmin => 'Ayrılmadan önce başka bir üyeyi yönetici yap.';
}
