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
  String get signInTitle => 'E-postanı yaz';

  @override
  String get signInSubtitle =>
      'Şifre yok. E-postana 6 haneli bir giriş kodu göndereceğiz.';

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
    return '$email adresine gönderilen 6 haneli kodu gir.';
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
  String get displayNameLabel => 'Görünen ad';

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
  String get profileSetupTitle => 'Adın ne?';

  @override
  String get profileSetupSubtitle =>
      'Tüm gruplarında bu adla görüneceksin. Oylar grupta herkese açık.';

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

  @override
  String get emailHint => 'ad@sirket.com';

  @override
  String get codeAutofillHint => 'Telefonun kodu Mail’den otomatik önerebilir.';

  @override
  String get codeWrong =>
      'Kod hatalı veya süresi dolmuş. Yeni kod isteyebilirsin.';

  @override
  String resendCodeIn(String time) {
    return 'Tekrar gönder ($time)';
  }

  @override
  String get codeResent => 'Yeni kod gönderildi.';

  @override
  String get startWithEmail => 'E-posta ile başla';

  @override
  String get welcomeHeadline => 'Öğle yemeği kararı, günde bir dokunuşla.';

  @override
  String get welcomeBody =>
      'Grubunla her gün 10:30’da oylayın, 11:45’te karar çıksın. Yemekhane mi, dışarı mı, dışarıysa nereye.';

  @override
  String get welcomeCardPollLabel => '10:30 · ANKET';

  @override
  String get welcomeCardPollTitle => 'Yemekhane mi, dışarı mı?';

  @override
  String get welcomeCardResultLabel => '11:45 · KARAR';

  @override
  String get welcomeCardResultTitle => 'Usta Dürüm';

  @override
  String get welcomeCardResultMeta => '6 dk yürüme · 5 kişi';

  @override
  String get onboardingProgressSignIn => 'Adım 1/3: Giriş';

  @override
  String get displayNameHint => 'ör. Ayşe';

  @override
  String get avatarColorLabel => 'Avatar rengi';

  @override
  String get avatarColorTerracotta => 'Kiremit';

  @override
  String get avatarColorBlue => 'Mavi';

  @override
  String get avatarColorGreen => 'Yeşil';

  @override
  String get avatarColorPurple => 'Mor';

  @override
  String get avatarColorPink => 'Pembe';

  @override
  String get avatarColorSlate => 'Gri';

  @override
  String get appLanguage => 'Uygulama dili';

  @override
  String get languageTurkish => 'Türkçe';

  @override
  String get languageEnglish => 'English';

  @override
  String get useDifferentEmail => 'Farklı e-postayla giriş yap';

  @override
  String get onboardingProgressProfile => 'Adım 2/3: Profil';

  @override
  String get addPhoto => 'Fotoğraf ekle';

  @override
  String get changePhoto => 'Fotoğrafı değiştir';

  @override
  String get takePhoto => 'Fotoğraf çek';

  @override
  String get chooseFromLibrary => 'Galeriden seç';

  @override
  String get removePhoto => 'Fotoğrafı kaldır';

  @override
  String get errorPhotoAccess =>
      'Kameraya veya fotoğraflara erişim izni yok. Ayarlar’dan izin verebilirsin.';

  @override
  String get errorNoCamera => 'Bu cihazda kamera bulunamadı.';

  @override
  String get errorPhotoFormat => 'Bu fotoğraf biçimi desteklenmiyor.';

  @override
  String get errorPhotoUpload => 'Fotoğraf yüklenemedi. Tekrar dene.';

  @override
  String get permissionsTitle => 'Uygulama izinleri';

  @override
  String get permissionCamera => 'Kamera';

  @override
  String get permissionPhotos => 'Fotoğraflar';

  @override
  String get permissionCameraPurpose => 'Profil fotoğrafını çekmek';

  @override
  String get permissionPhotosPurpose => 'Galeriden profil fotoğrafı seçmek';

  @override
  String permissionRationale(String purpose) {
    return '$purpose için Lunchly’ye izin vermen gerekiyor. Bu izni daha sonra Uygulama izinleri’nden veya telefonunun Ayarlar’ından değiştirebilirsin.';
  }

  @override
  String permissionBlocked(String purpose) {
    return 'Bu izin kapalı. $purpose için telefonunun Ayarlar’ından açabilirsin.';
  }

  @override
  String get permissionOn => 'Açık';

  @override
  String get permissionLimited => 'Sınırlı';

  @override
  String get permissionOff => 'Kapalı';

  @override
  String get permissionPhotosAndroidNote =>
      'İzin gerekmez: sistem seçicisi yalnızca seçtiğin fotoğrafı paylaşır.';

  @override
  String get permissionsFooter =>
      'Bu izinleri istediğin zaman telefonunun Ayarlar’ından da değiştirebilirsin.';

  @override
  String get allow => 'İzin ver';

  @override
  String get openSettings => 'Ayarları aç';

  @override
  String get notNow => 'Şimdi değil';
}
