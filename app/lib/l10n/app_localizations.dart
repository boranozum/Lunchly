import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_tr.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('tr'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In tr, this message translates to:
  /// **'Lunchly'**
  String get appTitle;

  /// No description provided for @signInTitle.
  ///
  /// In tr, this message translates to:
  /// **'E-postanı yaz'**
  String get signInTitle;

  /// No description provided for @signInSubtitle.
  ///
  /// In tr, this message translates to:
  /// **'Şifre yok. E-postana 6 haneli bir giriş kodu göndereceğiz.'**
  String get signInSubtitle;

  /// No description provided for @emailLabel.
  ///
  /// In tr, this message translates to:
  /// **'E-posta'**
  String get emailLabel;

  /// No description provided for @emailInvalid.
  ///
  /// In tr, this message translates to:
  /// **'Geçerli bir e-posta adresi gir.'**
  String get emailInvalid;

  /// No description provided for @sendCode.
  ///
  /// In tr, this message translates to:
  /// **'Kod gönder'**
  String get sendCode;

  /// No description provided for @codeTitle.
  ///
  /// In tr, this message translates to:
  /// **'Kodu gir'**
  String get codeTitle;

  /// No description provided for @codeSentTo.
  ///
  /// In tr, this message translates to:
  /// **'{email} adresine gönderilen 6 haneli kodu gir.'**
  String codeSentTo(String email);

  /// No description provided for @codeLabel.
  ///
  /// In tr, this message translates to:
  /// **'Giriş kodu'**
  String get codeLabel;

  /// No description provided for @codeInvalid.
  ///
  /// In tr, this message translates to:
  /// **'Kod 6 haneli olmalı.'**
  String get codeInvalid;

  /// No description provided for @verify.
  ///
  /// In tr, this message translates to:
  /// **'Doğrula'**
  String get verify;

  /// No description provided for @resendCode.
  ///
  /// In tr, this message translates to:
  /// **'Kodu tekrar gönder'**
  String get resendCode;

  /// No description provided for @changeEmail.
  ///
  /// In tr, this message translates to:
  /// **'E-postayı değiştir'**
  String get changeEmail;

  /// No description provided for @inviteCodeLabel.
  ///
  /// In tr, this message translates to:
  /// **'Davet kodu'**
  String get inviteCodeLabel;

  /// No description provided for @displayNameLabel.
  ///
  /// In tr, this message translates to:
  /// **'Görünen ad'**
  String get displayNameLabel;

  /// No description provided for @fieldRequired.
  ///
  /// In tr, this message translates to:
  /// **'Bu alan zorunlu.'**
  String get fieldRequired;

  /// No description provided for @join.
  ///
  /// In tr, this message translates to:
  /// **'Katıl'**
  String get join;

  /// No description provided for @signOut.
  ///
  /// In tr, this message translates to:
  /// **'Çıkış yap'**
  String get signOut;

  /// No description provided for @homeGreeting.
  ///
  /// In tr, this message translates to:
  /// **'Merhaba, {name}!'**
  String homeGreeting(String name);

  /// No description provided for @homeComingSoon.
  ///
  /// In tr, this message translates to:
  /// **'Günlük anket yakında burada olacak.'**
  String get homeComingSoon;

  /// No description provided for @roleAdmin.
  ///
  /// In tr, this message translates to:
  /// **'Yönetici'**
  String get roleAdmin;

  /// No description provided for @roleMember.
  ///
  /// In tr, this message translates to:
  /// **'Üye'**
  String get roleMember;

  /// No description provided for @retry.
  ///
  /// In tr, this message translates to:
  /// **'Tekrar dene'**
  String get retry;

  /// No description provided for @errorGeneric.
  ///
  /// In tr, this message translates to:
  /// **'Bir şeyler ters gitti. Tekrar dene.'**
  String get errorGeneric;

  /// No description provided for @errorNetwork.
  ///
  /// In tr, this message translates to:
  /// **'Sunucuya ulaşılamadı. İnternet bağlantını kontrol et.'**
  String get errorNetwork;

  /// No description provided for @errorCodeExpired.
  ///
  /// In tr, this message translates to:
  /// **'Kod hatalı veya süresi dolmuş.'**
  String get errorCodeExpired;

  /// No description provided for @errorRateLimit.
  ///
  /// In tr, this message translates to:
  /// **'Çok fazla deneme yapıldı. Biraz bekleyip tekrar dene.'**
  String get errorRateLimit;

  /// No description provided for @errorInvalidInviteCode.
  ///
  /// In tr, this message translates to:
  /// **'Davet kodu hatalı.'**
  String get errorInvalidInviteCode;

  /// No description provided for @profileSetupTitle.
  ///
  /// In tr, this message translates to:
  /// **'Adın ne?'**
  String get profileSetupTitle;

  /// No description provided for @profileSetupSubtitle.
  ///
  /// In tr, this message translates to:
  /// **'Tüm gruplarında bu adla görüneceksin. Oylar grupta herkese açık.'**
  String get profileSetupSubtitle;

  /// No description provided for @continueButton.
  ///
  /// In tr, this message translates to:
  /// **'Devam'**
  String get continueButton;

  /// No description provided for @welcomeSubtitle.
  ///
  /// In tr, this message translates to:
  /// **'Başlamak için bir grup oluştur ya da davet koduyla bir gruba katıl.'**
  String get welcomeSubtitle;

  /// No description provided for @createGroup.
  ///
  /// In tr, this message translates to:
  /// **'Grup oluştur'**
  String get createGroup;

  /// No description provided for @joinGroup.
  ///
  /// In tr, this message translates to:
  /// **'Gruba katıl'**
  String get joinGroup;

  /// No description provided for @groupNameLabel.
  ///
  /// In tr, this message translates to:
  /// **'Grup adı'**
  String get groupNameLabel;

  /// No description provided for @create.
  ///
  /// In tr, this message translates to:
  /// **'Oluştur'**
  String get create;

  /// No description provided for @cancel.
  ///
  /// In tr, this message translates to:
  /// **'Vazgeç'**
  String get cancel;

  /// No description provided for @switchGroup.
  ///
  /// In tr, this message translates to:
  /// **'Grup değiştir'**
  String get switchGroup;

  /// No description provided for @leaveGroup.
  ///
  /// In tr, this message translates to:
  /// **'Gruptan ayrıl'**
  String get leaveGroup;

  /// No description provided for @leaveGroupConfirm.
  ///
  /// In tr, this message translates to:
  /// **'\"{name}\" grubundan ayrılmak istediğine emin misin? Tekrar katılmak için davet kodu gerekir.'**
  String leaveGroupConfirm(String name);

  /// No description provided for @leave.
  ///
  /// In tr, this message translates to:
  /// **'Ayrıl'**
  String get leave;

  /// No description provided for @copy.
  ///
  /// In tr, this message translates to:
  /// **'Kopyala'**
  String get copy;

  /// No description provided for @copied.
  ///
  /// In tr, this message translates to:
  /// **'Kopyalandı'**
  String get copied;

  /// No description provided for @errorGroupLimit.
  ///
  /// In tr, this message translates to:
  /// **'En fazla 10 gruba üye olabilirsin.'**
  String get errorGroupLimit;

  /// No description provided for @errorGroupFull.
  ///
  /// In tr, this message translates to:
  /// **'Bu grup dolu (en fazla 50 üye).'**
  String get errorGroupFull;

  /// No description provided for @errorLastAdmin.
  ///
  /// In tr, this message translates to:
  /// **'Ayrılmadan önce başka bir üyeyi yönetici yap.'**
  String get errorLastAdmin;

  /// No description provided for @emailHint.
  ///
  /// In tr, this message translates to:
  /// **'ad@sirket.com'**
  String get emailHint;

  /// No description provided for @codeAutofillHint.
  ///
  /// In tr, this message translates to:
  /// **'Telefonun kodu Mail’den otomatik önerebilir.'**
  String get codeAutofillHint;

  /// No description provided for @codeWrong.
  ///
  /// In tr, this message translates to:
  /// **'Kod hatalı veya süresi dolmuş. Yeni kod isteyebilirsin.'**
  String get codeWrong;

  /// No description provided for @resendCodeIn.
  ///
  /// In tr, this message translates to:
  /// **'Tekrar gönder ({time})'**
  String resendCodeIn(String time);

  /// No description provided for @codeResent.
  ///
  /// In tr, this message translates to:
  /// **'Yeni kod gönderildi.'**
  String get codeResent;

  /// No description provided for @startWithEmail.
  ///
  /// In tr, this message translates to:
  /// **'E-posta ile başla'**
  String get startWithEmail;

  /// No description provided for @welcomeHeadline.
  ///
  /// In tr, this message translates to:
  /// **'Öğle yemeği kararı, günde bir dokunuşla.'**
  String get welcomeHeadline;

  /// No description provided for @welcomeBody.
  ///
  /// In tr, this message translates to:
  /// **'Grubunla her gün 10:30’da oylayın, 11:45’te karar çıksın. Yemekhane mi, dışarı mı, dışarıysa nereye.'**
  String get welcomeBody;

  /// No description provided for @welcomeCardPollLabel.
  ///
  /// In tr, this message translates to:
  /// **'10:30 · ANKET'**
  String get welcomeCardPollLabel;

  /// No description provided for @welcomeCardPollTitle.
  ///
  /// In tr, this message translates to:
  /// **'Yemekhane mi, dışarı mı?'**
  String get welcomeCardPollTitle;

  /// No description provided for @welcomeCardResultLabel.
  ///
  /// In tr, this message translates to:
  /// **'11:45 · KARAR'**
  String get welcomeCardResultLabel;

  /// No description provided for @welcomeCardResultTitle.
  ///
  /// In tr, this message translates to:
  /// **'Usta Dürüm'**
  String get welcomeCardResultTitle;

  /// No description provided for @welcomeCardResultMeta.
  ///
  /// In tr, this message translates to:
  /// **'6 dk yürüme · 5 kişi'**
  String get welcomeCardResultMeta;

  /// No description provided for @onboardingProgressSignIn.
  ///
  /// In tr, this message translates to:
  /// **'Adım 1/3: Giriş'**
  String get onboardingProgressSignIn;

  /// No description provided for @displayNameHint.
  ///
  /// In tr, this message translates to:
  /// **'ör. Ayşe'**
  String get displayNameHint;

  /// No description provided for @avatarColorLabel.
  ///
  /// In tr, this message translates to:
  /// **'Avatar rengi'**
  String get avatarColorLabel;

  /// No description provided for @avatarColorTerracotta.
  ///
  /// In tr, this message translates to:
  /// **'Kiremit'**
  String get avatarColorTerracotta;

  /// No description provided for @avatarColorBlue.
  ///
  /// In tr, this message translates to:
  /// **'Mavi'**
  String get avatarColorBlue;

  /// No description provided for @avatarColorGreen.
  ///
  /// In tr, this message translates to:
  /// **'Yeşil'**
  String get avatarColorGreen;

  /// No description provided for @avatarColorPurple.
  ///
  /// In tr, this message translates to:
  /// **'Mor'**
  String get avatarColorPurple;

  /// No description provided for @avatarColorPink.
  ///
  /// In tr, this message translates to:
  /// **'Pembe'**
  String get avatarColorPink;

  /// No description provided for @avatarColorSlate.
  ///
  /// In tr, this message translates to:
  /// **'Gri'**
  String get avatarColorSlate;

  /// No description provided for @appLanguage.
  ///
  /// In tr, this message translates to:
  /// **'Uygulama dili'**
  String get appLanguage;

  /// No description provided for @languageTurkish.
  ///
  /// In tr, this message translates to:
  /// **'Türkçe'**
  String get languageTurkish;

  /// No description provided for @languageEnglish.
  ///
  /// In tr, this message translates to:
  /// **'English'**
  String get languageEnglish;

  /// No description provided for @useDifferentEmail.
  ///
  /// In tr, this message translates to:
  /// **'Farklı e-postayla giriş yap'**
  String get useDifferentEmail;

  /// No description provided for @onboardingProgressProfile.
  ///
  /// In tr, this message translates to:
  /// **'Adım 2/3: Profil'**
  String get onboardingProgressProfile;

  /// No description provided for @addPhoto.
  ///
  /// In tr, this message translates to:
  /// **'Fotoğraf ekle'**
  String get addPhoto;

  /// No description provided for @changePhoto.
  ///
  /// In tr, this message translates to:
  /// **'Fotoğrafı değiştir'**
  String get changePhoto;

  /// No description provided for @takePhoto.
  ///
  /// In tr, this message translates to:
  /// **'Fotoğraf çek'**
  String get takePhoto;

  /// No description provided for @chooseFromLibrary.
  ///
  /// In tr, this message translates to:
  /// **'Galeriden seç'**
  String get chooseFromLibrary;

  /// No description provided for @removePhoto.
  ///
  /// In tr, this message translates to:
  /// **'Fotoğrafı kaldır'**
  String get removePhoto;

  /// No description provided for @errorPhotoAccess.
  ///
  /// In tr, this message translates to:
  /// **'Kameraya veya fotoğraflara erişim izni yok. Ayarlar’dan izin verebilirsin.'**
  String get errorPhotoAccess;

  /// No description provided for @errorNoCamera.
  ///
  /// In tr, this message translates to:
  /// **'Bu cihazda kamera bulunamadı.'**
  String get errorNoCamera;

  /// No description provided for @errorPhotoFormat.
  ///
  /// In tr, this message translates to:
  /// **'Bu fotoğraf biçimi desteklenmiyor.'**
  String get errorPhotoFormat;

  /// No description provided for @errorPhotoUpload.
  ///
  /// In tr, this message translates to:
  /// **'Fotoğraf yüklenemedi. Tekrar dene.'**
  String get errorPhotoUpload;

  /// No description provided for @permissionsTitle.
  ///
  /// In tr, this message translates to:
  /// **'Uygulama izinleri'**
  String get permissionsTitle;

  /// No description provided for @permissionCamera.
  ///
  /// In tr, this message translates to:
  /// **'Kamera'**
  String get permissionCamera;

  /// No description provided for @permissionPhotos.
  ///
  /// In tr, this message translates to:
  /// **'Fotoğraflar'**
  String get permissionPhotos;

  /// No description provided for @permissionCameraPurpose.
  ///
  /// In tr, this message translates to:
  /// **'Profil fotoğrafını çekmek'**
  String get permissionCameraPurpose;

  /// No description provided for @permissionPhotosPurpose.
  ///
  /// In tr, this message translates to:
  /// **'Galeriden profil fotoğrafı seçmek'**
  String get permissionPhotosPurpose;

  /// No description provided for @permissionRationale.
  ///
  /// In tr, this message translates to:
  /// **'{purpose} için Lunchly’ye izin vermen gerekiyor. Bu izni daha sonra Uygulama izinleri’nden veya telefonunun Ayarlar’ından değiştirebilirsin.'**
  String permissionRationale(String purpose);

  /// No description provided for @permissionBlocked.
  ///
  /// In tr, this message translates to:
  /// **'Bu izin kapalı. {purpose} için telefonunun Ayarlar’ından açabilirsin.'**
  String permissionBlocked(String purpose);

  /// No description provided for @permissionOn.
  ///
  /// In tr, this message translates to:
  /// **'Açık'**
  String get permissionOn;

  /// No description provided for @permissionLimited.
  ///
  /// In tr, this message translates to:
  /// **'Sınırlı'**
  String get permissionLimited;

  /// No description provided for @permissionOff.
  ///
  /// In tr, this message translates to:
  /// **'Kapalı'**
  String get permissionOff;

  /// No description provided for @permissionPhotosAndroidNote.
  ///
  /// In tr, this message translates to:
  /// **'İzin gerekmez: sistem seçicisi yalnızca seçtiğin fotoğrafı paylaşır.'**
  String get permissionPhotosAndroidNote;

  /// No description provided for @permissionsFooter.
  ///
  /// In tr, this message translates to:
  /// **'Bu izinleri istediğin zaman telefonunun Ayarlar’ından da değiştirebilirsin.'**
  String get permissionsFooter;

  /// No description provided for @allow.
  ///
  /// In tr, this message translates to:
  /// **'İzin ver'**
  String get allow;

  /// No description provided for @openSettings.
  ///
  /// In tr, this message translates to:
  /// **'Ayarları aç'**
  String get openSettings;

  /// No description provided for @notNow.
  ///
  /// In tr, this message translates to:
  /// **'Şimdi değil'**
  String get notNow;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'tr'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'tr':
      return AppLocalizationsTr();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
