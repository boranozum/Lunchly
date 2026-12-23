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

  /// Profile footer under the logo: the app version and build number.
  ///
  /// In tr, this message translates to:
  /// **'Sürüm {version} ({build})'**
  String appVersion(String version, String build);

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

  /// No description provided for @done.
  ///
  /// In tr, this message translates to:
  /// **'Tamam'**
  String get done;

  /// No description provided for @leaveGroup.
  ///
  /// In tr, this message translates to:
  /// **'Gruptan ayrıl'**
  String get leaveGroup;

  /// No description provided for @leaveGroupConfirm.
  ///
  /// In tr, this message translates to:
  /// **'“{name}” grubundan ayrılmak istediğine emin misin? Tekrar katılmak için davet kodu gerekir.'**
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
  /// **'Telefonun, kodu e-postandan otomatik olarak önerebilir.'**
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
  /// **'Her iş günü 10:30’da grubunla oy ver, 11:45’te karar çıksın. Yemekhane mi, dışarı mı? Dışarıysa nereye?'**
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

  /// No description provided for @groupChoiceTitle.
  ///
  /// In tr, this message translates to:
  /// **'Merhaba {name}! Şimdi bir grup lazım.'**
  String groupChoiceTitle(String name);

  /// No description provided for @groupChoiceSubtitle.
  ///
  /// In tr, this message translates to:
  /// **'Her grubun kendi anketi, mekânları ve menüsü olur. En fazla 10 gruba katılabilirsin.'**
  String get groupChoiceSubtitle;

  /// No description provided for @joinWithCode.
  ///
  /// In tr, this message translates to:
  /// **'Davet koduyla katıl'**
  String get joinWithCode;

  /// No description provided for @createNewGroup.
  ///
  /// In tr, this message translates to:
  /// **'Yeni grup oluştur'**
  String get createNewGroup;

  /// No description provided for @joinTitle.
  ///
  /// In tr, this message translates to:
  /// **'Davet kodunu gir'**
  String get joinTitle;

  /// No description provided for @joinSubtitle.
  ///
  /// In tr, this message translates to:
  /// **'Kodu gruptaki herhangi birinden isteyebilirsin. Grup ayarlarında herkes görebilir.'**
  String get joinSubtitle;

  /// No description provided for @inviteCodeFieldLabel.
  ///
  /// In tr, this message translates to:
  /// **'Davet kodu · 10 karakter'**
  String get inviteCodeFieldLabel;

  /// No description provided for @inviteCodeWrong.
  ///
  /// In tr, this message translates to:
  /// **'Davet kodu hatalı. Kod yenilenmiş olabilir; gruptan güncel kodu iste.'**
  String get inviteCodeWrong;

  /// No description provided for @pasteFromClipboard.
  ///
  /// In tr, this message translates to:
  /// **'Panodan yapıştır'**
  String get pasteFromClipboard;

  /// No description provided for @clipboardNoCode.
  ///
  /// In tr, this message translates to:
  /// **'Panoda davet kodu bulunamadı.'**
  String get clipboardNoCode;

  /// No description provided for @joinCta.
  ///
  /// In tr, this message translates to:
  /// **'Gruba katıl'**
  String get joinCta;

  /// No description provided for @newGroupStep.
  ///
  /// In tr, this message translates to:
  /// **'Yeni grup · {step}/{total}'**
  String newGroupStep(int step, int total);

  /// No description provided for @scheduleTitle.
  ///
  /// In tr, this message translates to:
  /// **'Anket saatleri'**
  String get scheduleTitle;

  /// No description provided for @scheduleSubtitle.
  ///
  /// In tr, this message translates to:
  /// **'Varsayılanlar çoğu ofise uyar. Hepsini sonra grup ayarlarından değiştirebilirsin.'**
  String get scheduleSubtitle;

  /// No description provided for @workdaysLabel.
  ///
  /// In tr, this message translates to:
  /// **'İş günleri'**
  String get workdaysLabel;

  /// No description provided for @pollOpenLabel.
  ///
  /// In tr, this message translates to:
  /// **'Anket açılışı'**
  String get pollOpenLabel;

  /// No description provided for @pollOpenHint.
  ///
  /// In tr, this message translates to:
  /// **'Herkese bildirim gider'**
  String get pollOpenHint;

  /// No description provided for @menuReminderLabel.
  ///
  /// In tr, this message translates to:
  /// **'Menü hatırlatması'**
  String get menuReminderLabel;

  /// No description provided for @menuReminderHint.
  ///
  /// In tr, this message translates to:
  /// **'Menü yüklenmediyse'**
  String get menuReminderHint;

  /// No description provided for @pollCloseLabel.
  ///
  /// In tr, this message translates to:
  /// **'Anket kapanışı'**
  String get pollCloseLabel;

  /// No description provided for @pollCloseHint.
  ///
  /// In tr, this message translates to:
  /// **'Sonuç bu saatte çıkar'**
  String get pollCloseHint;

  /// No description provided for @scheduleNoWorkdays.
  ///
  /// In tr, this message translates to:
  /// **'En az bir iş günü seç.'**
  String get scheduleNoWorkdays;

  /// No description provided for @errorInvalidSchedule.
  ///
  /// In tr, this message translates to:
  /// **'Saatler sırayla olmalı: açılış, menü hatırlatması, kapanış.'**
  String get errorInvalidSchedule;

  /// No description provided for @createGroupCta.
  ///
  /// In tr, this message translates to:
  /// **'Grubu oluştur'**
  String get createGroupCta;

  /// No description provided for @createNameTitle.
  ///
  /// In tr, this message translates to:
  /// **'Grubun adı ne?'**
  String get createNameTitle;

  /// No description provided for @createNameSubtitle.
  ///
  /// In tr, this message translates to:
  /// **'Üyeler bu adı görecek. Sonra değiştirebilirsin.'**
  String get createNameSubtitle;

  /// No description provided for @groupNameHint.
  ///
  /// In tr, this message translates to:
  /// **'ör. Kızılay Ofis Öğle'**
  String get groupNameHint;

  /// No description provided for @onboardingProgressGroup.
  ///
  /// In tr, this message translates to:
  /// **'Adım 3/3: Grup'**
  String get onboardingProgressGroup;

  /// No description provided for @permissionNotifications.
  ///
  /// In tr, this message translates to:
  /// **'Bildirimler'**
  String get permissionNotifications;

  /// No description provided for @permissionNotificationsPurpose.
  ///
  /// In tr, this message translates to:
  /// **'Anket, menü ve karar bildirimlerini almak'**
  String get permissionNotificationsPurpose;

  /// No description provided for @groupReadyEyebrow.
  ///
  /// In tr, this message translates to:
  /// **'Grubun hazır'**
  String get groupReadyEyebrow;

  /// No description provided for @groupReadyBody.
  ///
  /// In tr, this message translates to:
  /// **'Şimdi ekibini davet et. Anketler iş günlerinde saat {time} itibarıyla açılır.'**
  String groupReadyBody(String time);

  /// No description provided for @inviteCodeCaption.
  ///
  /// In tr, this message translates to:
  /// **'DAVET KODU'**
  String get inviteCodeCaption;

  /// No description provided for @copyCode.
  ///
  /// In tr, this message translates to:
  /// **'Kodu kopyala'**
  String get copyCode;

  /// No description provided for @inviteCodeCopied.
  ///
  /// In tr, this message translates to:
  /// **'Davet kodu kopyalandı.'**
  String get inviteCodeCopied;

  /// No description provided for @groupReadyAdminNote.
  ///
  /// In tr, this message translates to:
  /// **'Yöneticisi sensin. Kodu istediğin zaman grup ayarlarında bulabilirsin.'**
  String get groupReadyAdminNote;

  /// No description provided for @shareInviteCode.
  ///
  /// In tr, this message translates to:
  /// **'Davet kodunu paylaş'**
  String get shareInviteCode;

  /// No description provided for @shareLater.
  ///
  /// In tr, this message translates to:
  /// **'Sonra paylaşırım'**
  String get shareLater;

  /// No description provided for @shareInviteText.
  ///
  /// In tr, this message translates to:
  /// **'Lunchly’de “{group}” öğle grubumuza katıl. Davet kodu: {code}'**
  String shareInviteText(String group, String code);

  /// No description provided for @notifyTitle.
  ///
  /// In tr, this message translates to:
  /// **'Kararı kaçırma'**
  String get notifyTitle;

  /// No description provided for @notifyBody.
  ///
  /// In tr, this message translates to:
  /// **'Lunchly bildirimlerle çalışır. Günde birkaç tane gelir, her birini sonra ayrı ayrı kapatabilirsin.'**
  String get notifyBody;

  /// No description provided for @notifySamplesLabel.
  ///
  /// In tr, this message translates to:
  /// **'Örnek bildirimler'**
  String get notifySamplesLabel;

  /// No description provided for @notifySamplePollTitle.
  ///
  /// In tr, this message translates to:
  /// **'Anket açıldı'**
  String get notifySamplePollTitle;

  /// No description provided for @notifySamplePollBody.
  ///
  /// In tr, this message translates to:
  /// **'Yemekhane mi, dışarı mı? Son oy saati 11:45.'**
  String get notifySamplePollBody;

  /// No description provided for @notifySampleMenuTitle.
  ///
  /// In tr, this message translates to:
  /// **'Menü henüz yok'**
  String get notifySampleMenuTitle;

  /// No description provided for @notifySampleMenuBody.
  ///
  /// In tr, this message translates to:
  /// **'Bugünkü menüyü gören var mı?'**
  String get notifySampleMenuBody;

  /// No description provided for @notifySampleNudgeTitle.
  ///
  /// In tr, this message translates to:
  /// **'Oyunu bekliyoruz'**
  String get notifySampleNudgeTitle;

  /// No description provided for @notifySampleNudgeBody.
  ///
  /// In tr, this message translates to:
  /// **'Kapanışa 10 dakika kaldı.'**
  String get notifySampleNudgeBody;

  /// No description provided for @notifySampleResultTitle.
  ///
  /// In tr, this message translates to:
  /// **'Bugün: Usta Dürüm'**
  String get notifySampleResultTitle;

  /// No description provided for @notifySampleResultBody.
  ///
  /// In tr, this message translates to:
  /// **'6 dk yürüme · 5 kişi gidiyor'**
  String get notifySampleResultBody;

  /// No description provided for @allowNotifications.
  ///
  /// In tr, this message translates to:
  /// **'Bildirimlere izin ver'**
  String get allowNotifications;

  /// No description provided for @joinedGroup.
  ///
  /// In tr, this message translates to:
  /// **'{group} grubuna katıldın.'**
  String joinedGroup(String group);

  /// No description provided for @homeTitle.
  ///
  /// In tr, this message translates to:
  /// **'Bugün öğlen?'**
  String get homeTitle;

  /// No description provided for @historyTooltip.
  ///
  /// In tr, this message translates to:
  /// **'Geçmiş ve istatistikler'**
  String get historyTooltip;

  /// No description provided for @profileTooltip.
  ///
  /// In tr, this message translates to:
  /// **'Profil'**
  String get profileTooltip;

  /// No description provided for @switchGroupTo.
  ///
  /// In tr, this message translates to:
  /// **'{group}: grup ayarları ve grup değiştirme'**
  String switchGroupTo(String group);

  /// No description provided for @pillOpens.
  ///
  /// In tr, this message translates to:
  /// **'açılış'**
  String get pillOpens;

  /// No description provided for @pillMinutesLeft.
  ///
  /// In tr, this message translates to:
  /// **'· {minutes} dk'**
  String pillMinutesLeft(int minutes);

  /// No description provided for @pillClosed.
  ///
  /// In tr, this message translates to:
  /// **'kapandı'**
  String get pillClosed;

  /// No description provided for @pillNoPoll.
  ///
  /// In tr, this message translates to:
  /// **'Anket yok'**
  String get pillNoPoll;

  /// No description provided for @statusNoPoll.
  ///
  /// In tr, this message translates to:
  /// **'Bugün anket yok'**
  String get statusNoPoll;

  /// No description provided for @memberCount.
  ///
  /// In tr, this message translates to:
  /// **'{count, plural, =1{1 üye} other{{count} üye}}'**
  String memberCount(int count);

  /// No description provided for @placeCount.
  ///
  /// In tr, this message translates to:
  /// **'{count, plural, =1{1 mekân} other{{count} mekân}}'**
  String placeCount(int count);

  /// No description provided for @joinWithCodeShort.
  ///
  /// In tr, this message translates to:
  /// **'Kodla katıl'**
  String get joinWithCodeShort;

  /// No description provided for @groupPickerTitle.
  ///
  /// In tr, this message translates to:
  /// **'Grup seç'**
  String get groupPickerTitle;

  /// No description provided for @groupSelectorLabel.
  ///
  /// In tr, this message translates to:
  /// **'{group}, {meta}. Grubu değiştir'**
  String groupSelectorLabel(String group, String meta);

  /// No description provided for @absentToday.
  ///
  /// In tr, this message translates to:
  /// **'Bugün katılmıyorum'**
  String get absentToday;

  /// No description provided for @absentTodayHint.
  ///
  /// In tr, this message translates to:
  /// **'Yalnızca bu grup için geçerli'**
  String get absentTodayHint;

  /// No description provided for @absentMarked.
  ///
  /// In tr, this message translates to:
  /// **'Bugün katılmıyor olarak işaretlendin.'**
  String get absentMarked;

  /// No description provided for @absentCleared.
  ///
  /// In tr, this message translates to:
  /// **'Tekrar katılıyorsun.'**
  String get absentCleared;

  /// No description provided for @membersRow.
  ///
  /// In tr, this message translates to:
  /// **'Üyeler'**
  String get membersRow;

  /// No description provided for @placesRow.
  ///
  /// In tr, this message translates to:
  /// **'Mekânlar'**
  String get placesRow;

  /// No description provided for @groupSettings.
  ///
  /// In tr, this message translates to:
  /// **'Grup ayarları'**
  String get groupSettings;

  /// No description provided for @groupSettingsHint.
  ///
  /// In tr, this message translates to:
  /// **'saatler, ofis, kurallar'**
  String get groupSettingsHint;

  /// No description provided for @forceClosePoll.
  ///
  /// In tr, this message translates to:
  /// **'Anketi şimdi kapat'**
  String get forceClosePoll;

  /// No description provided for @forceClosePollHint.
  ///
  /// In tr, this message translates to:
  /// **'“Çıkıyoruz!”'**
  String get forceClosePollHint;

  /// No description provided for @profileSectionHeading.
  ///
  /// In tr, this message translates to:
  /// **'PROFİLİN'**
  String get profileSectionHeading;

  /// No description provided for @edit.
  ///
  /// In tr, this message translates to:
  /// **'Düzenle'**
  String get edit;

  /// No description provided for @language.
  ///
  /// In tr, this message translates to:
  /// **'Dil'**
  String get language;

  /// No description provided for @theme.
  ///
  /// In tr, this message translates to:
  /// **'Tema'**
  String get theme;

  /// No description provided for @themeSystem.
  ///
  /// In tr, this message translates to:
  /// **'Sistem'**
  String get themeSystem;

  /// No description provided for @themeLight.
  ///
  /// In tr, this message translates to:
  /// **'Açık'**
  String get themeLight;

  /// No description provided for @themeDark.
  ///
  /// In tr, this message translates to:
  /// **'Koyu'**
  String get themeDark;

  /// No description provided for @signOutConfirmBody.
  ///
  /// In tr, this message translates to:
  /// **'Tekrar girmek için e-postana yeni bir kod göndereceğiz.'**
  String get signOutConfirmBody;

  /// No description provided for @comingSoon.
  ///
  /// In tr, this message translates to:
  /// **'Bu bölüm yakında geliyor.'**
  String get comingSoon;

  /// No description provided for @locationTitle.
  ///
  /// In tr, this message translates to:
  /// **'Ofis nerede?'**
  String get locationTitle;

  /// No description provided for @locationSubtitle.
  ///
  /// In tr, this message translates to:
  /// **'Yürüme ve araba süreleri, hava durumu ve yakındaki mekânlar bu noktaya göre hesaplanır.'**
  String get locationSubtitle;

  /// No description provided for @locationSearchHint.
  ///
  /// In tr, this message translates to:
  /// **'Adres veya bina ara'**
  String get locationSearchHint;

  /// No description provided for @locationUseMine.
  ///
  /// In tr, this message translates to:
  /// **'Konumumu kullan'**
  String get locationUseMine;

  /// No description provided for @locationMapLabel.
  ///
  /// In tr, this message translates to:
  /// **'Harita: ofis konumu'**
  String get locationMapLabel;

  /// No description provided for @locationPinned.
  ///
  /// In tr, this message translates to:
  /// **'Seçilen konum'**
  String get locationPinned;

  /// No description provided for @locationDragHint.
  ///
  /// In tr, this message translates to:
  /// **'Pini sürükleyerek binanın girişine taşı'**
  String get locationDragHint;

  /// No description provided for @locationNoPin.
  ///
  /// In tr, this message translates to:
  /// **'Henüz konum seçilmedi'**
  String get locationNoPin;

  /// No description provided for @locationNoPinHint.
  ///
  /// In tr, this message translates to:
  /// **'Adres ara ya da haritaya dokunarak pin koy'**
  String get locationNoPinHint;

  /// No description provided for @locationConfirm.
  ///
  /// In tr, this message translates to:
  /// **'Konumu onayla'**
  String get locationConfirm;

  /// No description provided for @locationNoResults.
  ///
  /// In tr, this message translates to:
  /// **'Sonuç bulunamadı.'**
  String get locationNoResults;

  /// No description provided for @locationSearchFailed.
  ///
  /// In tr, this message translates to:
  /// **'Arama şu an çalışmıyor. Haritaya dokunarak pin koyabilirsin.'**
  String get locationSearchFailed;

  /// No description provided for @locationUnavailable.
  ///
  /// In tr, this message translates to:
  /// **'Konumun alınamadı. Adres arayabilir ya da haritaya dokunabilirsin.'**
  String get locationUnavailable;

  /// No description provided for @errorInvalidLocation.
  ///
  /// In tr, this message translates to:
  /// **'Bu konum geçerli değil. Haritada başka bir nokta seç.'**
  String get errorInvalidLocation;

  /// No description provided for @permissionLocation.
  ///
  /// In tr, this message translates to:
  /// **'Konum'**
  String get permissionLocation;

  /// No description provided for @permissionLocationPurpose.
  ///
  /// In tr, this message translates to:
  /// **'Yeni grup kurarken ofisi haritada bulmak'**
  String get permissionLocationPurpose;

  /// No description provided for @step1Heading.
  ///
  /// In tr, this message translates to:
  /// **'1 · YEMEKHANE Mİ, DIŞARI MI?'**
  String get step1Heading;

  /// No description provided for @choiceCafeteria.
  ///
  /// In tr, this message translates to:
  /// **'Yemekhane'**
  String get choiceCafeteria;

  /// No description provided for @choiceOutside.
  ///
  /// In tr, this message translates to:
  /// **'Dışarı'**
  String get choiceOutside;

  /// No description provided for @votesUnit.
  ///
  /// In tr, this message translates to:
  /// **'{count, plural, other{oy}}'**
  String votesUnit(int count);

  /// No description provided for @votedOf.
  ///
  /// In tr, this message translates to:
  /// **'{voted}/{total}'**
  String votedOf(int voted, int total);

  /// No description provided for @votedSuffix.
  ///
  /// In tr, this message translates to:
  /// **'oy verdi'**
  String get votedSuffix;

  /// No description provided for @you.
  ///
  /// In tr, this message translates to:
  /// **'Sen'**
  String get you;

  /// No description provided for @nameAndName.
  ///
  /// In tr, this message translates to:
  /// **'{first} ve {second}'**
  String nameAndName(String first, String second);

  /// No description provided for @awayNames.
  ///
  /// In tr, this message translates to:
  /// **'{names} katılmıyor'**
  String awayNames(String names);

  /// No description provided for @awayYou.
  ///
  /// In tr, this message translates to:
  /// **'Bugün katılmıyorsun'**
  String get awayYou;

  /// No description provided for @awayYouAnd.
  ///
  /// In tr, this message translates to:
  /// **'Sen ve {name} katılmıyorsunuz'**
  String awayYouAnd(String name);

  /// No description provided for @awayCount.
  ///
  /// In tr, this message translates to:
  /// **'{count} kişi katılmıyor'**
  String awayCount(int count);

  /// No description provided for @beforeEyebrow.
  ///
  /// In tr, this message translates to:
  /// **'Anket açılıyor'**
  String get beforeEyebrow;

  /// No description provided for @beforeIn.
  ///
  /// In tr, this message translates to:
  /// **'{duration} sonra · {time}'**
  String beforeIn(String duration, String time);

  /// No description provided for @durationMinutes.
  ///
  /// In tr, this message translates to:
  /// **'{minutes} dk'**
  String durationMinutes(int minutes);

  /// No description provided for @durationHoursMinutes.
  ///
  /// In tr, this message translates to:
  /// **'{hours} sa {minutes} dk'**
  String durationHoursMinutes(int hours, int minutes);

  /// No description provided for @durationHours.
  ///
  /// In tr, this message translates to:
  /// **'{hours} sa'**
  String durationHours(int hours);

  /// No description provided for @beforeBody.
  ///
  /// In tr, this message translates to:
  /// **'Anket açılınca burada oy verebilirsin.'**
  String get beforeBody;

  /// No description provided for @openingTitle.
  ///
  /// In tr, this message translates to:
  /// **'Anket açılıyor…'**
  String get openingTitle;

  /// No description provided for @openingBody.
  ///
  /// In tr, this message translates to:
  /// **'Birkaç saniye içinde burada olacak.'**
  String get openingBody;

  /// No description provided for @absentBannerTitle.
  ///
  /// In tr, this message translates to:
  /// **'Bugün katılmıyorsun'**
  String get absentBannerTitle;

  /// No description provided for @absentBannerBody.
  ///
  /// In tr, this message translates to:
  /// **'Oy sayımına ve hatırlatmalara dâhil değilsin. Sonucu buradan canlı izleyebilirsin.'**
  String get absentBannerBody;

  /// No description provided for @imIn.
  ///
  /// In tr, this message translates to:
  /// **'Katılıyorum'**
  String get imIn;

  /// No description provided for @imInToast.
  ///
  /// In tr, this message translates to:
  /// **'Tekrar katılıyorsun. Oyunu ver!'**
  String get imInToast;

  /// No description provided for @absentBlocksVote.
  ///
  /// In tr, this message translates to:
  /// **'Bugün katılmıyor olarak işaretlisin. Oy vermek için “Katılıyorum”a dokun.'**
  String get absentBlocksVote;

  /// No description provided for @holidayEyebrow.
  ///
  /// In tr, this message translates to:
  /// **'Resmî tatil · anket açılmayacak'**
  String get holidayEyebrow;

  /// No description provided for @holidayFallbackTitle.
  ///
  /// In tr, this message translates to:
  /// **'Tatil günü'**
  String get holidayFallbackTitle;

  /// No description provided for @notWorkdayEyebrow.
  ///
  /// In tr, this message translates to:
  /// **'Çalışma günü değil'**
  String get notWorkdayEyebrow;

  /// No description provided for @nextPoll.
  ///
  /// In tr, this message translates to:
  /// **'Sonraki anket'**
  String get nextPoll;

  /// No description provided for @nextPollAt.
  ///
  /// In tr, this message translates to:
  /// **'{date}, {time}'**
  String nextPollAt(String date, String time);

  /// No description provided for @resultEyebrow.
  ///
  /// In tr, this message translates to:
  /// **'Anket kapandı'**
  String get resultEyebrow;

  /// No description provided for @outcomeCafeteria.
  ///
  /// In tr, this message translates to:
  /// **'Bugün yemekhane'**
  String get outcomeCafeteria;

  /// No description provided for @outcomeOutside.
  ///
  /// In tr, this message translates to:
  /// **'Bugün dışarı'**
  String get outcomeOutside;

  /// No description provided for @outcomeNoDecision.
  ///
  /// In tr, this message translates to:
  /// **'Karar çıkmadı'**
  String get outcomeNoDecision;

  /// No description provided for @noVotesBody.
  ///
  /// In tr, this message translates to:
  /// **'Kimse oy vermedi.'**
  String get noVotesBody;

  /// No description provided for @resultCounts.
  ///
  /// In tr, this message translates to:
  /// **'Yemekhane {cafeteria} · Dışarı {outside}'**
  String resultCounts(int cafeteria, int outside);

  /// No description provided for @closedEarlyAllVoted.
  ///
  /// In tr, this message translates to:
  /// **'Herkes oy verdi, erken kapandı.'**
  String get closedEarlyAllVoted;

  /// No description provided for @closedEarlyForced.
  ///
  /// In tr, this message translates to:
  /// **'Bir yönetici erken kapattı.'**
  String get closedEarlyForced;

  /// No description provided for @closingTitle.
  ///
  /// In tr, this message translates to:
  /// **'Anket kapanıyor…'**
  String get closingTitle;

  /// No description provided for @pillHoliday.
  ///
  /// In tr, this message translates to:
  /// **'Tatil'**
  String get pillHoliday;

  /// No description provided for @forceCloseTitle.
  ///
  /// In tr, this message translates to:
  /// **'Anket şimdi kapansın mı?'**
  String get forceCloseTitle;

  /// No description provided for @forceCloseBody.
  ///
  /// In tr, this message translates to:
  /// **'Oylama biter ve sonuç herkese gösterilir.'**
  String get forceCloseBody;

  /// No description provided for @forceCloseConfirm.
  ///
  /// In tr, this message translates to:
  /// **'Kapat'**
  String get forceCloseConfirm;

  /// No description provided for @pollClosedToast.
  ///
  /// In tr, this message translates to:
  /// **'Anket kapandı.'**
  String get pollClosedToast;

  /// No description provided for @errorPollClosed.
  ///
  /// In tr, this message translates to:
  /// **'Anket kapandı; oyun kaydedilmedi.'**
  String get errorPollClosed;

  /// No description provided for @errorNotAdmin.
  ///
  /// In tr, this message translates to:
  /// **'Bunu yalnızca yöneticiler yapabilir.'**
  String get errorNotAdmin;

  /// No description provided for @loadFailed.
  ///
  /// In tr, this message translates to:
  /// **'Bugünkü anket yüklenemedi.'**
  String get loadFailed;

  /// No description provided for @placesLoadFailed.
  ///
  /// In tr, this message translates to:
  /// **'Mekânlar yüklenemedi.'**
  String get placesLoadFailed;

  /// Bar at the bottom of Bugün after a refresh failed with a server error.
  ///
  /// In tr, this message translates to:
  /// **'Güncellenemedi. {time} itibarıyla olan durum gösteriliyor.'**
  String refreshFailed(String time);

  /// No description provided for @devAccountsHeading.
  ///
  /// In tr, this message translates to:
  /// **'TEST HESAPLARI (DEBUG)'**
  String get devAccountsHeading;

  /// No description provided for @devAddAccount.
  ///
  /// In tr, this message translates to:
  /// **'Hesap ekle'**
  String get devAddAccount;

  /// No description provided for @devForgetAccount.
  ///
  /// In tr, this message translates to:
  /// **'Listeden çıkar'**
  String get devForgetAccount;

  /// No description provided for @devAccountSwitchFailed.
  ///
  /// In tr, this message translates to:
  /// **'Bu hesabın oturumu sona ermiş; listeden çıkarıldı. Yeniden eklemek için tekrar giriş yap.'**
  String get devAccountSwitchFailed;

  /// No description provided for @placesTitle.
  ///
  /// In tr, this message translates to:
  /// **'Mekânlar'**
  String get placesTitle;

  /// No description provided for @placesSearchList.
  ///
  /// In tr, this message translates to:
  /// **'Listede ara'**
  String get placesSearchList;

  /// No description provided for @placesFilterAll.
  ///
  /// In tr, this message translates to:
  /// **'Tümü'**
  String get placesFilterAll;

  /// No description provided for @placesFilterLongAgo.
  ///
  /// In tr, this message translates to:
  /// **'Uzun süredir gidilmeyen'**
  String get placesFilterLongAgo;

  /// No description provided for @placesFilterFavourites.
  ///
  /// In tr, this message translates to:
  /// **'Favoriler'**
  String get placesFilterFavourites;

  /// No description provided for @placesFilterNear.
  ///
  /// In tr, this message translates to:
  /// **'5 dk yürüme'**
  String get placesFilterNear;

  /// No description provided for @placesSortWalk.
  ///
  /// In tr, this message translates to:
  /// **'Yürüme'**
  String get placesSortWalk;

  /// No description provided for @placesSortLast.
  ///
  /// In tr, this message translates to:
  /// **'Son gidiş'**
  String get placesSortLast;

  /// No description provided for @placesSortLike.
  ///
  /// In tr, this message translates to:
  /// **'Yıldız'**
  String get placesSortLike;

  /// No description provided for @placesSortTooltip.
  ///
  /// In tr, this message translates to:
  /// **'Sıralama: {label}'**
  String placesSortTooltip(String label);

  /// No description provided for @placeOnTodaysList.
  ///
  /// In tr, this message translates to:
  /// **'Bugün listede'**
  String get placeOnTodaysList;

  /// No description provided for @placeLikeNew.
  ///
  /// In tr, this message translates to:
  /// **'yeni'**
  String get placeLikeNew;

  /// No description provided for @placeStarsAverage.
  ///
  /// In tr, this message translates to:
  /// **'★ {average}'**
  String placeStarsAverage(String average);

  /// No description provided for @placeNeverVisited.
  ///
  /// In tr, this message translates to:
  /// **'hiç gidilmedi'**
  String get placeNeverVisited;

  /// No description provided for @placeVisitedToday.
  ///
  /// In tr, this message translates to:
  /// **'bugün'**
  String get placeVisitedToday;

  /// No description provided for @placeVisitedYesterday.
  ///
  /// In tr, this message translates to:
  /// **'dün'**
  String get placeVisitedYesterday;

  /// No description provided for @placeDaysAgo.
  ///
  /// In tr, this message translates to:
  /// **'{days} gün önce'**
  String placeDaysAgo(int days);

  /// No description provided for @placeWeeksAgo.
  ///
  /// In tr, this message translates to:
  /// **'{weeks} hafta önce'**
  String placeWeeksAgo(int weeks);

  /// No description provided for @placesShowArchived.
  ///
  /// In tr, this message translates to:
  /// **'{count, plural, =1{Arşivdeki 1 mekânı göster} other{Arşivdeki {count} mekânı göster}}'**
  String placesShowArchived(int count);

  /// No description provided for @placesHideArchived.
  ///
  /// In tr, this message translates to:
  /// **'Arşivi gizle'**
  String get placesHideArchived;

  /// No description provided for @placeArchivedBadge.
  ///
  /// In tr, this message translates to:
  /// **'Arşivde'**
  String get placeArchivedBadge;

  /// No description provided for @placesAdd.
  ///
  /// In tr, this message translates to:
  /// **'Mekân ekle'**
  String get placesAdd;

  /// No description provided for @placesEmptyTitle.
  ///
  /// In tr, this message translates to:
  /// **'Gidilecek yerleri ekle'**
  String get placesEmptyTitle;

  /// No description provided for @placesEmptyBody.
  ///
  /// In tr, this message translates to:
  /// **'Anket her gün bu listeden 5 yer önerir. İlk anketten önce en az 5 mekân eklemeni öneririz.'**
  String get placesEmptyBody;

  /// No description provided for @placesStarterProgress.
  ///
  /// In tr, this message translates to:
  /// **'{count}/5 eklendi'**
  String placesStarterProgress(int count);

  /// No description provided for @placesStarterHeading.
  ///
  /// In tr, this message translates to:
  /// **'OFİSİNE YAKIN · GOOGLE'**
  String get placesStarterHeading;

  /// No description provided for @placesSearchElsewhere.
  ///
  /// In tr, this message translates to:
  /// **'Başka bir yer ara'**
  String get placesSearchElsewhere;

  /// No description provided for @placesNoMatches.
  ///
  /// In tr, this message translates to:
  /// **'Bu filtreye uyan mekân yok.'**
  String get placesNoMatches;

  /// No description provided for @placeAdd.
  ///
  /// In tr, this message translates to:
  /// **'Ekle'**
  String get placeAdd;

  /// No description provided for @placeAdded.
  ///
  /// In tr, this message translates to:
  /// **'Eklendi'**
  String get placeAdded;

  /// No description provided for @placeTagFast.
  ///
  /// In tr, this message translates to:
  /// **'Hızlı'**
  String get placeTagFast;

  /// No description provided for @placeTagVegetarian.
  ///
  /// In tr, this message translates to:
  /// **'Vejetaryen dostu'**
  String get placeTagVegetarian;

  /// No description provided for @placeTagTakeaway.
  ///
  /// In tr, this message translates to:
  /// **'Paket servis'**
  String get placeTagTakeaway;

  /// No description provided for @placeTagCozy.
  ///
  /// In tr, this message translates to:
  /// **'Samimi'**
  String get placeTagCozy;

  /// No description provided for @placeStatWalk.
  ///
  /// In tr, this message translates to:
  /// **'yürüme'**
  String get placeStatWalk;

  /// No description provided for @placeStatPrice.
  ///
  /// In tr, this message translates to:
  /// **'fiyat'**
  String get placeStatPrice;

  /// No description provided for @placeStatLastVisit.
  ///
  /// In tr, this message translates to:
  /// **'son gidiş'**
  String get placeStatLastVisit;

  /// No description provided for @placeStatRatings.
  ///
  /// In tr, this message translates to:
  /// **'{count, plural, =0{değerlendirme yok} other{{count} değerlendirme}}'**
  String placeStatRatings(int count);

  /// No description provided for @placeRecentVisits.
  ///
  /// In tr, this message translates to:
  /// **'SON GİDİŞLER'**
  String get placeRecentVisits;

  /// No description provided for @placeNoVisits.
  ///
  /// In tr, this message translates to:
  /// **'Henüz gidilmedi.'**
  String get placeNoVisits;

  /// No description provided for @placeProposeToday.
  ///
  /// In tr, this message translates to:
  /// **'Bugün öner'**
  String get placeProposeToday;

  /// No description provided for @placeProposedToday.
  ///
  /// In tr, this message translates to:
  /// **'Bugün önerdin'**
  String get placeProposedToday;

  /// No description provided for @placeProposalUsed.
  ///
  /// In tr, this message translates to:
  /// **'Bugünkü önerini kullandın'**
  String get placeProposalUsed;

  /// No description provided for @placeProposedToast.
  ///
  /// In tr, this message translates to:
  /// **'{place} bugünkü listeye eklendi.'**
  String placeProposedToast(String place);

  /// No description provided for @placeDirections.
  ///
  /// In tr, this message translates to:
  /// **'Yol tarifi'**
  String get placeDirections;

  /// No description provided for @placeEditTitle.
  ///
  /// In tr, this message translates to:
  /// **'Mekânı düzenle'**
  String get placeEditTitle;

  /// No description provided for @placeEditSubtitle.
  ///
  /// In tr, this message translates to:
  /// **'Gruptaki herkes düzenleyebilir'**
  String get placeEditSubtitle;

  /// No description provided for @placeNewTitle.
  ///
  /// In tr, this message translates to:
  /// **'Yeni mekân'**
  String get placeNewTitle;

  /// No description provided for @placeFieldName.
  ///
  /// In tr, this message translates to:
  /// **'Ad'**
  String get placeFieldName;

  /// No description provided for @placeFieldCuisine.
  ///
  /// In tr, this message translates to:
  /// **'Mutfak / kategori'**
  String get placeFieldCuisine;

  /// No description provided for @placeFieldWalk.
  ///
  /// In tr, this message translates to:
  /// **'Yürüme süresi'**
  String get placeFieldWalk;

  /// No description provided for @placeWalkAuto.
  ///
  /// In tr, this message translates to:
  /// **'Google’dan otomatik hesaplandı'**
  String get placeWalkAuto;

  /// No description provided for @placeWalkManual.
  ///
  /// In tr, this message translates to:
  /// **'Elle ayarlandı'**
  String get placeWalkManual;

  /// No description provided for @placeWalkLess.
  ///
  /// In tr, this message translates to:
  /// **'Bir dakika azalt'**
  String get placeWalkLess;

  /// No description provided for @placeWalkMore.
  ///
  /// In tr, this message translates to:
  /// **'Bir dakika artır'**
  String get placeWalkMore;

  /// No description provided for @placeFieldPrice.
  ///
  /// In tr, this message translates to:
  /// **'Fiyat'**
  String get placeFieldPrice;

  /// No description provided for @placeFieldTags.
  ///
  /// In tr, this message translates to:
  /// **'Etiketler'**
  String get placeFieldTags;

  /// No description provided for @placeFieldNote.
  ///
  /// In tr, this message translates to:
  /// **'Not (grupta herkes görür)'**
  String get placeFieldNote;

  /// No description provided for @placeLinkedToGoogle.
  ///
  /// In tr, this message translates to:
  /// **'Google’a bağlı'**
  String get placeLinkedToGoogle;

  /// No description provided for @placeLinkedToGoogleHint.
  ///
  /// In tr, this message translates to:
  /// **'Konum ve yol süreleri oradan gelir'**
  String get placeLinkedToGoogleHint;

  /// No description provided for @placeArchive.
  ///
  /// In tr, this message translates to:
  /// **'Arşivle'**
  String get placeArchive;

  /// No description provided for @placeUnarchive.
  ///
  /// In tr, this message translates to:
  /// **'Arşivden çıkar'**
  String get placeUnarchive;

  /// No description provided for @placeSave.
  ///
  /// In tr, this message translates to:
  /// **'Kaydet'**
  String get placeSave;

  /// No description provided for @placeArchivedToast.
  ///
  /// In tr, this message translates to:
  /// **'{place} arşivlendi.'**
  String placeArchivedToast(String place);

  /// No description provided for @placeRestoredToast.
  ///
  /// In tr, this message translates to:
  /// **'{place} listeye geri döndü.'**
  String placeRestoredToast(String place);

  /// No description provided for @placeSavedToast.
  ///
  /// In tr, this message translates to:
  /// **'Kaydedildi.'**
  String get placeSavedToast;

  /// No description provided for @placesSearchTitle.
  ///
  /// In tr, this message translates to:
  /// **'Mekân ekle'**
  String get placesSearchTitle;

  /// No description provided for @placesSearchSubtitle.
  ///
  /// In tr, this message translates to:
  /// **'Google’da ara'**
  String get placesSearchSubtitle;

  /// No description provided for @placesSearchHint.
  ///
  /// In tr, this message translates to:
  /// **'Mekân adı veya yemek (ör. köfte)'**
  String get placesSearchHint;

  /// No description provided for @placesSearchResults.
  ///
  /// In tr, this message translates to:
  /// **'“{query}” için ofise yakın {count} sonuç'**
  String placesSearchResults(String query, int count);

  /// No description provided for @placesSearchNone.
  ///
  /// In tr, this message translates to:
  /// **'“{query}” için sonuç yok.'**
  String placesSearchNone(String query);

  /// No description provided for @placesSearchFooter.
  ///
  /// In tr, this message translates to:
  /// **'Kaynak: Google Places · süreler ofisten yürüyerek'**
  String get placesSearchFooter;

  /// No description provided for @placeInList.
  ///
  /// In tr, this message translates to:
  /// **'Listede'**
  String get placeInList;

  /// No description provided for @placeAddToListLabel.
  ///
  /// In tr, this message translates to:
  /// **'{place}: listeye ekle'**
  String placeAddToListLabel(String place);

  /// No description provided for @placesSearchUnavailable.
  ///
  /// In tr, this message translates to:
  /// **'Google araması şu an kullanılamıyor. Mekânı elle ekleyebilirsin.'**
  String get placesSearchUnavailable;

  /// No description provided for @placesAddManually.
  ///
  /// In tr, this message translates to:
  /// **'Elle ekle'**
  String get placesAddManually;

  /// No description provided for @placeImportFromGoogle.
  ///
  /// In tr, this message translates to:
  /// **'Google’dan'**
  String get placeImportFromGoogle;

  /// No description provided for @placeFactWalk.
  ///
  /// In tr, this message translates to:
  /// **'yürüme'**
  String get placeFactWalk;

  /// No description provided for @placeFactPrice.
  ///
  /// In tr, this message translates to:
  /// **'fiyat (Google)'**
  String get placeFactPrice;

  /// No description provided for @placeFactRating.
  ///
  /// In tr, this message translates to:
  /// **'Google puanı'**
  String get placeFactRating;

  /// No description provided for @placeAlsoPropose.
  ///
  /// In tr, this message translates to:
  /// **'Bugünkü ankete de öner'**
  String get placeAlsoPropose;

  /// No description provided for @placeAlsoProposeHint.
  ///
  /// In tr, this message translates to:
  /// **'Günlük öneri hakkını kullanır'**
  String get placeAlsoProposeHint;

  /// No description provided for @placeAddToList.
  ///
  /// In tr, this message translates to:
  /// **'Listeye ekle'**
  String get placeAddToList;

  /// No description provided for @placeAddedToast.
  ///
  /// In tr, this message translates to:
  /// **'{place} listeye eklendi.'**
  String placeAddedToast(String place);

  /// No description provided for @errorPlaceExists.
  ///
  /// In tr, this message translates to:
  /// **'Bu mekân zaten listede.'**
  String get errorPlaceExists;

  /// No description provided for @errorProposalUsed.
  ///
  /// In tr, this message translates to:
  /// **'Bugünkü önerini kullandın. Bir sonraki ankette yeni hakkın olur.'**
  String get errorProposalUsed;

  /// No description provided for @errorAlreadyOnShortlist.
  ///
  /// In tr, this message translates to:
  /// **'Bu mekân bugünkü listede zaten var.'**
  String get errorAlreadyOnShortlist;

  /// No description provided for @settingsYouAreAdmin.
  ///
  /// In tr, this message translates to:
  /// **'Yöneticisin'**
  String get settingsYouAreAdmin;

  /// No description provided for @settingsAdminCount.
  ///
  /// In tr, this message translates to:
  /// **'{count} yönetici'**
  String settingsAdminCount(int count);

  /// No description provided for @settingsSectionGroup.
  ///
  /// In tr, this message translates to:
  /// **'GRUP'**
  String get settingsSectionGroup;

  /// No description provided for @settingsSectionPoll.
  ///
  /// In tr, this message translates to:
  /// **'ANKET'**
  String get settingsSectionPoll;

  /// No description provided for @settingsSectionMembers.
  ///
  /// In tr, this message translates to:
  /// **'ÜYELER'**
  String get settingsSectionMembers;

  /// No description provided for @settingsSectionDanger.
  ///
  /// In tr, this message translates to:
  /// **'TEHLİKELİ BÖLGE'**
  String get settingsSectionDanger;

  /// No description provided for @settingsOfficeRow.
  ///
  /// In tr, this message translates to:
  /// **'Ofis konumu'**
  String get settingsOfficeRow;

  /// No description provided for @settingsOfficeNotSet.
  ///
  /// In tr, this message translates to:
  /// **'Ayarlanmadı'**
  String get settingsOfficeNotSet;

  /// No description provided for @settingsPollTimesRow.
  ///
  /// In tr, this message translates to:
  /// **'Anket saatleri'**
  String get settingsPollTimesRow;

  /// No description provided for @settingsHolidaysRow.
  ///
  /// In tr, this message translates to:
  /// **'Tatil günleri'**
  String get settingsHolidaysRow;

  /// No description provided for @settingsHolidayExceptions.
  ///
  /// In tr, this message translates to:
  /// **'{count, plural, =0{İstisna yok} other{{count} istisna}}'**
  String settingsHolidayExceptions(int count);

  /// No description provided for @settingsBadWeatherRow.
  ///
  /// In tr, this message translates to:
  /// **'Kötü hava eşiği'**
  String get settingsBadWeatherRow;

  /// No description provided for @settingsBadWeatherValue.
  ///
  /// In tr, this message translates to:
  /// **'Yağmur / < {degrees}°C'**
  String settingsBadWeatherValue(String degrees);

  /// No description provided for @settingsMembersRow.
  ///
  /// In tr, this message translates to:
  /// **'Üyeler ve davet kodu'**
  String get settingsMembersRow;

  /// No description provided for @settingsPeopleCount.
  ///
  /// In tr, this message translates to:
  /// **'{count} kişi'**
  String settingsPeopleCount(int count);

  /// No description provided for @settingsDeleteGroup.
  ///
  /// In tr, this message translates to:
  /// **'Grubu sil'**
  String get settingsDeleteGroup;

  /// No description provided for @settingsDeleteGroupHint.
  ///
  /// In tr, this message translates to:
  /// **'Herkes için, geri alınamaz'**
  String get settingsDeleteGroupHint;

  /// No description provided for @settingsSave.
  ///
  /// In tr, this message translates to:
  /// **'Kaydet'**
  String get settingsSave;

  /// No description provided for @settingsSaved.
  ///
  /// In tr, this message translates to:
  /// **'Kaydedildi.'**
  String get settingsSaved;

  /// No description provided for @settingsTimelineHeading.
  ///
  /// In tr, this message translates to:
  /// **'BİR İŞ GÜNÜ'**
  String get settingsTimelineHeading;

  /// No description provided for @settingsTimelineOpen.
  ///
  /// In tr, this message translates to:
  /// **'Anket açılır, herkese bildirim'**
  String get settingsTimelineOpen;

  /// No description provided for @settingsTimelineMenu.
  ///
  /// In tr, this message translates to:
  /// **'Menü yoksa yükleme hatırlatması'**
  String get settingsTimelineMenu;

  /// No description provided for @settingsTimelineNudge.
  ///
  /// In tr, this message translates to:
  /// **'Oy vermeyenlere hatırlatma'**
  String get settingsTimelineNudge;

  /// No description provided for @settingsTimelineClose.
  ///
  /// In tr, this message translates to:
  /// **'Anket kapanır, sonuç bildirilir'**
  String get settingsTimelineClose;

  /// No description provided for @settingsTimelineRate.
  ///
  /// In tr, this message translates to:
  /// **'Dışarı gidildiyse değerlendirme'**
  String get settingsTimelineRate;

  /// No description provided for @settingsScheduleFootnote.
  ///
  /// In tr, this message translates to:
  /// **'Saat dilimi: {timezone}. Bugünkü anket açıldıysa etkilenmez; değişiklik sonraki anketten itibaren geçerli olur.'**
  String settingsScheduleFootnote(String timezone);

  /// No description provided for @settingsLoadFailed.
  ///
  /// In tr, this message translates to:
  /// **'Grup ayarları yüklenemedi.'**
  String get settingsLoadFailed;

  /// No description provided for @errorInvalidGroupName.
  ///
  /// In tr, this message translates to:
  /// **'Grup adı 1–60 karakter olmalı.'**
  String get errorInvalidGroupName;

  /// No description provided for @step2Heading.
  ///
  /// In tr, this message translates to:
  /// **'2 · DIŞARI ÇIKARSAK NEREYE?'**
  String get step2Heading;

  /// No description provided for @step2Hint.
  ///
  /// In tr, this message translates to:
  /// **'Uygun olan her yeri işaretle. Yalnızca Dışarı kazanırsa sayılır.'**
  String get step2Hint;

  /// No description provided for @step2Empty.
  ///
  /// In tr, this message translates to:
  /// **'Bugünkü listede henüz yer yok. Bir yer öner ya da Mekânlar’dan ekle.'**
  String get step2Empty;

  /// No description provided for @superTokenAvailable.
  ///
  /// In tr, this message translates to:
  /// **'Süper beğeni · 1 hak'**
  String get superTokenAvailable;

  /// No description provided for @superTokenToday.
  ///
  /// In tr, this message translates to:
  /// **'Süper beğeni · bugün kullandın'**
  String get superTokenToday;

  /// No description provided for @superTokenWeek.
  ///
  /// In tr, this message translates to:
  /// **'Süper beğeni · bu hafta kullandın'**
  String get superTokenWeek;

  /// No description provided for @superTokenTomorrow.
  ///
  /// In tr, this message translates to:
  /// **'Süper beğeni · bugün kullanılamaz'**
  String get superTokenTomorrow;

  /// No description provided for @vetoTokenAvailable.
  ///
  /// In tr, this message translates to:
  /// **'Veto · 1 hak'**
  String get vetoTokenAvailable;

  /// No description provided for @vetoTokenToday.
  ///
  /// In tr, this message translates to:
  /// **'Veto · bugün kullandın'**
  String get vetoTokenToday;

  /// No description provided for @vetoTokenWeek.
  ///
  /// In tr, this message translates to:
  /// **'Veto · bu hafta kullandın'**
  String get vetoTokenWeek;

  /// No description provided for @vetoTokenTomorrow.
  ///
  /// In tr, this message translates to:
  /// **'Veto · bugün kullanılamaz'**
  String get vetoTokenTomorrow;

  /// No description provided for @leaderBadge.
  ///
  /// In tr, this message translates to:
  /// **'Önde'**
  String get leaderBadge;

  /// No description provided for @leadByLastVisit.
  ///
  /// In tr, this message translates to:
  /// **'Puanlar eşit · daha uzun süredir gidilmedi'**
  String get leadByLastVisit;

  /// No description provided for @leadByRating.
  ///
  /// In tr, this message translates to:
  /// **'Puanlar eşit · ortalama yıldızı daha yüksek'**
  String get leadByRating;

  /// No description provided for @leadBySuperLike.
  ///
  /// In tr, this message translates to:
  /// **'Puanlar eşit · süper beğeni aldı'**
  String get leadBySuperLike;

  /// No description provided for @sourceFavourite.
  ///
  /// In tr, this message translates to:
  /// **'Favori'**
  String get sourceFavourite;

  /// No description provided for @sourceRotation.
  ///
  /// In tr, this message translates to:
  /// **'Rotasyon'**
  String get sourceRotation;

  /// No description provided for @sourceRotationAgo.
  ///
  /// In tr, this message translates to:
  /// **'Rotasyon · {ago}'**
  String sourceRotationAgo(String ago);

  /// No description provided for @sourceDiscovery.
  ///
  /// In tr, this message translates to:
  /// **'Keşif'**
  String get sourceDiscovery;

  /// No description provided for @sourceProposedBy.
  ///
  /// In tr, this message translates to:
  /// **'{name} önerdi'**
  String sourceProposedBy(String name);

  /// No description provided for @pointsUnit.
  ///
  /// In tr, this message translates to:
  /// **'puan'**
  String get pointsUnit;

  /// No description provided for @noApprovalsYet.
  ///
  /// In tr, this message translates to:
  /// **'Henüz oy yok'**
  String get noApprovalsYet;

  /// No description provided for @approvedByLabel.
  ///
  /// In tr, this message translates to:
  /// **'Uygun diyenler: {names}'**
  String approvedByLabel(String names);

  /// No description provided for @approve.
  ///
  /// In tr, this message translates to:
  /// **'Uygun'**
  String get approve;

  /// No description provided for @approveLabel.
  ///
  /// In tr, this message translates to:
  /// **'{place}: uygun'**
  String approveLabel(String place);

  /// No description provided for @approveUndoLabel.
  ///
  /// In tr, this message translates to:
  /// **'{place}: uygun, geri al'**
  String approveUndoLabel(String place);

  /// No description provided for @superLabel.
  ///
  /// In tr, this message translates to:
  /// **'{place}: süper beğen (+2)'**
  String superLabel(String place);

  /// No description provided for @superUndoLabel.
  ///
  /// In tr, this message translates to:
  /// **'{place}: süper beğeniyi geri al'**
  String superUndoLabel(String place);

  /// No description provided for @vetoLabel.
  ///
  /// In tr, this message translates to:
  /// **'{place}: veto et'**
  String vetoLabel(String place);

  /// No description provided for @superBlockedVeto.
  ///
  /// In tr, this message translates to:
  /// **'Aynı gün hem süper beğeni hem veto kullanılamaz.'**
  String get superBlockedVeto;

  /// No description provided for @superBlockedWeek.
  ///
  /// In tr, this message translates to:
  /// **'Süper beğeni hakkını bu hafta kullandın. Pazartesi yenilenir.'**
  String get superBlockedWeek;

  /// No description provided for @vetoBlockedSuper.
  ///
  /// In tr, this message translates to:
  /// **'Aynı gün hem süper beğeni hem veto kullanılamaz. Vetoyu başka bir gün kullanabilirsin.'**
  String get vetoBlockedSuper;

  /// No description provided for @vetoBlockedWeek.
  ///
  /// In tr, this message translates to:
  /// **'Veto hakkını bu hafta kullandın. Pazartesi yenilenir.'**
  String get vetoBlockedWeek;

  /// No description provided for @superLikedToast.
  ///
  /// In tr, this message translates to:
  /// **'{place} süper beğenildi: +2 puan. Bu haftaki hakkını kullandın.'**
  String superLikedToast(String place);

  /// No description provided for @superUndoneToast.
  ///
  /// In tr, this message translates to:
  /// **'Süper beğeni geri alındı. Hakkın duruyor.'**
  String get superUndoneToast;

  /// No description provided for @vetoTitle.
  ///
  /// In tr, this message translates to:
  /// **'{place} veto edilsin mi?'**
  String vetoTitle(String place);

  /// Veto confirmation. {from} and {to} are the place's score before and after the veto; they can be negative.
  ///
  /// In tr, this message translates to:
  /// **'Bugünkü puanı 2 düşer: {from} → {to}. Listede kalır, oyları silinmez.'**
  String vetoBody(String from, String to);

  /// No description provided for @vetoRuleWeekly.
  ///
  /// In tr, this message translates to:
  /// **'Haftalık tek veto hakkın kullanılır (Pazartesi yenilenir)'**
  String get vetoRuleWeekly;

  /// No description provided for @vetoRuleNoSuper.
  ///
  /// In tr, this message translates to:
  /// **'Bugün süper beğeni kullanamazsın'**
  String get vetoRuleNoSuper;

  /// No description provided for @vetoRuleFinal.
  ///
  /// In tr, this message translates to:
  /// **'Geri alınamaz'**
  String get vetoRuleFinal;

  /// No description provided for @vetoConfirm.
  ///
  /// In tr, this message translates to:
  /// **'Veto et'**
  String get vetoConfirm;

  /// No description provided for @vetoedToast.
  ///
  /// In tr, this message translates to:
  /// **'{place} veto edildi: −2 puan. Bugün süper beğeni kullanamazsın.'**
  String vetoedToast(String place);

  /// Under a place on the poll. {names} is a comma-separated list (Sen for the user); {points} is the penalty, e.g. −2 or −4.
  ///
  /// In tr, this message translates to:
  /// **'Veto: {names} · {points}'**
  String vetoChip(String names, String points);

  /// No description provided for @vetoedByYouLabel.
  ///
  /// In tr, this message translates to:
  /// **'{place}: veto ettin'**
  String vetoedByYouLabel(String place);

  /// No description provided for @proposeButton.
  ///
  /// In tr, this message translates to:
  /// **'Yer öner'**
  String get proposeButton;

  /// No description provided for @proposeDaily.
  ///
  /// In tr, this message translates to:
  /// **'· günde 1'**
  String get proposeDaily;

  /// No description provided for @proposeTitle.
  ///
  /// In tr, this message translates to:
  /// **'Bugün için yer öner'**
  String get proposeTitle;

  /// No description provided for @proposeBody.
  ///
  /// In tr, this message translates to:
  /// **'Günde 1 öneri hakkın var. Önerdiğin yer bugünkü listeye girer, herkes oylayabilir.'**
  String get proposeBody;

  /// No description provided for @proposeUsedNote.
  ///
  /// In tr, this message translates to:
  /// **'Bugünkü önerini kullandın: {place}. Bir sonraki ankette yeni hakkın olur.'**
  String proposeUsedNote(String place);

  /// No description provided for @proposeGroupLongAgo.
  ///
  /// In tr, this message translates to:
  /// **'UZUN SÜREDİR GİDİLMEYEN'**
  String get proposeGroupLongAgo;

  /// No description provided for @proposeGroupOthers.
  ///
  /// In tr, this message translates to:
  /// **'DİĞERLERİ'**
  String get proposeGroupOthers;

  /// No description provided for @proposeAction.
  ///
  /// In tr, this message translates to:
  /// **'Öner'**
  String get proposeAction;

  /// No description provided for @proposedAction.
  ///
  /// In tr, this message translates to:
  /// **'Önerdin'**
  String get proposedAction;

  /// No description provided for @proposeRowLabel.
  ///
  /// In tr, this message translates to:
  /// **'{place}: bugün için öner'**
  String proposeRowLabel(String place);

  /// No description provided for @proposeSearchGoogle.
  ///
  /// In tr, this message translates to:
  /// **'Listede yok mu? Google’da ara'**
  String get proposeSearchGoogle;

  /// No description provided for @proposeNoPlaces.
  ///
  /// In tr, this message translates to:
  /// **'Grubun listesinde henüz mekân yok.'**
  String get proposeNoPlaces;

  /// No description provided for @resultOutEyebrow.
  ///
  /// In tr, this message translates to:
  /// **'BUGÜN DIŞARIDAYIZ'**
  String get resultOutEyebrow;

  /// No description provided for @resultCafEyebrow.
  ///
  /// In tr, this message translates to:
  /// **'BUGÜN YEMEKHANEDEYİZ'**
  String get resultCafEyebrow;

  /// No description provided for @resultPeople.
  ///
  /// In tr, this message translates to:
  /// **'{count, plural, =0{puan} other{puan · {count} kişi uygun dedi}}'**
  String resultPeople(int count);

  /// No description provided for @resultSuperNote.
  ///
  /// In tr, this message translates to:
  /// **'{name} süper beğendi'**
  String resultSuperNote(String name);

  /// No description provided for @resultSuperNoteYou.
  ///
  /// In tr, this message translates to:
  /// **'Süper beğendin'**
  String get resultSuperNoteYou;

  /// No description provided for @resultPeopleNote.
  ///
  /// In tr, this message translates to:
  /// **'{count} kişi uygun dedi'**
  String resultPeopleNote(int count);

  /// No description provided for @resultNoneTitle.
  ///
  /// In tr, this message translates to:
  /// **'Karar çıkmadı'**
  String get resultNoneTitle;

  /// No description provided for @resultNoneBody.
  ///
  /// In tr, this message translates to:
  /// **'Bugün kimse oy vermedi. Herkes kendi planını yapıyor.'**
  String get resultNoneBody;

  /// No description provided for @resultNoneTokens.
  ///
  /// In tr, this message translates to:
  /// **'Süper beğeni ve veto hakların duruyor'**
  String get resultNoneTokens;

  /// No description provided for @resultNoneHistory.
  ///
  /// In tr, this message translates to:
  /// **'Bugün istatistiklere sayılmaz'**
  String get resultNoneHistory;

  /// No description provided for @resultNoneNext.
  ///
  /// In tr, this message translates to:
  /// **'Sonraki anket: {day} {time}'**
  String resultNoneNext(String day, String time);

  /// No description provided for @resultCafFallbackSub.
  ///
  /// In tr, this message translates to:
  /// **'Dışarı kazandı ama gidecek yer kalmadı'**
  String get resultCafFallbackSub;

  /// No description provided for @noticeForcedTitle.
  ///
  /// In tr, this message translates to:
  /// **'Anket erken kapatıldı'**
  String get noticeForcedTitle;

  /// No description provided for @noticeForcedBody.
  ///
  /// In tr, this message translates to:
  /// **'{name} (yönetici) anketi erken kapattı ({time}). O ana kadar verilen oylar sayıldı.'**
  String noticeForcedBody(String name, String time);

  /// No description provided for @noticeForcedBodyYou.
  ///
  /// In tr, this message translates to:
  /// **'Anketi erken kapattın ({time}). O ana kadar verilen oylar sayıldı.'**
  String noticeForcedBodyYou(String time);

  /// No description provided for @noticeTieTitle.
  ///
  /// In tr, this message translates to:
  /// **'Berabere: {a}–{b}'**
  String noticeTieTitle(int a, int b);

  /// No description provided for @noticeTieBadWeather.
  ///
  /// In tr, this message translates to:
  /// **'Hava kötü olduğu için eşitlikte yemekhane kazandı.'**
  String get noticeTieBadWeather;

  /// No description provided for @noticeTieGoodWeather.
  ///
  /// In tr, this message translates to:
  /// **'Hava iyi olduğu için eşitlikte dışarı kazandı.'**
  String get noticeTieGoodWeather;

  /// No description provided for @noticePlaceTieLongest.
  ///
  /// In tr, this message translates to:
  /// **'{other} ile eşitti. En uzun süredir gidilmeyen yer kazandı.'**
  String noticePlaceTieLongest(String other);

  /// No description provided for @noticePlaceTieRating.
  ///
  /// In tr, this message translates to:
  /// **'{other} ile eşitti. Ortalama yıldızı daha yüksek olan yer kazandı.'**
  String noticePlaceTieRating(String other);

  /// No description provided for @noticePlaceTieSuper.
  ///
  /// In tr, this message translates to:
  /// **'{other} ile eşitti. Süper beğeni alan yer kazandı.'**
  String noticePlaceTieSuper(String other);

  /// No description provided for @noticePlaceTieRandom.
  ///
  /// In tr, this message translates to:
  /// **'{other} ile eşitti. Diğer kurallar eşitliği bozmadığı için yer kura ile seçildi.'**
  String noticePlaceTieRandom(String other);

  /// No description provided for @noticeFallbackTitle.
  ///
  /// In tr, this message translates to:
  /// **'Yemekhaneye dönüldü'**
  String get noticeFallbackTitle;

  /// No description provided for @noticeFallbackBody.
  ///
  /// In tr, this message translates to:
  /// **'Dışarı kazandı ama listede gidilecek yer kalmadı. Liste boş kalınca kural gereği yemekhane seçilir.'**
  String get noticeFallbackBody;

  /// No description provided for @breakdownHeading.
  ///
  /// In tr, this message translates to:
  /// **'NASIL KARAR VERİLDİ'**
  String get breakdownHeading;

  /// No description provided for @breakdownStep1.
  ///
  /// In tr, this message translates to:
  /// **'1 · Yemekhane mi, dışarı mı?'**
  String get breakdownStep1;

  /// No description provided for @breakdownStep2.
  ///
  /// In tr, this message translates to:
  /// **'2 · Dışarı çıkarsak nereye?'**
  String get breakdownStep2;

  /// No description provided for @tieBadge.
  ///
  /// In tr, this message translates to:
  /// **'Berabere'**
  String get tieBadge;

  /// No description provided for @breakdownNotCounted.
  ///
  /// In tr, this message translates to:
  /// **'Dışarı kazanmadığı için yer oyları sayılmadı. Kullanılan süper beğeni ve vetolar bu hafta için harcandı.'**
  String get breakdownNotCounted;

  /// No description provided for @breakdownEmpty.
  ///
  /// In tr, this message translates to:
  /// **'Bugünkü listede yer yoktu.'**
  String get breakdownEmpty;

  /// No description provided for @pointsCount.
  ///
  /// In tr, this message translates to:
  /// **'{count} puan'**
  String pointsCount(int count);

  /// No description provided for @vetoByShort.
  ///
  /// In tr, this message translates to:
  /// **'veto · {name} · {points}'**
  String vetoByShort(String name, String points);

  /// No description provided for @winnerLabel.
  ///
  /// In tr, this message translates to:
  /// **'Kazanan'**
  String get winnerLabel;

  /// No description provided for @directionsWithWalk.
  ///
  /// In tr, this message translates to:
  /// **'Yol tarifi · {duration}'**
  String directionsWithWalk(String duration);

  /// No description provided for @enjoyMeal.
  ///
  /// In tr, this message translates to:
  /// **'Afiyet olsun!'**
  String get enjoyMeal;

  /// No description provided for @step1BarLabel.
  ///
  /// In tr, this message translates to:
  /// **'Yemekhane {caf}, Dışarı {out}'**
  String step1BarLabel(int caf, int out);

  /// No description provided for @errorCandidateUnavailable.
  ///
  /// In tr, this message translates to:
  /// **'Bu yer artık bugünkü listede değil.'**
  String get errorCandidateUnavailable;

  /// No description provided for @errorSuperUsedWeek.
  ///
  /// In tr, this message translates to:
  /// **'Süper beğeni hakkını bu hafta kullandın. Pazartesi yenilenir.'**
  String get errorSuperUsedWeek;

  /// No description provided for @errorVetoUsedWeek.
  ///
  /// In tr, this message translates to:
  /// **'Veto hakkını bu hafta kullandın. Pazartesi yenilenir.'**
  String get errorVetoUsedWeek;

  /// No description provided for @errorSuperVetoSameDay.
  ///
  /// In tr, this message translates to:
  /// **'Aynı gün hem süper beğeni hem veto kullanılamaz.'**
  String get errorSuperVetoSameDay;

  /// No description provided for @errorLastPlace.
  ///
  /// In tr, this message translates to:
  /// **'Son kalan yer veto edilemez.'**
  String get errorLastPlace;

  /// No description provided for @weatherNoon.
  ///
  /// In tr, this message translates to:
  /// **'12:00'**
  String get weatherNoon;

  /// No description provided for @weatherNow.
  ///
  /// In tr, this message translates to:
  /// **'Şimdi'**
  String get weatherNow;

  /// No description provided for @weatherTitle.
  ///
  /// In tr, this message translates to:
  /// **'{time} · {temp}°'**
  String weatherTitle(String time, int temp);

  /// No description provided for @weatherFeels.
  ///
  /// In tr, this message translates to:
  /// **'hissedilen {temp}°'**
  String weatherFeels(int temp);

  /// No description provided for @weatherPrecip.
  ///
  /// In tr, this message translates to:
  /// **'{mm} mm/sa'**
  String weatherPrecip(String mm);

  /// No description provided for @weatherBadBadge.
  ///
  /// In tr, this message translates to:
  /// **'Kötü hava'**
  String get weatherBadBadge;

  /// No description provided for @weatherBadRule.
  ///
  /// In tr, this message translates to:
  /// **'Eşitlikte yemekhane · en fazla {minutes} dk yürüyüş'**
  String weatherBadRule(int minutes);

  /// No description provided for @weatherClear.
  ///
  /// In tr, this message translates to:
  /// **'Açık'**
  String get weatherClear;

  /// No description provided for @weatherMainlyClear.
  ///
  /// In tr, this message translates to:
  /// **'Az bulutlu'**
  String get weatherMainlyClear;

  /// No description provided for @weatherPartlyCloudy.
  ///
  /// In tr, this message translates to:
  /// **'Parçalı bulutlu'**
  String get weatherPartlyCloudy;

  /// No description provided for @weatherOvercast.
  ///
  /// In tr, this message translates to:
  /// **'Kapalı'**
  String get weatherOvercast;

  /// No description provided for @weatherFog.
  ///
  /// In tr, this message translates to:
  /// **'Sisli'**
  String get weatherFog;

  /// No description provided for @weatherDrizzle.
  ///
  /// In tr, this message translates to:
  /// **'Çiseleyen yağmur'**
  String get weatherDrizzle;

  /// No description provided for @weatherRain.
  ///
  /// In tr, this message translates to:
  /// **'Yağmurlu'**
  String get weatherRain;

  /// No description provided for @weatherSnow.
  ///
  /// In tr, this message translates to:
  /// **'Karlı'**
  String get weatherSnow;

  /// No description provided for @weatherShowers.
  ///
  /// In tr, this message translates to:
  /// **'Sağanak yağışlı'**
  String get weatherShowers;

  /// No description provided for @weatherThunder.
  ///
  /// In tr, this message translates to:
  /// **'Gök gürültülü'**
  String get weatherThunder;

  /// No description provided for @notifSettingsTitle.
  ///
  /// In tr, this message translates to:
  /// **'Bildirimler'**
  String get notifSettingsTitle;

  /// No description provided for @notifSettingsSub.
  ///
  /// In tr, this message translates to:
  /// **'Tüm gruplarında geçerli'**
  String get notifSettingsSub;

  /// No description provided for @notifSection.
  ///
  /// In tr, this message translates to:
  /// **'BİLDİRİMLER'**
  String get notifSection;

  /// No description provided for @notifPollOpen.
  ///
  /// In tr, this message translates to:
  /// **'Anket açılışı'**
  String get notifPollOpen;

  /// No description provided for @notifPollOpenHint.
  ///
  /// In tr, this message translates to:
  /// **'Her grubun açılış saatinde'**
  String get notifPollOpenHint;

  /// No description provided for @notifMenuReminder.
  ///
  /// In tr, this message translates to:
  /// **'Menü hatırlatması'**
  String get notifMenuReminder;

  /// No description provided for @notifMenuReminderHint.
  ///
  /// In tr, this message translates to:
  /// **'Menü henüz eklenmediyse'**
  String get notifMenuReminderHint;

  /// No description provided for @notifVoteNudge.
  ///
  /// In tr, this message translates to:
  /// **'Oy vermediysen hatırlat'**
  String get notifVoteNudge;

  /// No description provided for @notifVoteNudgeHint.
  ///
  /// In tr, this message translates to:
  /// **'Kapanıştan önce'**
  String get notifVoteNudgeHint;

  /// No description provided for @notifResult.
  ///
  /// In tr, this message translates to:
  /// **'Sonuç'**
  String get notifResult;

  /// No description provided for @notifResultHint.
  ///
  /// In tr, this message translates to:
  /// **'Anket kapanınca'**
  String get notifResultHint;

  /// No description provided for @notifFoot.
  ///
  /// In tr, this message translates to:
  /// **'Katılmadığın günlerde bildirim gelmez.'**
  String get notifFoot;

  /// No description provided for @notifBlockedTitle.
  ///
  /// In tr, this message translates to:
  /// **'Bildirimler kapalı'**
  String get notifBlockedTitle;

  /// No description provided for @notifBlockedBody.
  ///
  /// In tr, this message translates to:
  /// **'Telefonun Lunchly bildirimlerini göstermiyor. Açarsan anket ve karar bildirimleri gelir.'**
  String get notifBlockedBody;

  /// No description provided for @notifBlockedAction.
  ///
  /// In tr, this message translates to:
  /// **'Aç'**
  String get notifBlockedAction;

  /// No description provided for @notifPhoneSection.
  ///
  /// In tr, this message translates to:
  /// **'TELEFON'**
  String get notifPhoneSection;

  /// No description provided for @menuCardTitle.
  ///
  /// In tr, this message translates to:
  /// **'Yemekhane menüsü'**
  String get menuCardTitle;

  /// No description provided for @menuCardBy.
  ///
  /// In tr, this message translates to:
  /// **'{name} yükledi · {time}'**
  String menuCardBy(String name, String time);

  /// No description provided for @menuJustNow.
  ///
  /// In tr, this message translates to:
  /// **'şimdi'**
  String get menuJustNow;

  /// No description provided for @menuChange.
  ///
  /// In tr, this message translates to:
  /// **'Menüyü değiştir'**
  String get menuChange;

  /// No description provided for @menuEmptyTitle.
  ///
  /// In tr, this message translates to:
  /// **'Menü henüz yüklenmedi'**
  String get menuEmptyTitle;

  /// No description provided for @menuEmptyBody.
  ///
  /// In tr, this message translates to:
  /// **'Yemekhanenin Instagram hikâyesinin ekran görüntüsünü paylaş, menüyü Lunchly çıkarsın.'**
  String get menuEmptyBody;

  /// No description provided for @menuAdd.
  ///
  /// In tr, this message translates to:
  /// **'Menüyü ekle'**
  String get menuAdd;

  /// No description provided for @menuCatSoup.
  ///
  /// In tr, this message translates to:
  /// **'ÇORBA'**
  String get menuCatSoup;

  /// No description provided for @menuCatMain.
  ///
  /// In tr, this message translates to:
  /// **'ANA YEMEK'**
  String get menuCatMain;

  /// No description provided for @menuCatSide.
  ///
  /// In tr, this message translates to:
  /// **'YAN YEMEK'**
  String get menuCatSide;

  /// No description provided for @menuCatDessert.
  ///
  /// In tr, this message translates to:
  /// **'TATLI'**
  String get menuCatDessert;

  /// No description provided for @menuCatOther.
  ///
  /// In tr, this message translates to:
  /// **'DİĞER'**
  String get menuCatOther;

  /// No description provided for @menuAddSoup.
  ///
  /// In tr, this message translates to:
  /// **'Çorba ekle'**
  String get menuAddSoup;

  /// No description provided for @menuAddMain.
  ///
  /// In tr, this message translates to:
  /// **'Ana yemek ekle'**
  String get menuAddMain;

  /// No description provided for @menuAddSide.
  ///
  /// In tr, this message translates to:
  /// **'Yan yemek ekle'**
  String get menuAddSide;

  /// No description provided for @menuAddDessert.
  ///
  /// In tr, this message translates to:
  /// **'Tatlı ekle'**
  String get menuAddDessert;

  /// No description provided for @menuAddOther.
  ///
  /// In tr, this message translates to:
  /// **'Diğer ekle'**
  String get menuAddOther;

  /// No description provided for @menuSourceTitle.
  ///
  /// In tr, this message translates to:
  /// **'Bugünün menüsünü ekle'**
  String get menuSourceTitle;

  /// No description provided for @menuSourceBody.
  ///
  /// In tr, this message translates to:
  /// **'Yemekhane menüyü Instagram hikâyelerinde paylaşıyor. Ekran görüntülerini ver, gerisini Lunchly halletsin.'**
  String get menuSourceBody;

  /// No description provided for @menuHowTo1.
  ///
  /// In tr, this message translates to:
  /// **'Instagram’da yemekhanenin hikâyelerini aç'**
  String get menuHowTo1;

  /// No description provided for @menuHowTo2.
  ///
  /// In tr, this message translates to:
  /// **'Menünün olduğu her hikâyenin ekran görüntüsünü al (ana yemek, tatlılar…)'**
  String get menuHowTo2;

  /// No description provided for @menuHowTo3.
  ///
  /// In tr, this message translates to:
  /// **'Ekran görüntülerini buradan seç'**
  String get menuHowTo3;

  /// No description provided for @menuHowTo3Share.
  ///
  /// In tr, this message translates to:
  /// **'Buradan hepsini seç ya da Paylaş → Lunchly'**
  String get menuHowTo3Share;

  /// No description provided for @menuShareUnusable.
  ///
  /// In tr, this message translates to:
  /// **'Paylaşılan görseli açamadık. 10 MB’tan küçük bir PNG, JPG ya da WebP ekran görüntüsü paylaş.'**
  String get menuShareUnusable;

  /// No description provided for @menuPickGallery.
  ///
  /// In tr, this message translates to:
  /// **'Galeriden ekran görüntüleri seç'**
  String get menuPickGallery;

  /// No description provided for @menuPickLimit.
  ///
  /// In tr, this message translates to:
  /// **'Bir seferde en fazla {max} görsel'**
  String menuPickLimit(int max);

  /// No description provided for @menuManual.
  ///
  /// In tr, this message translates to:
  /// **'Elle yaz'**
  String get menuManual;

  /// No description provided for @menuClose.
  ///
  /// In tr, this message translates to:
  /// **'Kapat'**
  String get menuClose;

  /// No description provided for @menuFlowAddTitle.
  ///
  /// In tr, this message translates to:
  /// **'Menü ekle'**
  String get menuFlowAddTitle;

  /// No description provided for @menuFlowReadingTitle.
  ///
  /// In tr, this message translates to:
  /// **'Menü okunuyor'**
  String get menuFlowReadingTitle;

  /// No description provided for @menuFlowAddingTitle.
  ///
  /// In tr, this message translates to:
  /// **'Hikâye ekleniyor'**
  String get menuFlowAddingTitle;

  /// No description provided for @menuFlowReviewTitle.
  ///
  /// In tr, this message translates to:
  /// **'Kontrol et ve yayınla'**
  String get menuFlowReviewTitle;

  /// No description provided for @menuFlowManualTitle.
  ///
  /// In tr, this message translates to:
  /// **'Menüyü elle yaz'**
  String get menuFlowManualTitle;

  /// No description provided for @menuFlowFailedTitle.
  ///
  /// In tr, this message translates to:
  /// **'Menü okunamadı'**
  String get menuFlowFailedTitle;

  /// No description provided for @menuIntakeTitle.
  ///
  /// In tr, this message translates to:
  /// **'Bugünün menüsü bu mu?'**
  String get menuIntakeTitle;

  /// No description provided for @menuIntakeTitleMany.
  ///
  /// In tr, this message translates to:
  /// **'Bugünün menüsü bunlar mı?'**
  String get menuIntakeTitleMany;

  /// No description provided for @menuIntakeBody.
  ///
  /// In tr, this message translates to:
  /// **'Yemekleri okuyup Türkçe ve İngilizce listeleriz. Menü birden fazla hikâyedeyse hepsini ekle; aynı yemek bir kez yazılır. Yayınlamadan önce kontrol edersin.'**
  String get menuIntakeBody;

  /// No description provided for @menuShotsLabel.
  ///
  /// In tr, this message translates to:
  /// **'EKRAN GÖRÜNTÜLERİ · {count}/{max}'**
  String menuShotsLabel(int count, int max);

  /// No description provided for @menuShotAdd.
  ///
  /// In tr, this message translates to:
  /// **'Ekle'**
  String get menuShotAdd;

  /// No description provided for @menuShotAddLabel.
  ///
  /// In tr, this message translates to:
  /// **'Ekran görüntüsü ekle'**
  String get menuShotAddLabel;

  /// No description provided for @menuShotRemove.
  ///
  /// In tr, this message translates to:
  /// **'{n}. görseli çıkar'**
  String menuShotRemove(int n);

  /// No description provided for @menuShotZoom.
  ///
  /// In tr, this message translates to:
  /// **'{n}. görseli büyüt'**
  String menuShotZoom(int n);

  /// No description provided for @menuShotsFull.
  ///
  /// In tr, this message translates to:
  /// **'En fazla {max} görsel eklenebilir'**
  String menuShotsFull(int max);

  /// No description provided for @menuSharedAdded.
  ///
  /// In tr, this message translates to:
  /// **'Paylaşılan görsel bu menüye eklendi · {count}/{max}'**
  String menuSharedAdded(int count, int max);

  /// No description provided for @menuForGroup.
  ///
  /// In tr, this message translates to:
  /// **'HANGİ GRUP İÇİN?'**
  String get menuForGroup;

  /// No description provided for @menuGroupHasMenuAdd.
  ///
  /// In tr, this message translates to:
  /// **'Menü var · yeni yemekler eklenir'**
  String get menuGroupHasMenuAdd;

  /// No description provided for @menuGroupNoMenu.
  ///
  /// In tr, this message translates to:
  /// **'Bugün için henüz menü yok'**
  String get menuGroupNoMenu;

  /// No description provided for @menuReplaceWarnTitle.
  ///
  /// In tr, this message translates to:
  /// **'Bugünün menüsüne eklenecek'**
  String get menuReplaceWarnTitle;

  /// No description provided for @menuReplaceWarnBody.
  ///
  /// In tr, this message translates to:
  /// **'Menüyü {name} yükledi ({time} · {count} yemek). Okunan yeni yemekler bu menüye eklenir, aynı olanlar atlanır. İstersen yayınlarken menünün tamamını değiştirebilirsin.'**
  String menuReplaceWarnBody(String name, String time, int count);

  /// No description provided for @menuRead.
  ///
  /// In tr, this message translates to:
  /// **'Menüyü oku'**
  String get menuRead;

  /// No description provided for @menuReadMany.
  ///
  /// In tr, this message translates to:
  /// **'{count} görseli oku'**
  String menuReadMany(int count);

  /// No description provided for @menuImageCount.
  ///
  /// In tr, this message translates to:
  /// **'{count} görsel'**
  String menuImageCount(int count);

  /// No description provided for @menuStageUploaded.
  ///
  /// In tr, this message translates to:
  /// **'Görsel yüklendi'**
  String get menuStageUploaded;

  /// No description provided for @menuStageUploadedMany.
  ///
  /// In tr, this message translates to:
  /// **'{count} görsel yüklendi'**
  String menuStageUploadedMany(int count);

  /// No description provided for @menuStageReading.
  ///
  /// In tr, this message translates to:
  /// **'Yemekler okunuyor'**
  String get menuStageReading;

  /// No description provided for @menuStageReadingMany.
  ///
  /// In tr, this message translates to:
  /// **'Yemekler okunuyor, tekrarlar ayıklanıyor'**
  String get menuStageReadingMany;

  /// No description provided for @menuStageUploadedNew.
  ///
  /// In tr, this message translates to:
  /// **'Yeni görsel yüklendi'**
  String get menuStageUploadedNew;

  /// No description provided for @menuStageAdding.
  ///
  /// In tr, this message translates to:
  /// **'Listeye ekleniyor'**
  String get menuStageAdding;

  /// No description provided for @menuStageTranslating.
  ///
  /// In tr, this message translates to:
  /// **'İngilizceye çevriliyor'**
  String get menuStageTranslating;

  /// No description provided for @menuReadingNote.
  ///
  /// In tr, this message translates to:
  /// **'Genelde 5–10 saniye sürer.'**
  String get menuReadingNote;

  /// No description provided for @menuNotFoundTitle.
  ///
  /// In tr, this message translates to:
  /// **'Bu görselde menü bulamadık'**
  String get menuNotFoundTitle;

  /// No description provided for @menuNotFoundBody.
  ///
  /// In tr, this message translates to:
  /// **'Görsel bulanık olabilir ya da menünün olduğu kısım kesilmiş olabilir. Hikâyenin tamamı görünecek şekilde yeni bir ekran görüntüsü dene.'**
  String get menuNotFoundBody;

  /// No description provided for @menuReadErrorTitle.
  ///
  /// In tr, this message translates to:
  /// **'Menüyü şu an okuyamadık'**
  String get menuReadErrorTitle;

  /// No description provided for @menuReadErrorBody.
  ///
  /// In tr, this message translates to:
  /// **'Bağlantı ya da okuma servisi yanıt vermedi. Biraz sonra tekrar dene ya da menüyü elle yaz.'**
  String get menuReadErrorBody;

  /// No description provided for @menuReadLimitBody.
  ///
  /// In tr, this message translates to:
  /// **'Bugün çok sayıda menü okuttun. Yarın tekrar dene ya da menüyü elle yaz.'**
  String get menuReadLimitBody;

  /// No description provided for @menuImagesTooLarge.
  ///
  /// In tr, this message translates to:
  /// **'Görsellerin toplam boyutu çok büyük. Daha az görselle tekrar dene ya da menüyü elle yaz.'**
  String get menuImagesTooLarge;

  /// No description provided for @menuPickOther.
  ///
  /// In tr, this message translates to:
  /// **'Başka görsel seç'**
  String get menuPickOther;

  /// No description provided for @menuFound.
  ///
  /// In tr, this message translates to:
  /// **'{count} yemek bulundu'**
  String menuFound(int count);

  /// No description provided for @menuFoundMany.
  ///
  /// In tr, this message translates to:
  /// **'{dishes} yemek · {images} görsel'**
  String menuFoundMany(int dishes, int images);

  /// No description provided for @menuAddShot.
  ///
  /// In tr, this message translates to:
  /// **'Başka hikâye ekle (tatlılar, yan yemekler…) · {count}/{max}'**
  String menuAddShot(int count, int max);

  /// No description provided for @menuAddedNote.
  ///
  /// In tr, this message translates to:
  /// **'Yeni görselden {count} yemek eklendi.'**
  String menuAddedNote(int count);

  /// No description provided for @menuAddedSkipped.
  ///
  /// In tr, this message translates to:
  /// **'{count} tanesi zaten listede olduğu için atlandı.'**
  String menuAddedSkipped(int count);

  /// No description provided for @menuAddedNone.
  ///
  /// In tr, this message translates to:
  /// **'Yeni görseldeki yemeklerin hepsi zaten listede.'**
  String get menuAddedNone;

  /// No description provided for @menuFresh.
  ///
  /// In tr, this message translates to:
  /// **'YENİ'**
  String get menuFresh;

  /// No description provided for @menuReviewHint.
  ///
  /// In tr, this message translates to:
  /// **'Yanlış okunan varsa düzelt. İngilizce adları otomatik çevirdik.'**
  String get menuReviewHint;

  /// No description provided for @menuUnsureCount.
  ///
  /// In tr, this message translates to:
  /// **'{count} tanesinden emin değiliz'**
  String menuUnsureCount(int count);

  /// No description provided for @menuManualHint.
  ///
  /// In tr, this message translates to:
  /// **'Kategoriye göre ekle. İngilizce boş kalırsa yayınlarken otomatik çevrilir.'**
  String get menuManualHint;

  /// No description provided for @menuNameTrHint.
  ///
  /// In tr, this message translates to:
  /// **'Türkçe adı'**
  String get menuNameTrHint;

  /// No description provided for @menuNameEnHint.
  ///
  /// In tr, this message translates to:
  /// **'İngilizcesi (isteğe bağlı)'**
  String get menuNameEnHint;

  /// No description provided for @menuUnsureItem.
  ///
  /// In tr, this message translates to:
  /// **'Görselde net değil, kontrol et'**
  String get menuUnsureItem;

  /// No description provided for @menuItemOk.
  ///
  /// In tr, this message translates to:
  /// **'Doğru'**
  String get menuItemOk;

  /// No description provided for @menuItemDelete.
  ///
  /// In tr, this message translates to:
  /// **'{name}: sil'**
  String menuItemDelete(String name);

  /// No description provided for @menuEmptyRow.
  ///
  /// In tr, this message translates to:
  /// **'Boş satır'**
  String get menuEmptyRow;

  /// No description provided for @menuPublish.
  ///
  /// In tr, this message translates to:
  /// **'Menüyü yayınla'**
  String get menuPublish;

  /// No description provided for @menuPublishNote.
  ///
  /// In tr, this message translates to:
  /// **'Bu grubun bugünkü menü hatırlatması gönderilmez'**
  String get menuPublishNote;

  /// No description provided for @menuAddToMenu.
  ///
  /// In tr, this message translates to:
  /// **'Menüye ekle'**
  String get menuAddToMenu;

  /// No description provided for @menuAddNote.
  ///
  /// In tr, this message translates to:
  /// **'Mevcut menüye eklenir, aynı yemekler atlanır'**
  String get menuAddNote;

  /// No description provided for @menuAddSheetTitle.
  ///
  /// In tr, this message translates to:
  /// **'Bugünün menüsüne eklensin mi?'**
  String get menuAddSheetTitle;

  /// No description provided for @menuAddSheetNew.
  ///
  /// In tr, this message translates to:
  /// **'EKLENECEK'**
  String get menuAddSheetNew;

  /// No description provided for @menuAddSheetCount.
  ///
  /// In tr, this message translates to:
  /// **'+{count} yemek'**
  String menuAddSheetCount(int count);

  /// No description provided for @menuAddSheetTotal.
  ///
  /// In tr, this message translates to:
  /// **'Eklenince {count} yemek olur.'**
  String menuAddSheetTotal(int count);

  /// No description provided for @menuAddSheetSkipped.
  ///
  /// In tr, this message translates to:
  /// **'{count} yemek zaten menüde olduğu için atlanır.'**
  String menuAddSheetSkipped(int count);

  /// No description provided for @menuReplaceAll.
  ///
  /// In tr, this message translates to:
  /// **'Hepsini değiştir ({count} yemek)'**
  String menuReplaceAll(int count);

  /// No description provided for @menuReplaceCurrent.
  ///
  /// In tr, this message translates to:
  /// **'ŞU ANKİ'**
  String get menuReplaceCurrent;

  /// No description provided for @menuDishCount.
  ///
  /// In tr, this message translates to:
  /// **'{count} yemek'**
  String menuDishCount(int count);

  /// No description provided for @menuReplaceYou.
  ///
  /// In tr, this message translates to:
  /// **'Sen · şimdi'**
  String get menuReplaceYou;

  /// No description provided for @menuReplaceBody.
  ///
  /// In tr, this message translates to:
  /// **'Gruba bildirim gitmez; menü kartı sessizce güncellenir.'**
  String get menuReplaceBody;

  /// No description provided for @menuPublishedTitle.
  ///
  /// In tr, this message translates to:
  /// **'Menü yayınlandı'**
  String get menuPublishedTitle;

  /// No description provided for @menuPublishedBody.
  ///
  /// In tr, this message translates to:
  /// **'{group} için bugünün menüsü hazır. Teşekkürler, ekip sana bir çay borçlu.'**
  String menuPublishedBody(String group);

  /// No description provided for @menuUpdatedTitle.
  ///
  /// In tr, this message translates to:
  /// **'Menü güncellendi'**
  String get menuUpdatedTitle;

  /// No description provided for @menuUpdatedBody.
  ///
  /// In tr, this message translates to:
  /// **'{group} menüsüne {count} yemek eklendi. Teşekkürler, ekip sana bir çay borçlu.'**
  String menuUpdatedBody(String group, int count);

  /// No description provided for @menuCardByTwo.
  ///
  /// In tr, this message translates to:
  /// **'{first} ve {second} yükledi · {time}'**
  String menuCardByTwo(String first, String second, String time);

  /// No description provided for @menuBackToToday.
  ///
  /// In tr, this message translates to:
  /// **'Bugün’e dön'**
  String get menuBackToToday;

  /// No description provided for @errorMenuReadLimit.
  ///
  /// In tr, this message translates to:
  /// **'Bugün çok sayıda menü okuttun. Yarın tekrar dene.'**
  String get errorMenuReadLimit;

  /// No description provided for @errorMenuItemsRequired.
  ///
  /// In tr, this message translates to:
  /// **'En az bir yemek ekle.'**
  String get errorMenuItemsRequired;

  /// No description provided for @errorTooManyImages.
  ///
  /// In tr, this message translates to:
  /// **'En fazla 4 görsel eklenebilir.'**
  String get errorTooManyImages;

  /// No description provided for @membersTitle.
  ///
  /// In tr, this message translates to:
  /// **'Üyeler'**
  String get membersTitle;

  /// No description provided for @membersShare.
  ///
  /// In tr, this message translates to:
  /// **'Paylaş'**
  String get membersShare;

  /// No description provided for @membersHeader.
  ///
  /// In tr, this message translates to:
  /// **'{count} ÜYE · {admins} YÖNETİCİ'**
  String membersHeader(int count, int admins);

  /// No description provided for @membersLimit.
  ///
  /// In tr, this message translates to:
  /// **'en fazla 50'**
  String get membersLimit;

  /// No description provided for @membersYou.
  ///
  /// In tr, this message translates to:
  /// **'{name} (sen)'**
  String membersYou(String name);

  /// No description provided for @membersJoined.
  ///
  /// In tr, this message translates to:
  /// **'{date} tarihinde katıldı'**
  String membersJoined(String date);

  /// No description provided for @membersRowAdmin.
  ///
  /// In tr, this message translates to:
  /// **'{name}, yönetici'**
  String membersRowAdmin(String name);

  /// No description provided for @membersSelfHint.
  ///
  /// In tr, this message translates to:
  /// **'Kendi rolünü burada değiştiremezsin; “Gruptan ayrıl”ı kullan.'**
  String get membersSelfHint;

  /// No description provided for @membersMakeAdmin.
  ///
  /// In tr, this message translates to:
  /// **'Yönetici yap'**
  String get membersMakeAdmin;

  /// No description provided for @membersDropAdmin.
  ///
  /// In tr, this message translates to:
  /// **'Yöneticilikten çıkar'**
  String get membersDropAdmin;

  /// No description provided for @membersRemove.
  ///
  /// In tr, this message translates to:
  /// **'Gruptan çıkar'**
  String get membersRemove;

  /// No description provided for @membersRemoveFoot.
  ///
  /// In tr, this message translates to:
  /// **'Çıkarılan kişi davet koduyla yeniden katılabilir. Tekrar katılmasını önlemek için kodu yenile.'**
  String get membersRemoveFoot;

  /// No description provided for @membersRemoveTitle.
  ///
  /// In tr, this message translates to:
  /// **'{name} gruptan çıkarılsın mı?'**
  String membersRemoveTitle(String name);

  /// No description provided for @membersRemoveBody.
  ///
  /// In tr, this message translates to:
  /// **'Bugünkü açık anketteki oyları silinir. Geçmiş günler olduğu gibi kalır.'**
  String get membersRemoveBody;

  /// No description provided for @membersRemoveConfirm.
  ///
  /// In tr, this message translates to:
  /// **'Çıkar'**
  String get membersRemoveConfirm;

  /// No description provided for @membersRemoved.
  ///
  /// In tr, this message translates to:
  /// **'{name} gruptan çıkarıldı.'**
  String membersRemoved(String name);

  /// No description provided for @membersNowAdmin.
  ///
  /// In tr, this message translates to:
  /// **'{name} artık yönetici.'**
  String membersNowAdmin(String name);

  /// No description provided for @membersNowMember.
  ///
  /// In tr, this message translates to:
  /// **'{name} artık üye.'**
  String membersNowMember(String name);

  /// No description provided for @membersRegen.
  ///
  /// In tr, this message translates to:
  /// **'Davet kodunu yenile'**
  String get membersRegen;

  /// No description provided for @membersRegenTitle.
  ///
  /// In tr, this message translates to:
  /// **'Davet kodu yenilensin mi?'**
  String get membersRegenTitle;

  /// No description provided for @membersRegenBody.
  ///
  /// In tr, this message translates to:
  /// **'Eski kod çalışmayı bırakır. Mevcut üyeler etkilenmez.'**
  String get membersRegenBody;

  /// No description provided for @membersRegenConfirm.
  ///
  /// In tr, this message translates to:
  /// **'Yenile'**
  String get membersRegenConfirm;

  /// No description provided for @membersRegenDone.
  ///
  /// In tr, this message translates to:
  /// **'Yeni davet kodu hazır.'**
  String get membersRegenDone;

  /// No description provided for @leaveHeirTitle.
  ///
  /// In tr, this message translates to:
  /// **'Ayrılmadan önce yönetici seç'**
  String get leaveHeirTitle;

  /// No description provided for @leaveHeirBody.
  ///
  /// In tr, this message translates to:
  /// **'Grubun tek yöneticisi sensin. Grubun devam edebilmesi için birini yönetici yap.'**
  String get leaveHeirBody;

  /// No description provided for @leaveHeirCta.
  ///
  /// In tr, this message translates to:
  /// **'{name} yönetici olsun ve ayrıl'**
  String leaveHeirCta(String name);

  /// No description provided for @leaveHeirPickFirst.
  ///
  /// In tr, this message translates to:
  /// **'Önce bir yönetici seç'**
  String get leaveHeirPickFirst;

  /// No description provided for @leaveOrDelete.
  ///
  /// In tr, this message translates to:
  /// **'Ya da grubu herkes için sil'**
  String get leaveOrDelete;

  /// No description provided for @deleteGroupTitle.
  ///
  /// In tr, this message translates to:
  /// **'{name} silinsin mi?'**
  String deleteGroupTitle(String name);

  /// No description provided for @deleteGroupMembers.
  ///
  /// In tr, this message translates to:
  /// **'{count} üye gruptan çıkarılır'**
  String deleteGroupMembers(int count);

  /// No description provided for @deleteGroupData.
  ///
  /// In tr, this message translates to:
  /// **'Mekânlar, anket geçmişi ve tüm menüler silinir'**
  String get deleteGroupData;

  /// No description provided for @deleteGroupIrreversible.
  ///
  /// In tr, this message translates to:
  /// **'Bu işlem geri alınamaz'**
  String get deleteGroupIrreversible;

  /// No description provided for @deleteGroupTypeName.
  ///
  /// In tr, this message translates to:
  /// **'Onaylamak için grubun adını yaz'**
  String get deleteGroupTypeName;

  /// No description provided for @deleteGroupConfirm.
  ///
  /// In tr, this message translates to:
  /// **'Grubu kalıcı olarak sil'**
  String get deleteGroupConfirm;

  /// No description provided for @groupDeleted.
  ///
  /// In tr, this message translates to:
  /// **'Grup silindi.'**
  String get groupDeleted;

  /// No description provided for @errorMemberNotFound.
  ///
  /// In tr, this message translates to:
  /// **'Bu kişi artık grupta değil.'**
  String get errorMemberNotFound;

  /// No description provided for @historyTitle.
  ///
  /// In tr, this message translates to:
  /// **'Geçmiş'**
  String get historyTitle;

  /// No description provided for @historyFilterAll.
  ///
  /// In tr, this message translates to:
  /// **'Tümü'**
  String get historyFilterAll;

  /// No description provided for @historyFilterMine.
  ///
  /// In tr, this message translates to:
  /// **'Süper beğenim kazandı'**
  String get historyFilterMine;

  /// No description provided for @historyThisWeek.
  ///
  /// In tr, this message translates to:
  /// **'BU HAFTA'**
  String get historyThisWeek;

  /// No description provided for @historyLastWeek.
  ///
  /// In tr, this message translates to:
  /// **'GEÇEN HAFTA · {range}'**
  String historyLastWeek(String range);

  /// No description provided for @historyNoDecisionTitle.
  ///
  /// In tr, this message translates to:
  /// **'Karar çıkmadı'**
  String get historyNoDecisionTitle;

  /// No description provided for @historyMetaOutside.
  ///
  /// In tr, this message translates to:
  /// **'Dışarı {out}–{caf}'**
  String historyMetaOutside(int out, int caf);

  /// No description provided for @historyMetaCafeteria.
  ///
  /// In tr, this message translates to:
  /// **'Yemekhane {caf}–{out}'**
  String historyMetaCafeteria(int caf, int out);

  /// No description provided for @historyMetaBadWeather.
  ///
  /// In tr, this message translates to:
  /// **'kötü hava'**
  String get historyMetaBadWeather;

  /// No description provided for @historyMetaForced.
  ///
  /// In tr, this message translates to:
  /// **'erken kapandı'**
  String get historyMetaForced;

  /// No description provided for @historyMetaTieLastVisit.
  ///
  /// In tr, this message translates to:
  /// **'eşitlik: en uzun süredir gidilmeyen'**
  String get historyMetaTieLastVisit;

  /// No description provided for @historyMetaTieRating.
  ///
  /// In tr, this message translates to:
  /// **'eşitlik: ortalama yıldız'**
  String get historyMetaTieRating;

  /// No description provided for @historyMetaTieSuper.
  ///
  /// In tr, this message translates to:
  /// **'eşitlik: süper beğeni'**
  String get historyMetaTieSuper;

  /// No description provided for @historyMetaTieRandom.
  ///
  /// In tr, this message translates to:
  /// **'eşitlik: kura'**
  String get historyMetaTieRandom;

  /// No description provided for @historyMetaFallback.
  ///
  /// In tr, this message translates to:
  /// **'Dışarı kazandı, yer yoktu → yemekhane'**
  String get historyMetaFallback;

  /// No description provided for @historyMetaNoVotes.
  ///
  /// In tr, this message translates to:
  /// **'Kimse oy vermedi'**
  String get historyMetaNoVotes;

  /// No description provided for @historyHolidayTitle.
  ///
  /// In tr, this message translates to:
  /// **'Resmî tatil'**
  String get historyHolidayTitle;

  /// No description provided for @historyClosedTitle.
  ///
  /// In tr, this message translates to:
  /// **'Ofis kapalı'**
  String get historyClosedTitle;

  /// No description provided for @historyMetaSkipped.
  ///
  /// In tr, this message translates to:
  /// **'Anket açılmadı'**
  String get historyMetaSkipped;

  /// No description provided for @historySkippedToast.
  ///
  /// In tr, this message translates to:
  /// **'Tatil günü: anket açılmadı.'**
  String get historySkippedToast;

  /// No description provided for @historyMySuperWon.
  ///
  /// In tr, this message translates to:
  /// **'Senin süper beğenin kazandı'**
  String get historyMySuperWon;

  /// No description provided for @historyNoMatch.
  ///
  /// In tr, this message translates to:
  /// **'Bu filtreye uyan gün yok.'**
  String get historyNoMatch;

  /// No description provided for @historyEmptyTitle.
  ///
  /// In tr, this message translates to:
  /// **'Henüz geçmiş yok'**
  String get historyEmptyTitle;

  /// No description provided for @historyEmptyBody.
  ///
  /// In tr, this message translates to:
  /// **'İlk anket kapandığında sonuç burada görünür.'**
  String get historyEmptyBody;

  /// No description provided for @historyLoadMore.
  ///
  /// In tr, this message translates to:
  /// **'Daha eski günler'**
  String get historyLoadMore;

  /// No description provided for @historyStep1Heading.
  ///
  /// In tr, this message translates to:
  /// **'1. ADIM · YEMEKHANE / DIŞARI'**
  String get historyStep1Heading;

  /// No description provided for @historyStep2Heading.
  ///
  /// In tr, this message translates to:
  /// **'2. ADIM · PUANLAR'**
  String get historyStep2Heading;

  /// No description provided for @historyNoStep2.
  ///
  /// In tr, this message translates to:
  /// **'Dışarı kazanmadığı için yer oyları sayılmadı.'**
  String get historyNoStep2;

  /// No description provided for @historyVetoNote.
  ///
  /// In tr, this message translates to:
  /// **'veto · {name}'**
  String historyVetoNote(String name);

  /// No description provided for @historyWeather.
  ///
  /// In tr, this message translates to:
  /// **'Öğle havası: {temp}°, {condition}'**
  String historyWeather(int temp, String condition);

  /// No description provided for @historyRatingTitle.
  ///
  /// In tr, this message translates to:
  /// **'Değerlendirme'**
  String get historyRatingTitle;

  /// No description provided for @historyRatingCount.
  ///
  /// In tr, this message translates to:
  /// **'{count} kişi değerlendirdi'**
  String historyRatingCount(int count);

  /// No description provided for @historyRatingNone.
  ///
  /// In tr, this message translates to:
  /// **'Henüz değerlendirme yok'**
  String get historyRatingNone;

  /// No description provided for @historyMenuLine.
  ///
  /// In tr, this message translates to:
  /// **'Yemekhane menüsü: {items}'**
  String historyMenuLine(String items);

  /// No description provided for @historyDetailError.
  ///
  /// In tr, this message translates to:
  /// **'Bu günün ayrıntıları yüklenemedi.'**
  String get historyDetailError;

  /// No description provided for @scheduleHeading.
  ///
  /// In tr, this message translates to:
  /// **'ANKET SAATLERİ'**
  String get scheduleHeading;

  /// No description provided for @scheduleChipOpen.
  ///
  /// In tr, this message translates to:
  /// **'Açık · {duration} kaldı'**
  String scheduleChipOpen(String duration);

  /// No description provided for @scheduleChipOpensIn.
  ///
  /// In tr, this message translates to:
  /// **'{duration} sonra açılıyor'**
  String scheduleChipOpensIn(String duration);

  /// No description provided for @scheduleChipOpening.
  ///
  /// In tr, this message translates to:
  /// **'Açılıyor…'**
  String get scheduleChipOpening;

  /// No description provided for @scheduleChipClosed.
  ///
  /// In tr, this message translates to:
  /// **'Kapandı'**
  String get scheduleChipClosed;

  /// No description provided for @scheduleOpensLabel.
  ///
  /// In tr, this message translates to:
  /// **'AÇILIŞ'**
  String get scheduleOpensLabel;

  /// No description provided for @scheduleOpenedLabel.
  ///
  /// In tr, this message translates to:
  /// **'AÇILDI'**
  String get scheduleOpenedLabel;

  /// No description provided for @scheduleClosesLabel.
  ///
  /// In tr, this message translates to:
  /// **'KAPANIŞ'**
  String get scheduleClosesLabel;

  /// No description provided for @scheduleClosedLabel.
  ///
  /// In tr, this message translates to:
  /// **'KAPANDI'**
  String get scheduleClosedLabel;

  /// No description provided for @scheduleProgressLabel.
  ///
  /// In tr, this message translates to:
  /// **'Anket saatleri: {open}–{close}'**
  String scheduleProgressLabel(String open, String close);

  /// No description provided for @scheduleLineBefore.
  ///
  /// In tr, this message translates to:
  /// **'Açılınca bildirim gelecek'**
  String get scheduleLineBefore;

  /// No description provided for @scheduleLineNotVoted.
  ///
  /// In tr, this message translates to:
  /// **'Henüz oy vermedin'**
  String get scheduleLineNotVoted;

  /// No description provided for @scheduleLineVoted.
  ///
  /// In tr, this message translates to:
  /// **'Oylarını kapanışa kadar değiştirebilirsin'**
  String get scheduleLineVoted;

  /// No description provided for @scheduleLineAbsent.
  ///
  /// In tr, this message translates to:
  /// **'Bugün katılmıyorsun; sonucu canlı izleyebilirsin'**
  String get scheduleLineAbsent;

  /// No description provided for @scheduleLineClosed.
  ///
  /// In tr, this message translates to:
  /// **'Bugünkü anket bitti'**
  String get scheduleLineClosed;

  /// No description provided for @scheduleNoPoll.
  ///
  /// In tr, this message translates to:
  /// **'Bugün anket yok.'**
  String get scheduleNoPoll;

  /// No description provided for @scheduleNoPollHoliday.
  ///
  /// In tr, this message translates to:
  /// **'Resmî tatil: {name}.'**
  String scheduleNoPollHoliday(String name);

  /// No description provided for @scheduleUpcomingHeading.
  ///
  /// In tr, this message translates to:
  /// **'SONRAKİ ANKETLER'**
  String get scheduleUpcomingHeading;

  /// No description provided for @scheduleTomorrow.
  ///
  /// In tr, this message translates to:
  /// **'Yarın'**
  String get scheduleTomorrow;

  /// No description provided for @scheduleFootnote.
  ///
  /// In tr, this message translates to:
  /// **'Resmî tatillerde anket açılmaz.'**
  String get scheduleFootnote;

  /// No description provided for @scheduleEdit.
  ///
  /// In tr, this message translates to:
  /// **'Saatleri düzenle'**
  String get scheduleEdit;

  /// No description provided for @ratingEyebrow.
  ///
  /// In tr, this message translates to:
  /// **'ÖĞLE YEMEĞİ NASILDI?'**
  String get ratingEyebrow;

  /// No description provided for @ratingQuestion.
  ///
  /// In tr, this message translates to:
  /// **'{place} nasıldı?'**
  String ratingQuestion(String place);

  /// No description provided for @ratingNotWent.
  ///
  /// In tr, this message translates to:
  /// **'Gitmedim'**
  String get ratingNotWent;

  /// No description provided for @ratingStar1.
  ///
  /// In tr, this message translates to:
  /// **'Kötü'**
  String get ratingStar1;

  /// No description provided for @ratingStar2.
  ///
  /// In tr, this message translates to:
  /// **'İdare eder'**
  String get ratingStar2;

  /// No description provided for @ratingStar3.
  ///
  /// In tr, this message translates to:
  /// **'İyi'**
  String get ratingStar3;

  /// No description provided for @ratingStar4.
  ///
  /// In tr, this message translates to:
  /// **'Çok iyi'**
  String get ratingStar4;

  /// No description provided for @ratingStar5.
  ///
  /// In tr, this message translates to:
  /// **'Harika'**
  String get ratingStar5;

  /// No description provided for @ratingStarButton.
  ///
  /// In tr, this message translates to:
  /// **'{count} yıldız, {label}'**
  String ratingStarButton(int count, String label);

  /// No description provided for @ratingLater.
  ///
  /// In tr, this message translates to:
  /// **'Sonra'**
  String get ratingLater;

  /// No description provided for @ratingSheetLabel.
  ///
  /// In tr, this message translates to:
  /// **'Öğle yemeğini değerlendir'**
  String get ratingSheetLabel;

  /// No description provided for @ratingSaved.
  ///
  /// In tr, this message translates to:
  /// **'{place} · kaydedildi'**
  String ratingSaved(String place);

  /// No description provided for @ratingReasonsTitle.
  ///
  /// In tr, this message translates to:
  /// **'Ne daha iyi olabilirdi?'**
  String get ratingReasonsTitle;

  /// No description provided for @ratingReasonsHint.
  ///
  /// In tr, this message translates to:
  /// **'İsteğe bağlı. Gruba isimsiz özet olarak görünür, kim ne dedi gösterilmez.'**
  String get ratingReasonsHint;

  /// No description provided for @ratingReasonSlow.
  ///
  /// In tr, this message translates to:
  /// **'Servis yavaştı'**
  String get ratingReasonSlow;

  /// No description provided for @ratingReasonTaste.
  ///
  /// In tr, this message translates to:
  /// **'Lezzetsizdi'**
  String get ratingReasonTaste;

  /// No description provided for @ratingReasonPortion.
  ///
  /// In tr, this message translates to:
  /// **'Porsiyon küçük'**
  String get ratingReasonPortion;

  /// No description provided for @ratingReasonPrice.
  ///
  /// In tr, this message translates to:
  /// **'Pahalı'**
  String get ratingReasonPrice;

  /// No description provided for @ratingReasonCrowded.
  ///
  /// In tr, this message translates to:
  /// **'Çok kalabalık'**
  String get ratingReasonCrowded;

  /// No description provided for @ratingReasonClean.
  ///
  /// In tr, this message translates to:
  /// **'Temiz değildi'**
  String get ratingReasonClean;

  /// No description provided for @ratingReasonParking.
  ///
  /// In tr, this message translates to:
  /// **'Otopark yetersiz'**
  String get ratingReasonParking;

  /// No description provided for @ratingNoteHint.
  ///
  /// In tr, this message translates to:
  /// **'Not ekle (isteğe bağlı)'**
  String get ratingNoteHint;

  /// No description provided for @ratingSend.
  ///
  /// In tr, this message translates to:
  /// **'Gönder'**
  String get ratingSend;

  /// No description provided for @ratingSkip.
  ///
  /// In tr, this message translates to:
  /// **'Geç'**
  String get ratingSkip;

  /// No description provided for @ratingDoneUpTitle.
  ///
  /// In tr, this message translates to:
  /// **'Teşekkürler!'**
  String get ratingDoneUpTitle;

  /// No description provided for @ratingDoneUpBody.
  ///
  /// In tr, this message translates to:
  /// **'Değerlendirmen, {place} mekânının sıralamasını ve eşitlik durumunda kazananı etkiler.'**
  String ratingDoneUpBody(String place);

  /// No description provided for @ratingDoneDownTitle.
  ///
  /// In tr, this message translates to:
  /// **'Not aldık'**
  String get ratingDoneDownTitle;

  /// No description provided for @ratingDoneDownBody.
  ///
  /// In tr, this message translates to:
  /// **'Bir süre bu yer günlük listeye daha seyrek girer. Fikrini her zaman değiştirebilirsin.'**
  String get ratingDoneDownBody;

  /// No description provided for @ratingDoneNotWentTitle.
  ///
  /// In tr, this message translates to:
  /// **'Anlaşıldı'**
  String get ratingDoneNotWentTitle;

  /// No description provided for @ratingDoneNotWentBody.
  ///
  /// In tr, this message translates to:
  /// **'Bugün gitmediğin için oyun sayılmaz. Bir sonraki ankette görüşürüz.'**
  String get ratingDoneNotWentBody;

  /// No description provided for @ratingGroupVotes.
  ///
  /// In tr, this message translates to:
  /// **'Grubun oyları · şimdiye kadar'**
  String get ratingGroupVotes;

  /// No description provided for @ratingVotedOf.
  ///
  /// In tr, this message translates to:
  /// **'{voted}/{going} kişi oy verdi'**
  String ratingVotedOf(int voted, int going);

  /// No description provided for @ratingAverageLabel.
  ///
  /// In tr, this message translates to:
  /// **'Ortalama {average} yıldız, {count} değerlendirme'**
  String ratingAverageLabel(String average, int count);

  /// No description provided for @ratingDistRow.
  ///
  /// In tr, this message translates to:
  /// **'{stars} yıldız: {count}'**
  String ratingDistRow(int stars, int count);

  /// No description provided for @ratingPlaceScore.
  ///
  /// In tr, this message translates to:
  /// **'{place} · tüm değerlendirmeler'**
  String ratingPlaceScore(String place);

  /// No description provided for @ratingOk.
  ///
  /// In tr, this message translates to:
  /// **'Tamam'**
  String get ratingOk;

  /// No description provided for @ratingChangeMine.
  ///
  /// In tr, this message translates to:
  /// **'Oyumu değiştir'**
  String get ratingChangeMine;

  /// No description provided for @ratingChange.
  ///
  /// In tr, this message translates to:
  /// **'Değiştir'**
  String get ratingChange;

  /// No description provided for @ratingCardMine.
  ///
  /// In tr, this message translates to:
  /// **'{place} için “{label}” dedin'**
  String ratingCardMine(String place, String label);

  /// No description provided for @ratingCardNotWent.
  ///
  /// In tr, this message translates to:
  /// **'Bugün gitmedin'**
  String get ratingCardNotWent;

  /// No description provided for @notifRating.
  ///
  /// In tr, this message translates to:
  /// **'Öğle sonrası değerlendirme'**
  String get notifRating;

  /// No description provided for @notifRatingHint.
  ///
  /// In tr, this message translates to:
  /// **'Dışarı çıkılan günlerde, öğleden sonra'**
  String get notifRatingHint;

  /// No description provided for @errorNotRateable.
  ///
  /// In tr, this message translates to:
  /// **'Bu gün değerlendirilemez.'**
  String get errorNotRateable;

  /// No description provided for @historyReasons.
  ///
  /// In tr, this message translates to:
  /// **'Nedenler: {reasons}'**
  String historyReasons(String reasons);

  /// No description provided for @profileSaved.
  ///
  /// In tr, this message translates to:
  /// **'Profilin güncellendi.'**
  String get profileSaved;

  /// No description provided for @editProfileTitle.
  ///
  /// In tr, this message translates to:
  /// **'Profili düzenle'**
  String get editProfileTitle;

  /// No description provided for @editProfileHint.
  ///
  /// In tr, this message translates to:
  /// **'Tüm gruplarında bu ad ve fotoğrafla görünürsün.'**
  String get editProfileHint;

  /// No description provided for @weatherSettingsIntro.
  ///
  /// In tr, this message translates to:
  /// **'Kötü hava günlerinde eşitlikte yemekhane kazanır ve listeye yalnızca yakın yerler girer. Öğle saatinin tahmini bu eşiklerden birini geçerse gün kötü hava sayılır.'**
  String get weatherSettingsIntro;

  /// No description provided for @weatherSettingsCold.
  ///
  /// In tr, this message translates to:
  /// **'Soğuk'**
  String get weatherSettingsCold;

  /// No description provided for @weatherSettingsColdHint.
  ///
  /// In tr, this message translates to:
  /// **'Hissedilen bunun altındaysa'**
  String get weatherSettingsColdHint;

  /// No description provided for @weatherSettingsHot.
  ///
  /// In tr, this message translates to:
  /// **'Sıcak'**
  String get weatherSettingsHot;

  /// No description provided for @weatherSettingsHotHint.
  ///
  /// In tr, this message translates to:
  /// **'Hissedilen bunun üstündeyse'**
  String get weatherSettingsHotHint;

  /// No description provided for @weatherSettingsRain.
  ///
  /// In tr, this message translates to:
  /// **'Yağış'**
  String get weatherSettingsRain;

  /// No description provided for @weatherSettingsRainHint.
  ///
  /// In tr, this message translates to:
  /// **'Saatte en az bu kadar yağarsa'**
  String get weatherSettingsRainHint;

  /// No description provided for @weatherSettingsRainValue.
  ///
  /// In tr, this message translates to:
  /// **'{mm} mm'**
  String weatherSettingsRainValue(String mm);

  /// No description provided for @weatherSettingsWalk.
  ///
  /// In tr, this message translates to:
  /// **'Yürüme sınırı'**
  String get weatherSettingsWalk;

  /// No description provided for @weatherSettingsWalkHint.
  ///
  /// In tr, this message translates to:
  /// **'Kötü havada en fazla'**
  String get weatherSettingsWalkHint;

  /// No description provided for @weatherSettingsWalkValue.
  ///
  /// In tr, this message translates to:
  /// **'{minutes} dk'**
  String weatherSettingsWalkValue(int minutes);

  /// No description provided for @weatherSettingsLower.
  ///
  /// In tr, this message translates to:
  /// **'{label} değerini azalt'**
  String weatherSettingsLower(String label);

  /// No description provided for @weatherSettingsRaise.
  ///
  /// In tr, this message translates to:
  /// **'{label} değerini artır'**
  String weatherSettingsRaise(String label);

  /// No description provided for @weatherSettingsFootnote.
  ///
  /// In tr, this message translates to:
  /// **'Kar her zaman kötü hava sayılır. Değişiklik bir sonraki hava kontrolünden itibaren geçerli olur.'**
  String get weatherSettingsFootnote;

  /// No description provided for @holidaysIntro.
  ///
  /// In tr, this message translates to:
  /// **'Resmî tatillerde anket otomatik açılmaz. Ofisin o gün açıksa anketi yine de açabilirsin. Ofisin kapalı olduğu başka günleri de ekleyebilirsin.'**
  String get holidaysIntro;

  /// No description provided for @holidaysUpcoming.
  ///
  /// In tr, this message translates to:
  /// **'YAKLAŞAN TATİLLER'**
  String get holidaysUpcoming;

  /// No description provided for @holidaysNone.
  ///
  /// In tr, this message translates to:
  /// **'Önümüzdeki 12 ayda iş günlerine denk gelen tatil yok.'**
  String get holidaysNone;

  /// No description provided for @holidaysMetaOpen.
  ///
  /// In tr, this message translates to:
  /// **'{dates} · anket açılacak'**
  String holidaysMetaOpen(String dates);

  /// No description provided for @holidaysMetaSkipped.
  ///
  /// In tr, this message translates to:
  /// **'{dates} · anket yok'**
  String holidaysMetaSkipped(String dates);

  /// No description provided for @holidaysMetaClosed.
  ///
  /// In tr, this message translates to:
  /// **'{dates} · grup için kapalı'**
  String holidaysMetaClosed(String dates);

  /// No description provided for @holidaysClosedDefault.
  ///
  /// In tr, this message translates to:
  /// **'Ofis kapalı'**
  String get holidaysClosedDefault;

  /// No description provided for @holidaysOpenPoll.
  ///
  /// In tr, this message translates to:
  /// **'{name} günü anketi aç'**
  String holidaysOpenPoll(String name);

  /// No description provided for @holidaysRemove.
  ///
  /// In tr, this message translates to:
  /// **'{name} gününü kaldır'**
  String holidaysRemove(String name);

  /// No description provided for @holidaysSwitchHint.
  ///
  /// In tr, this message translates to:
  /// **'Anahtar açıksa o gün anket her zamanki gibi açılır.'**
  String get holidaysSwitchHint;

  /// No description provided for @holidaysAddClosed.
  ///
  /// In tr, this message translates to:
  /// **'Ofisin kapalı olduğu gün ekle'**
  String get holidaysAddClosed;

  /// No description provided for @holidaysPickDate.
  ///
  /// In tr, this message translates to:
  /// **'Ofisin kapalı olduğu gün'**
  String get holidaysPickDate;

  /// No description provided for @holidaysNoteLabel.
  ///
  /// In tr, this message translates to:
  /// **'Neden kapalı?'**
  String get holidaysNoteLabel;

  /// No description provided for @holidaysNoteHint.
  ///
  /// In tr, this message translates to:
  /// **'ör. Ofis taşınması (isteğe bağlı)'**
  String get holidaysNoteHint;

  /// No description provided for @holidaysOpened.
  ///
  /// In tr, this message translates to:
  /// **'O gün anket açılacak.'**
  String get holidaysOpened;

  /// No description provided for @holidaysSkipped.
  ///
  /// In tr, this message translates to:
  /// **'O gün anket açılmayacak.'**
  String get holidaysSkipped;

  /// No description provided for @holidaysRemoved.
  ///
  /// In tr, this message translates to:
  /// **'Kaldırıldı. O gün anket açılır.'**
  String get holidaysRemoved;

  /// No description provided for @holidaysClosedAdded.
  ///
  /// In tr, this message translates to:
  /// **'Eklendi. O gün bu grup için anket açılmaz.'**
  String get holidaysClosedAdded;

  /// No description provided for @errorDateInPast.
  ///
  /// In tr, this message translates to:
  /// **'Geçmiş bir gün seçilemez.'**
  String get errorDateInPast;

  /// No description provided for @errorWeatherSettings.
  ///
  /// In tr, this message translates to:
  /// **'Bu değerler geçerli değil.'**
  String get errorWeatherSettings;

  /// No description provided for @placeStatDrive.
  ///
  /// In tr, this message translates to:
  /// **'araba'**
  String get placeStatDrive;

  /// No description provided for @placeFieldDrive.
  ///
  /// In tr, this message translates to:
  /// **'Araba süresi'**
  String get placeFieldDrive;

  /// No description provided for @placeDriveLess.
  ///
  /// In tr, this message translates to:
  /// **'Araba süresini bir dakika azalt'**
  String get placeDriveLess;

  /// No description provided for @placeDriveMore.
  ///
  /// In tr, this message translates to:
  /// **'Araba süresini bir dakika artır'**
  String get placeDriveMore;

  /// No description provided for @placeFieldTravelMode.
  ///
  /// In tr, this message translates to:
  /// **'Nasıl gidilir'**
  String get placeFieldTravelMode;

  /// No description provided for @placeTravelAuto.
  ///
  /// In tr, this message translates to:
  /// **'Otomatik'**
  String get placeTravelAuto;

  /// No description provided for @placeTravelWalk.
  ///
  /// In tr, this message translates to:
  /// **'Yürüyerek'**
  String get placeTravelWalk;

  /// No description provided for @placeTravelDrive.
  ///
  /// In tr, this message translates to:
  /// **'Arabayla'**
  String get placeTravelDrive;

  /// No description provided for @placeTravelAutoHint.
  ///
  /// In tr, this message translates to:
  /// **'Yürüme sınırından uzaksa arabayla gidilir.'**
  String get placeTravelAutoHint;

  /// No description provided for @placeTravelWalkHint.
  ///
  /// In tr, this message translates to:
  /// **'Uzak olsa da hep yürünür (ör. park yeri yoksa).'**
  String get placeTravelWalkHint;

  /// No description provided for @placeTravelDriveHint.
  ///
  /// In tr, this message translates to:
  /// **'Yakın olsa da hep arabayla gidilir.'**
  String get placeTravelDriveHint;

  /// No description provided for @placeFactDrive.
  ///
  /// In tr, this message translates to:
  /// **'araba'**
  String get placeFactDrive;

  /// No description provided for @travelByCar.
  ///
  /// In tr, this message translates to:
  /// **'Arabayla'**
  String get travelByCar;

  /// No description provided for @travelDriveMinutes.
  ///
  /// In tr, this message translates to:
  /// **'{minutes} dk araba'**
  String travelDriveMinutes(int minutes);

  /// No description provided for @settingsTravelRow.
  ///
  /// In tr, this message translates to:
  /// **'Ulaşım'**
  String get settingsTravelRow;

  /// No description provided for @settingsTravelValue.
  ///
  /// In tr, this message translates to:
  /// **'{walk} dk yürüyüş · {drive} dk araba'**
  String settingsTravelValue(int walk, int drive);

  /// No description provided for @travelSettingsIntro.
  ///
  /// In tr, this message translates to:
  /// **'Yürüme sınırına kadar olan yerlere yürünür, daha uzaklara arabayla gidilir. Bir mekânın düzenleme ekranından hep yürüyerek ya da hep arabayla gidilecek şekilde sabitlenebilir.'**
  String get travelSettingsIntro;

  /// No description provided for @travelSettingsWalk.
  ///
  /// In tr, this message translates to:
  /// **'Yürüme sınırı'**
  String get travelSettingsWalk;

  /// No description provided for @travelSettingsWalkHint.
  ///
  /// In tr, this message translates to:
  /// **'Daha uzağa arabayla'**
  String get travelSettingsWalkHint;

  /// No description provided for @travelSettingsDrive.
  ///
  /// In tr, this message translates to:
  /// **'Araba sınırı'**
  String get travelSettingsDrive;

  /// No description provided for @travelSettingsDriveHint.
  ///
  /// In tr, this message translates to:
  /// **'Listeye girmek için en fazla'**
  String get travelSettingsDriveHint;

  /// No description provided for @travelSettingsFootnote.
  ///
  /// In tr, this message translates to:
  /// **'Araba sınırını aşan yerler listeye kendiliğinden girmez ama önerilebilir. Kötü havada yalnızca yürünen yerler kısıtlanır (Kötü hava eşiği); arabayla gidilenler listede kalır.'**
  String get travelSettingsFootnote;

  /// No description provided for @errorTravelSettings.
  ///
  /// In tr, this message translates to:
  /// **'Bu değerler geçerli değil.'**
  String get errorTravelSettings;

  /// Screen-reader label for the pull-to-refresh indicator while the list reloads.
  ///
  /// In tr, this message translates to:
  /// **'Yenileniyor'**
  String get refreshing;

  /// Bold start of the offline bar at the bottom of the home screen (F-103).
  ///
  /// In tr, this message translates to:
  /// **'Çevrimdışı ·'**
  String get offlineLabel;

  /// Rest of the offline bar: how many changes wait to be sent, or that the last known state is shown.
  ///
  /// In tr, this message translates to:
  /// **'{count, plural, =0{Son bilinen durum gösteriliyor} other{{count} değişiklik bağlanınca gönderilecek}}'**
  String offlinePending(int count);

  /// Label of the marker on a vote or approval made offline that hasn't reached the server yet.
  ///
  /// In tr, this message translates to:
  /// **'Senkronize edilmedi'**
  String get notSynced;

  /// Header time pill while offline: when today's state was last fetched.
  ///
  /// In tr, this message translates to:
  /// **'· son güncelleme {time}'**
  String pillLastSync(String time);

  /// Toast when an action that can't be queued offline (super-like, veto, proposal, absence) is tried offline.
  ///
  /// In tr, this message translates to:
  /// **'Çevrimdışısın. Bunun için bağlantı gerekiyor.'**
  String get offlineNeedsConnection;

  /// No description provided for @deleteAccount.
  ///
  /// In tr, this message translates to:
  /// **'Hesabı sil'**
  String get deleteAccount;

  /// Subtitle under 'Delete account' in the profile sheet.
  ///
  /// In tr, this message translates to:
  /// **'Profilin ve oyların silinir'**
  String get deleteAccountHint;

  /// No description provided for @deleteAccountHandOverTitle.
  ///
  /// In tr, this message translates to:
  /// **'Önce yöneticiliği devret'**
  String get deleteAccountHandOverTitle;

  /// No description provided for @deleteAccountHandOverBody.
  ///
  /// In tr, this message translates to:
  /// **'Bu grupların tek yöneticisi sensin. Hesabını silmeden önce her biri için yeni bir yönetici seç ya da grubu sil.'**
  String get deleteAccountHandOverBody;

  /// No description provided for @deleteAccountTitle.
  ///
  /// In tr, this message translates to:
  /// **'Hesabın silinsin mi?'**
  String get deleteAccountTitle;

  /// No description provided for @deleteAccountPersonal.
  ///
  /// In tr, this message translates to:
  /// **'Profilin, fotoğrafın, oyların ve değerlendirmelerin silinir'**
  String get deleteAccountPersonal;

  /// No description provided for @deleteAccountShared.
  ///
  /// In tr, this message translates to:
  /// **'Tüm gruplarından ayrılırsın; grupların geçmişi, eklediğin mekânlar ve menüler kalır'**
  String get deleteAccountShared;

  /// Comma-separated names of the groups deleted with the account.
  ///
  /// In tr, this message translates to:
  /// **'Yalnız olduğun gruplar da silinir: {names}'**
  String deleteAccountSoloGroups(String names);

  /// The word the user types to confirm account deletion.
  ///
  /// In tr, this message translates to:
  /// **'SİL'**
  String get deleteAccountWord;

  /// No description provided for @deleteAccountTypeWord.
  ///
  /// In tr, this message translates to:
  /// **'Onaylamak için {word} yaz'**
  String deleteAccountTypeWord(String word);

  /// No description provided for @deleteAccountConfirm.
  ///
  /// In tr, this message translates to:
  /// **'Hesabımı kalıcı olarak sil'**
  String get deleteAccountConfirm;

  /// No description provided for @errorAccountLastAdmin.
  ///
  /// In tr, this message translates to:
  /// **'Hesabını silmeden önce tek yöneticisi olduğun gruplara yeni bir yönetici seç.'**
  String get errorAccountLastAdmin;

  /// Link to the privacy policy web page, on the sign-in screen and in the profile sheet.
  ///
  /// In tr, this message translates to:
  /// **'Gizlilik politikası'**
  String get privacyPolicy;

  /// Link to the support web page, next to the privacy policy link.
  ///
  /// In tr, this message translates to:
  /// **'Destek'**
  String get support;

  /// Row in the profile sheet that opens the feedback form (test builds).
  ///
  /// In tr, this message translates to:
  /// **'Geri bildirim gönder'**
  String get feedbackRow;

  /// No description provided for @feedbackRowHint.
  ///
  /// In tr, this message translates to:
  /// **'Hata, öneri veya aklına takılan bir şey'**
  String get feedbackRowHint;

  /// No description provided for @feedbackTitle.
  ///
  /// In tr, this message translates to:
  /// **'Geri bildirim'**
  String get feedbackTitle;

  /// No description provided for @feedbackIntro.
  ///
  /// In tr, this message translates to:
  /// **'Lunchly’nin test sürümündesin. Takıldığın, garip bulduğun ya da daha iyi olabilecek her şeyi yaz. Küçük şeyler de işe yarar.'**
  String get feedbackIntro;

  /// No description provided for @feedbackKindHeading.
  ///
  /// In tr, this message translates to:
  /// **'NE HAKKINDA?'**
  String get feedbackKindHeading;

  /// No description provided for @feedbackKindBug.
  ///
  /// In tr, this message translates to:
  /// **'Hata'**
  String get feedbackKindBug;

  /// No description provided for @feedbackKindIdea.
  ///
  /// In tr, this message translates to:
  /// **'Öneri'**
  String get feedbackKindIdea;

  /// No description provided for @feedbackKindOther.
  ///
  /// In tr, this message translates to:
  /// **'Diğer'**
  String get feedbackKindOther;

  /// No description provided for @feedbackMessageHeading.
  ///
  /// In tr, this message translates to:
  /// **'ANLAT'**
  String get feedbackMessageHeading;

  /// No description provided for @feedbackHintBug.
  ///
  /// In tr, this message translates to:
  /// **'Ne yaptın, ne bekliyordun, ne oldu?'**
  String get feedbackHintBug;

  /// No description provided for @feedbackHintIdea.
  ///
  /// In tr, this message translates to:
  /// **'Neyi, nasıl isterdin?'**
  String get feedbackHintIdea;

  /// No description provided for @feedbackHintOther.
  ///
  /// In tr, this message translates to:
  /// **'Aklındakini yaz.'**
  String get feedbackHintOther;

  /// No description provided for @feedbackScreenshotHeading.
  ///
  /// In tr, this message translates to:
  /// **'EKRAN GÖRÜNTÜSÜ · İSTEĞE BAĞLI'**
  String get feedbackScreenshotHeading;

  /// No description provided for @feedbackCapturePrevious.
  ///
  /// In tr, this message translates to:
  /// **'Önceki ekranı al'**
  String get feedbackCapturePrevious;

  /// No description provided for @feedbackPickGallery.
  ///
  /// In tr, this message translates to:
  /// **'Galeriden seç'**
  String get feedbackPickGallery;

  /// No description provided for @feedbackShotPrevious.
  ///
  /// In tr, this message translates to:
  /// **'Önceki ekran'**
  String get feedbackShotPrevious;

  /// No description provided for @feedbackShotGallery.
  ///
  /// In tr, this message translates to:
  /// **'Galeriden'**
  String get feedbackShotGallery;

  /// Under the attached screenshot on the feedback form: how many marks were drawn on it.
  ///
  /// In tr, this message translates to:
  /// **'{count, plural, =0{İşaret yok} other{{count} işaret eklendi}}'**
  String feedbackMarks(int count);

  /// No description provided for @feedbackEditMarks.
  ///
  /// In tr, this message translates to:
  /// **'İşaretlemeyi düzenle'**
  String get feedbackEditMarks;

  /// No description provided for @feedbackRemoveShot.
  ///
  /// In tr, this message translates to:
  /// **'Ekran görüntüsünü kaldır'**
  String get feedbackRemoveShot;

  /// No description provided for @feedbackSentWith.
  ///
  /// In tr, this message translates to:
  /// **'Seninle birlikte gönderilenler'**
  String get feedbackSentWith;

  /// No description provided for @feedbackInfoName.
  ///
  /// In tr, this message translates to:
  /// **'Ad'**
  String get feedbackInfoName;

  /// No description provided for @feedbackInfoGroup.
  ///
  /// In tr, this message translates to:
  /// **'Grup'**
  String get feedbackInfoGroup;

  /// No description provided for @feedbackInfoVersion.
  ///
  /// In tr, this message translates to:
  /// **'Sürüm'**
  String get feedbackInfoVersion;

  /// No description provided for @feedbackInfoDevice.
  ///
  /// In tr, this message translates to:
  /// **'Cihaz'**
  String get feedbackInfoDevice;

  /// No description provided for @feedbackSend.
  ///
  /// In tr, this message translates to:
  /// **'Gönder'**
  String get feedbackSend;

  /// No description provided for @feedbackNeedText.
  ///
  /// In tr, this message translates to:
  /// **'Önce birkaç kelime yaz.'**
  String get feedbackNeedText;

  /// No description provided for @feedbackOffline.
  ///
  /// In tr, this message translates to:
  /// **'Gönderilemedi. İnternet bağlantını kontrol edip tekrar dene. Yazdıkların silinmedi.'**
  String get feedbackOffline;

  /// No description provided for @feedbackThanksTitle.
  ///
  /// In tr, this message translates to:
  /// **'Teşekkürler!'**
  String get feedbackThanksTitle;

  /// No description provided for @feedbackThanksBody.
  ///
  /// In tr, this message translates to:
  /// **'Geri bildirimin geliştiriciye ulaştı. Her biri tek tek okunuyor.'**
  String get feedbackThanksBody;

  /// No description provided for @feedbackBackToToday.
  ///
  /// In tr, this message translates to:
  /// **'Bugün’e dön'**
  String get feedbackBackToToday;

  /// No description provided for @feedbackAnother.
  ///
  /// In tr, this message translates to:
  /// **'Bir tane daha yaz'**
  String get feedbackAnother;

  /// No description provided for @feedbackDiscardTitle.
  ///
  /// In tr, this message translates to:
  /// **'Geri bildirimden vazgeçilsin mi?'**
  String get feedbackDiscardTitle;

  /// No description provided for @feedbackDiscardBody.
  ///
  /// In tr, this message translates to:
  /// **'Yazdıkların ve eklediğin görüntü silinir.'**
  String get feedbackDiscardBody;

  /// No description provided for @feedbackDiscard.
  ///
  /// In tr, this message translates to:
  /// **'Vazgeç'**
  String get feedbackDiscard;

  /// No description provided for @feedbackAnnotateTitle.
  ///
  /// In tr, this message translates to:
  /// **'Sorunu işaretle'**
  String get feedbackAnnotateTitle;

  /// No description provided for @feedbackAnnotateDone.
  ///
  /// In tr, this message translates to:
  /// **'Bitti'**
  String get feedbackAnnotateDone;

  /// No description provided for @feedbackUndoStroke.
  ///
  /// In tr, this message translates to:
  /// **'Son çizgiyi geri al'**
  String get feedbackUndoStroke;

  /// No description provided for @feedbackPenOrange.
  ///
  /// In tr, this message translates to:
  /// **'Turuncu kalem'**
  String get feedbackPenOrange;

  /// No description provided for @feedbackPenYellow.
  ///
  /// In tr, this message translates to:
  /// **'Sarı fosforlu kalem'**
  String get feedbackPenYellow;

  /// No description provided for @feedbackPenWhite.
  ///
  /// In tr, this message translates to:
  /// **'Beyaz kalem'**
  String get feedbackPenWhite;

  /// No description provided for @feedbackPenBlack.
  ///
  /// In tr, this message translates to:
  /// **'Siyah kalem'**
  String get feedbackPenBlack;

  /// No description provided for @errorFeedbackRateLimited.
  ///
  /// In tr, this message translates to:
  /// **'Bugün çok fazla geri bildirim gönderdin. Yarın tekrar dene.'**
  String get errorFeedbackRateLimited;

  /// No description provided for @peopleOpenHint.
  ///
  /// In tr, this message translates to:
  /// **'Kimlerin oy verdiğini gör'**
  String get peopleOpenHint;

  /// No description provided for @peopleEyebrow.
  ///
  /// In tr, this message translates to:
  /// **'BUGÜN'**
  String get peopleEyebrow;

  /// No description provided for @peopleTitle.
  ///
  /// In tr, this message translates to:
  /// **'Kimler var?'**
  String get peopleTitle;

  /// No description provided for @peopleSummary.
  ///
  /// In tr, this message translates to:
  /// **'{voted} oy verdi · {waiting} bekleniyor · {away} katılmıyor'**
  String peopleSummary(int voted, int waiting, int away);

  /// No description provided for @peopleVotedHeading.
  ///
  /// In tr, this message translates to:
  /// **'OY VERDİ · {count}'**
  String peopleVotedHeading(int count);

  /// No description provided for @peopleWaitingHeading.
  ///
  /// In tr, this message translates to:
  /// **'HENÜZ OY VERMEDİ · {count}'**
  String peopleWaitingHeading(int count);

  /// No description provided for @peopleAwayHeading.
  ///
  /// In tr, this message translates to:
  /// **'BUGÜN KATILMIYOR · {count}'**
  String peopleAwayHeading(int count);

  /// No description provided for @peopleWaiting.
  ///
  /// In tr, this message translates to:
  /// **'Bekleniyor'**
  String get peopleWaiting;

  /// No description provided for @peopleYouWaiting.
  ///
  /// In tr, this message translates to:
  /// **'Oy vermedin'**
  String get peopleYouWaiting;

  /// No description provided for @peopleFootOpen.
  ///
  /// In tr, this message translates to:
  /// **'Oylar grupta herkese açık. Anket kapanana kadar değişebilir.'**
  String get peopleFootOpen;

  /// No description provided for @peopleFootClosed.
  ///
  /// In tr, this message translates to:
  /// **'Anket kapandı; bunlar son oylar.'**
  String get peopleFootClosed;

  /// No description provided for @nudgeButton.
  ///
  /// In tr, this message translates to:
  /// **'Bekleyenleri dürt'**
  String get nudgeButton;

  /// No description provided for @nudgeHintOpen.
  ///
  /// In tr, this message translates to:
  /// **'{count} kişiye senin adınla bildirim gider. Her ankette bir kez.'**
  String nudgeHintOpen(int count);

  /// No description provided for @nudgeHintLater.
  ///
  /// In tr, this message translates to:
  /// **'Anketin son {minutes} dakikasında açılır · {time}. Her ankette bir kez.'**
  String nudgeHintLater(int minutes, String time);

  /// No description provided for @nudgeNotYet.
  ///
  /// In tr, this message translates to:
  /// **'Dürtme anketin son {minutes} dakikasında açılır.'**
  String nudgeNotYet(int minutes);

  /// No description provided for @nudgeSent.
  ///
  /// In tr, this message translates to:
  /// **'{count} kişiye bildirim gitti.'**
  String nudgeSent(int count);

  /// No description provided for @nudgedByMe.
  ///
  /// In tr, this message translates to:
  /// **'Bekleyenleri sen dürttün · {time}'**
  String nudgedByMe(String time);

  /// No description provided for @nudgedBy.
  ///
  /// In tr, this message translates to:
  /// **'{name} bekleyenleri dürttü · {time}'**
  String nudgedBy(String name, String time);

  /// No description provided for @tourSkip.
  ///
  /// In tr, this message translates to:
  /// **'Geç'**
  String get tourSkip;

  /// No description provided for @tourLater.
  ///
  /// In tr, this message translates to:
  /// **'Sonra'**
  String get tourLater;

  /// No description provided for @tourMoreNews.
  ///
  /// In tr, this message translates to:
  /// **'Diğer yenilikler'**
  String get tourMoreNews;

  /// No description provided for @tourPage.
  ///
  /// In tr, this message translates to:
  /// **'Sayfa {page} / {total}'**
  String tourPage(int page, int total);

  /// No description provided for @tourArtCarSeats.
  ///
  /// In tr, this message translates to:
  /// **'Üstten araba: şoför ve iki yolcu yerinde, iki koltuk boş'**
  String get tourArtCarSeats;

  /// No description provided for @tourArtCarProfile.
  ///
  /// In tr, this message translates to:
  /// **'Profilde araba: 5 koltuk seçili'**
  String get tourArtCarProfile;

  /// No description provided for @tourArtDriver.
  ///
  /// In tr, this message translates to:
  /// **'ŞOFÖR'**
  String get tourArtDriver;

  /// No description provided for @tourArtDriverSince.
  ///
  /// In tr, this message translates to:
  /// **'9 gündür almadı'**
  String get tourArtDriverSince;

  /// No description provided for @tourArtFreeSeats.
  ///
  /// In tr, this message translates to:
  /// **'BOŞ KOLTUK'**
  String get tourArtFreeSeats;

  /// No description provided for @tourArtTapToSit.
  ///
  /// In tr, this message translates to:
  /// **'Dokun, otur'**
  String get tourArtTapToSit;

  /// No description provided for @tourArtProfile.
  ///
  /// In tr, this message translates to:
  /// **'Profil'**
  String get tourArtProfile;

  /// No description provided for @tourArtCar.
  ///
  /// In tr, this message translates to:
  /// **'Araba'**
  String get tourArtCar;

  /// No description provided for @tourArtNoCar.
  ///
  /// In tr, this message translates to:
  /// **'Yok'**
  String get tourArtNoCar;

  /// No description provided for @tourArtSeatsHint.
  ///
  /// In tr, this message translates to:
  /// **'Sürücü dahil koltuk sayısı · tüm gruplarında geçerli'**
  String get tourArtSeatsHint;

  /// No description provided for @carsOffTipTitle.
  ///
  /// In tr, this message translates to:
  /// **'Arabayla gidiyorsunuz'**
  String get carsOffTipTitle;

  /// No description provided for @carsOffTipBody.
  ///
  /// In tr, this message translates to:
  /// **'Kimin araba alacağını Lunchly sırayla seçebilir, herkes koltuğunu seçer.'**
  String get carsOffTipBody;

  /// No description provided for @carsOffTipOpen.
  ///
  /// In tr, this message translates to:
  /// **'Ulaşım’da aç'**
  String get carsOffTipOpen;

  /// No description provided for @carsOffTipDismiss.
  ///
  /// In tr, this message translates to:
  /// **'Bir daha gösterme'**
  String get carsOffTipDismiss;

  /// No description provided for @placesImportSection.
  ///
  /// In tr, this message translates to:
  /// **'DİĞER GRUPLARINDAN'**
  String get placesImportSection;

  /// No description provided for @placesImportMissing.
  ///
  /// In tr, this message translates to:
  /// **'{count, plural, =0{hepsi bu listede} other{{count} tanesi bu listede yok}}'**
  String placesImportMissing(int count);

  /// No description provided for @placesImportPick.
  ///
  /// In tr, this message translates to:
  /// **'Seç'**
  String get placesImportPick;

  /// No description provided for @placesImportPickLabel.
  ///
  /// In tr, this message translates to:
  /// **'{group} grubundan mekân seç'**
  String placesImportPickLabel(String group);

  /// No description provided for @placesImportTitle.
  ///
  /// In tr, this message translates to:
  /// **'Diğer gruptan ekle'**
  String get placesImportTitle;

  /// No description provided for @placesImportSubtitle.
  ///
  /// In tr, this message translates to:
  /// **'{group} listesine'**
  String placesImportSubtitle(String group);

  /// No description provided for @placesImportSourcesLabel.
  ///
  /// In tr, this message translates to:
  /// **'Kaynak grup'**
  String get placesImportSourcesLabel;

  /// No description provided for @placesImportSameOfficeTitle.
  ///
  /// In tr, this message translates to:
  /// **'Ofisler aynı yerde'**
  String get placesImportSameOfficeTitle;

  /// No description provided for @placesImportSameOfficeBody.
  ///
  /// In tr, this message translates to:
  /// **'Yürüme ve araç süreleri olduğu gibi gelir.'**
  String get placesImportSameOfficeBody;

  /// No description provided for @placesImportFarOfficeTitle.
  ///
  /// In tr, this message translates to:
  /// **'Bu grubun ofisi {distance} uzakta'**
  String placesImportFarOfficeTitle(String distance);

  /// No description provided for @placesImportOtherOfficeTitle.
  ///
  /// In tr, this message translates to:
  /// **'Süreler yeniden hesaplanacak'**
  String get placesImportOtherOfficeTitle;

  /// No description provided for @placesImportFarOfficeBody.
  ///
  /// In tr, this message translates to:
  /// **'Yürüme ve araç süreleri bu grubun ofisine göre yeniden hesaplanır.'**
  String get placesImportFarOfficeBody;

  /// No description provided for @placesImportSelected.
  ///
  /// In tr, this message translates to:
  /// **'{selected} / {total} seçili'**
  String placesImportSelected(int selected, int total);

  /// No description provided for @placesImportSelectAll.
  ///
  /// In tr, this message translates to:
  /// **'Tümünü seç'**
  String get placesImportSelectAll;

  /// No description provided for @placesImportSelectNone.
  ///
  /// In tr, this message translates to:
  /// **'Hiçbirini seçme'**
  String get placesImportSelectNone;

  /// No description provided for @placesImportInList.
  ///
  /// In tr, this message translates to:
  /// **'Listede'**
  String get placesImportInList;

  /// No description provided for @placesImportManual.
  ///
  /// In tr, this message translates to:
  /// **'elle eklendi'**
  String get placesImportManual;

  /// No description provided for @placesImportFootnote.
  ///
  /// In tr, this message translates to:
  /// **'Notlar, puanlar ve gidiş geçmişi aktarılmaz. Arşivdeki mekânlar listelenmez.'**
  String get placesImportFootnote;

  /// No description provided for @placesImportCta.
  ///
  /// In tr, this message translates to:
  /// **'{count, plural, =1{1 mekânı ekle} other{{count} mekânı ekle}}'**
  String placesImportCta(int count);

  /// No description provided for @placesImportChooseCta.
  ///
  /// In tr, this message translates to:
  /// **'Mekân seç'**
  String get placesImportChooseCta;

  /// No description provided for @placesImportChooseFirst.
  ///
  /// In tr, this message translates to:
  /// **'Önce en az bir mekân seç.'**
  String get placesImportChooseFirst;

  /// No description provided for @placesImportAdded.
  ///
  /// In tr, this message translates to:
  /// **'{count, plural, =1{1 mekân eklendi.} other{{count} mekân eklendi.}}'**
  String placesImportAdded(int count);

  /// No description provided for @placesImportSkipped.
  ///
  /// In tr, this message translates to:
  /// **'{count, plural, =1{1 tanesi zaten listedeydi.} other{{count} tanesi zaten listedeydi.}}'**
  String placesImportSkipped(int count);

  /// No description provided for @placesImportNothingNew.
  ///
  /// In tr, this message translates to:
  /// **'Seçtiğin mekânlar zaten listede.'**
  String get placesImportNothingNew;

  /// No description provided for @placesAddChoiceSearch.
  ///
  /// In tr, this message translates to:
  /// **'Google’da ara'**
  String get placesAddChoiceSearch;

  /// No description provided for @placesAddChoiceSearchBody.
  ///
  /// In tr, this message translates to:
  /// **'Ofisine yakın yeni bir yer bul'**
  String get placesAddChoiceSearchBody;

  /// No description provided for @placesAddChoiceImport.
  ///
  /// In tr, this message translates to:
  /// **'Diğer gruplarından al'**
  String get placesAddChoiceImport;

  /// No description provided for @placesAddChoiceImportBody.
  ///
  /// In tr, this message translates to:
  /// **'Üyesi olduğun gruplardaki mekânları bu listeye kopyala'**
  String get placesAddChoiceImportBody;

  /// No description provided for @placeBadgeNew.
  ///
  /// In tr, this message translates to:
  /// **'Yeni'**
  String get placeBadgeNew;

  /// No description provided for @placeTravelPending.
  ///
  /// In tr, this message translates to:
  /// **'Süre hesaplanıyor…'**
  String get placeTravelPending;

  /// No description provided for @errorInvalidImport.
  ///
  /// In tr, this message translates to:
  /// **'1 ile 100 arasında mekân seç.'**
  String get errorInvalidImport;

  /// No description provided for @errorPlaceNotFound.
  ///
  /// In tr, this message translates to:
  /// **'Seçtiğin mekânlardan biri artık yok ya da arşivlendi. Listeyi yenileyip tekrar dene.'**
  String get errorPlaceNotFound;

  /// No description provided for @sourceManual.
  ///
  /// In tr, this message translates to:
  /// **'Yönetici seçti'**
  String get sourceManual;

  /// No description provided for @sourcePickedBy.
  ///
  /// In tr, this message translates to:
  /// **'{name} seçti'**
  String sourcePickedBy(String name);

  /// No description provided for @errorInvalidPollTimes.
  ///
  /// In tr, this message translates to:
  /// **'Anket bugün açılıp gece yarısından önce kapanmalı ve en az 5 dakika sürmeli.'**
  String get errorInvalidPollTimes;

  /// No description provided for @errorInvalidPlacePicks.
  ///
  /// In tr, this message translates to:
  /// **'2 ile 20 arasında mekân seç.'**
  String get errorInvalidPlacePicks;

  /// No description provided for @errorPollExists.
  ///
  /// In tr, this message translates to:
  /// **'Bugün bu grupta zaten bir anket var.'**
  String get errorPollExists;

  /// No description provided for @errorPollNotOpenYet.
  ///
  /// In tr, this message translates to:
  /// **'Anket henüz açılmadı.'**
  String get errorPollNotOpenYet;

  /// No description provided for @errorPollAlreadyOpen.
  ///
  /// In tr, this message translates to:
  /// **'Anket açıldı; artık iptal edilemez.'**
  String get errorPollAlreadyOpen;

  /// No description provided for @errorNudgeNotYet.
  ///
  /// In tr, this message translates to:
  /// **'Dürtme anketin son dakikalarında açılır.'**
  String get errorNudgeNotYet;

  /// No description provided for @errorNudgeAlreadySent.
  ///
  /// In tr, this message translates to:
  /// **'Bu ankette bekleyenler zaten dürtüldü.'**
  String get errorNudgeAlreadySent;

  /// No description provided for @errorNobodyWaiting.
  ///
  /// In tr, this message translates to:
  /// **'Oy bekleyen kimse kalmadı.'**
  String get errorNobodyWaiting;

  /// No description provided for @manualPollsEyebrow.
  ///
  /// In tr, this message translates to:
  /// **'Bu grupta anketler elle açılır'**
  String get manualPollsEyebrow;

  /// No description provided for @noPollOpenedTitle.
  ///
  /// In tr, this message translates to:
  /// **'Bugün anket açılmadı'**
  String get noPollOpenedTitle;

  /// No description provided for @manualNoPollAdminBody.
  ///
  /// In tr, this message translates to:
  /// **'Bugün buluşuyorsanız anketi sen aç: menüyü ekle, mekânları seç, süreyi belirle.'**
  String get manualNoPollAdminBody;

  /// No description provided for @manualNoPollMemberBody.
  ///
  /// In tr, this message translates to:
  /// **'Bugün buluşulacaksa yöneticiler anketi açar. Açılınca bildirim gelecek.'**
  String get manualNoPollMemberBody;

  /// No description provided for @noPollAdminHint.
  ///
  /// In tr, this message translates to:
  /// **'Bugün buluşuyorsanız anketi elle açabilirsin.'**
  String get noPollAdminHint;

  /// No description provided for @openPollCta.
  ///
  /// In tr, this message translates to:
  /// **'Anket aç'**
  String get openPollCta;

  /// No description provided for @scheduledEyebrow.
  ///
  /// In tr, this message translates to:
  /// **'Anket açılıyor · {name} planladı'**
  String scheduledEyebrow(String name);

  /// No description provided for @scheduledBody.
  ///
  /// In tr, this message translates to:
  /// **'Açılınca herkese bildirim gelecek. Kapanış saati {time}.'**
  String scheduledBody(String time);

  /// No description provided for @scheduledPlaces.
  ///
  /// In tr, this message translates to:
  /// **'Mekânlar'**
  String get scheduledPlaces;

  /// No description provided for @scheduledMenu.
  ///
  /// In tr, this message translates to:
  /// **'Menü'**
  String get scheduledMenu;

  /// No description provided for @scheduledMenuAdded.
  ///
  /// In tr, this message translates to:
  /// **'Eklendi'**
  String get scheduledMenuAdded;

  /// No description provided for @scheduledMenuMissing.
  ///
  /// In tr, this message translates to:
  /// **'Eklenmedi'**
  String get scheduledMenuMissing;

  /// No description provided for @scheduledCancel.
  ///
  /// In tr, this message translates to:
  /// **'Anketi iptal et'**
  String get scheduledCancel;

  /// No description provided for @scheduledCancelTitle.
  ///
  /// In tr, this message translates to:
  /// **'Anket iptal edilsin mi?'**
  String get scheduledCancelTitle;

  /// No description provided for @scheduledCancelBody.
  ///
  /// In tr, this message translates to:
  /// **'Planlanan anket silinir ve kimseye bildirim gitmez. Bugün yeniden açabilirsin.'**
  String get scheduledCancelBody;

  /// No description provided for @scheduledCancelConfirm.
  ///
  /// In tr, this message translates to:
  /// **'İptal et'**
  String get scheduledCancelConfirm;

  /// No description provided for @scheduledCancelledToast.
  ///
  /// In tr, this message translates to:
  /// **'Anket iptal edildi.'**
  String get scheduledCancelledToast;

  /// No description provided for @pollOpenedToast.
  ///
  /// In tr, this message translates to:
  /// **'Anket açıldı. Herkese bildirim gidiyor.'**
  String get pollOpenedToast;

  /// No description provided for @pollScheduledToast.
  ///
  /// In tr, this message translates to:
  /// **'Anket planlandı. Saat {time} olunca herkese bildirim gidecek.'**
  String pollScheduledToast(String time);

  /// No description provided for @offDayHolidayTitle.
  ///
  /// In tr, this message translates to:
  /// **'Bugün resmî tatil'**
  String get offDayHolidayTitle;

  /// No description provided for @offDayHolidayBody.
  ///
  /// In tr, this message translates to:
  /// **'{name} günü anket otomatik açılmaz. Ofis açıksa yine de anket açabilirsin.'**
  String offDayHolidayBody(String name);

  /// No description provided for @offDayNotPollDayTitle.
  ///
  /// In tr, this message translates to:
  /// **'Bugün anket günü değil'**
  String get offDayNotPollDayTitle;

  /// No description provided for @offDayNotPollDayBody.
  ///
  /// In tr, this message translates to:
  /// **'{group} grubunun anketi bugün otomatik açılmaz. Bugün buluşuyorsanız yine de anket açabilirsin.'**
  String offDayNotPollDayBody(String group);

  /// No description provided for @offDayGo.
  ///
  /// In tr, this message translates to:
  /// **'Yine de anket aç'**
  String get offDayGo;

  /// No description provided for @openPollTitle.
  ///
  /// In tr, this message translates to:
  /// **'Anket aç'**
  String get openPollTitle;

  /// No description provided for @openPollProgress.
  ///
  /// In tr, this message translates to:
  /// **'Adım {step}/{total}'**
  String openPollProgress(int step, int total);

  /// No description provided for @openPollStepMenu.
  ///
  /// In tr, this message translates to:
  /// **'Menü'**
  String get openPollStepMenu;

  /// No description provided for @openPollStepPlaces.
  ///
  /// In tr, this message translates to:
  /// **'Mekânlar'**
  String get openPollStepPlaces;

  /// No description provided for @openPollStepTime.
  ///
  /// In tr, this message translates to:
  /// **'Saat'**
  String get openPollStepTime;

  /// No description provided for @openPollMenuTitle.
  ///
  /// In tr, this message translates to:
  /// **'Yemekhane menüsü'**
  String get openPollMenuTitle;

  /// No description provided for @openPollMenuBody.
  ///
  /// In tr, this message translates to:
  /// **'İlk adımda herkes yemekhane mi dışarı mı diye oy verir. Menüyü görmek kararı kolaylaştırır.'**
  String get openPollMenuBody;

  /// No description provided for @openPollAddMenu.
  ///
  /// In tr, this message translates to:
  /// **'Menüyü ekle'**
  String get openPollAddMenu;

  /// No description provided for @openPollAddMenuHint.
  ///
  /// In tr, this message translates to:
  /// **'Instagram hikâyesinin ekran görüntüsünden okunur ya da elle yazılır'**
  String get openPollAddMenuHint;

  /// No description provided for @openPollMenuAdded.
  ///
  /// In tr, this message translates to:
  /// **'Bugünün menüsü eklendi'**
  String get openPollMenuAdded;

  /// No description provided for @openPollMenuChange.
  ///
  /// In tr, this message translates to:
  /// **'Değiştir'**
  String get openPollMenuChange;

  /// No description provided for @openPollMenuLater.
  ///
  /// In tr, this message translates to:
  /// **'Menüyü sonra da ekleyebilirsin; anket açıkken Bugün ekranından eklenir.'**
  String get openPollMenuLater;

  /// No description provided for @openPollSkipMenu.
  ///
  /// In tr, this message translates to:
  /// **'Menüsüz devam et'**
  String get openPollSkipMenu;

  /// No description provided for @openPollPlacesTitle.
  ///
  /// In tr, this message translates to:
  /// **'Hangi mekânlar oylansın?'**
  String get openPollPlacesTitle;

  /// No description provided for @openPollPlacesBody.
  ///
  /// In tr, this message translates to:
  /// **'Dışarı çıkılırsa ikinci adımda bu listeden seçilecek.'**
  String get openPollPlacesBody;

  /// No description provided for @openPollModeApp.
  ///
  /// In tr, this message translates to:
  /// **'Uygulama seçsin'**
  String get openPollModeApp;

  /// No description provided for @openPollModePick.
  ///
  /// In tr, this message translates to:
  /// **'Ben seçeyim'**
  String get openPollModePick;

  /// No description provided for @openPollAppPicksTitle.
  ///
  /// In tr, this message translates to:
  /// **'Her günkü gibi bir liste hazırlanır'**
  String get openPollAppPicksTitle;

  /// No description provided for @openPollSlotFavourites.
  ///
  /// In tr, this message translates to:
  /// **'Favoriler'**
  String get openPollSlotFavourites;

  /// No description provided for @openPollSlotFavouritesBody.
  ///
  /// In tr, this message translates to:
  /// **'En çok yıldız alanlar'**
  String get openPollSlotFavouritesBody;

  /// No description provided for @openPollSlotRotation.
  ///
  /// In tr, this message translates to:
  /// **'Uzun süredir gidilmeyenler'**
  String get openPollSlotRotation;

  /// No description provided for @openPollSlotRotationBody.
  ///
  /// In tr, this message translates to:
  /// **'Bir süredir uğranmayan yerler'**
  String get openPollSlotRotationBody;

  /// No description provided for @openPollSlotDiscovery.
  ///
  /// In tr, this message translates to:
  /// **'Keşif'**
  String get openPollSlotDiscovery;

  /// No description provided for @openPollSlotDiscoveryBody.
  ///
  /// In tr, this message translates to:
  /// **'Henüz hiç gidilmemiş bir yer'**
  String get openPollSlotDiscoveryBody;

  /// No description provided for @openPollAppPicksNote.
  ///
  /// In tr, this message translates to:
  /// **'Hava kötüyse uzak yürüme mesafesindekiler çıkarılır. Üyeler yine günde bir yer önerebilir.'**
  String get openPollAppPicksNote;

  /// No description provided for @openPollPickedCount.
  ///
  /// In tr, this message translates to:
  /// **'{count, plural, =0{Mekân seçilmedi} other{{count} mekân seçili}}'**
  String openPollPickedCount(int count);

  /// No description provided for @openPollPickMin.
  ///
  /// In tr, this message translates to:
  /// **'en az {count}'**
  String openPollPickMin(int count);

  /// No description provided for @openPollPickAtLeast.
  ///
  /// In tr, this message translates to:
  /// **'En az 2 mekân seç.'**
  String get openPollPickAtLeast;

  /// No description provided for @openPollPickAtMost.
  ///
  /// In tr, this message translates to:
  /// **'En fazla {count} mekân seçebilirsin.'**
  String openPollPickAtMost(int count);

  /// No description provided for @openPollNotEnoughPlaces.
  ///
  /// In tr, this message translates to:
  /// **'Listede en az 2 mekân olmalı. Önce Mekânlar\'dan ekle ya da uygulama seçsin.'**
  String get openPollNotEnoughPlaces;

  /// No description provided for @openPollPickNote.
  ///
  /// In tr, this message translates to:
  /// **'Seçtiğin yerler kötü havada da listede kalır. Üyeler yine günde bir yer önerebilir.'**
  String get openPollPickNote;

  /// No description provided for @openPollTimesTitle.
  ///
  /// In tr, this message translates to:
  /// **'Ne zaman açılsın?'**
  String get openPollTimesTitle;

  /// No description provided for @openPollTimesBody.
  ///
  /// In tr, this message translates to:
  /// **'Anket bitiş saatinde kendiliğinden kapanır.'**
  String get openPollTimesBody;

  /// No description provided for @openPollStart.
  ///
  /// In tr, this message translates to:
  /// **'Başlangıç'**
  String get openPollStart;

  /// No description provided for @openPollStartNow.
  ///
  /// In tr, this message translates to:
  /// **'Şimdi · {time}'**
  String openPollStartNow(String time);

  /// No description provided for @openPollStartLater.
  ///
  /// In tr, this message translates to:
  /// **'Saat seç'**
  String get openPollStartLater;

  /// No description provided for @openPollToday.
  ///
  /// In tr, this message translates to:
  /// **'Bugün'**
  String get openPollToday;

  /// No description provided for @openPollStartEarlier.
  ///
  /// In tr, this message translates to:
  /// **'Başlangıcı 5 dakika erkene al'**
  String get openPollStartEarlier;

  /// No description provided for @openPollStartLaterBy5.
  ///
  /// In tr, this message translates to:
  /// **'Başlangıcı 5 dakika ileri al'**
  String get openPollStartLaterBy5;

  /// No description provided for @openPollStartTooEarly.
  ///
  /// In tr, this message translates to:
  /// **'Başlangıç en erken 5 dakika sonra olabilir.'**
  String get openPollStartTooEarly;

  /// No description provided for @openPollEnd.
  ///
  /// In tr, this message translates to:
  /// **'Bitiş'**
  String get openPollEnd;

  /// No description provided for @openPollStaysOpen.
  ///
  /// In tr, this message translates to:
  /// **'{duration} açık kalır'**
  String openPollStaysOpen(String duration);

  /// No description provided for @openPollEndEarlier.
  ///
  /// In tr, this message translates to:
  /// **'Bitişi 5 dakika erkene al'**
  String get openPollEndEarlier;

  /// No description provided for @openPollEndLater.
  ///
  /// In tr, this message translates to:
  /// **'Bitişi 5 dakika ileri al'**
  String get openPollEndLater;

  /// No description provided for @openPollMinLength.
  ///
  /// In tr, this message translates to:
  /// **'Anket en az 5 dakika açık kalmalı.'**
  String get openPollMinLength;

  /// No description provided for @openPollCloseBeforeMidnight.
  ///
  /// In tr, this message translates to:
  /// **'Anket gece yarısından önce kapanmalı.'**
  String get openPollCloseBeforeMidnight;

  /// No description provided for @openPollQuickLength.
  ///
  /// In tr, this message translates to:
  /// **'Hızlı süre'**
  String get openPollQuickLength;

  /// No description provided for @openPollPlusMinutes.
  ///
  /// In tr, this message translates to:
  /// **'+{minutes} dk'**
  String openPollPlusMinutes(int minutes);

  /// No description provided for @openPollSummaryMenu.
  ///
  /// In tr, this message translates to:
  /// **'{count, plural, =0{Eklendi} other{Eklendi · {count} yemek}}'**
  String openPollSummaryMenu(int count);

  /// No description provided for @openPollSummaryApp.
  ///
  /// In tr, this message translates to:
  /// **'Uygulama seçecek'**
  String get openPollSummaryApp;

  /// No description provided for @openPollSummaryPicked.
  ///
  /// In tr, this message translates to:
  /// **'{count} mekân seçildi'**
  String openPollSummaryPicked(int count);

  /// No description provided for @openPollSummaryVoting.
  ///
  /// In tr, this message translates to:
  /// **'Oylama'**
  String get openPollSummaryVoting;

  /// No description provided for @openPollNowNote.
  ///
  /// In tr, this message translates to:
  /// **'Anket hemen açılır ve herkese bildirim gider.'**
  String get openPollNowNote;

  /// No description provided for @openPollLaterNote.
  ///
  /// In tr, this message translates to:
  /// **'Başlangıç saatinde herkese bildirim gider, sana da. O saate kadar oy verilemez.'**
  String get openPollLaterNote;

  /// No description provided for @openPollNowCta.
  ///
  /// In tr, this message translates to:
  /// **'Anketi şimdi aç'**
  String get openPollNowCta;

  /// No description provided for @openPollScheduleCta.
  ///
  /// In tr, this message translates to:
  /// **'Anketi planla · {time}'**
  String openPollScheduleCta(String time);

  /// No description provided for @autoPollsLabel.
  ///
  /// In tr, this message translates to:
  /// **'Her gün otomatik aç'**
  String get autoPollsLabel;

  /// No description provided for @autoPollsOnHint.
  ///
  /// In tr, this message translates to:
  /// **'Anket iş günlerinde saatinde kendiliğinden açılır.'**
  String get autoPollsOnHint;

  /// No description provided for @autoPollsOffHint.
  ///
  /// In tr, this message translates to:
  /// **'Kapalı: anketi yöneticiler gerektiğinde açar.'**
  String get autoPollsOffHint;

  /// No description provided for @manualPollsCreateNote.
  ///
  /// In tr, this message translates to:
  /// **'Anket saatleri ve günleri sorulmaz. Buluştuğunuz günlerde yöneticiler Bugün ekranından anketi açar; saatini o an seçerler.'**
  String get manualPollsCreateNote;

  /// No description provided for @settingsPollTimesManual.
  ///
  /// In tr, this message translates to:
  /// **'Elle açılır'**
  String get settingsPollTimesManual;

  /// Release notes sheet and screen title; also the profile-sheet row.
  ///
  /// In tr, this message translates to:
  /// **'Yenilikler'**
  String get whatsNewTitle;

  /// Release notes sheet subtitle for one build.
  ///
  /// In tr, this message translates to:
  /// **'Sürüm {version} ({build}) ile gelenler'**
  String whatsNewSubtitleOne(String version, String build);

  /// Release notes sheet subtitle when several builds were skipped.
  ///
  /// In tr, this message translates to:
  /// **'Son açtığından beri {count} güncelleme geldi'**
  String whatsNewSubtitleMany(int count);

  /// No description provided for @whatsNewOk.
  ///
  /// In tr, this message translates to:
  /// **'Tamam'**
  String get whatsNewOk;

  /// No description provided for @whatsNewSeeAll.
  ///
  /// In tr, this message translates to:
  /// **'Tüm yenilikleri gör'**
  String get whatsNewSeeAll;

  /// Pill on the installed build in the release notes history.
  ///
  /// In tr, this message translates to:
  /// **'Yüklü'**
  String get whatsNewInstalled;

  /// No description provided for @whatsNewRowHint.
  ///
  /// In tr, this message translates to:
  /// **'Son güncellemelerle gelenler'**
  String get whatsNewRowHint;

  /// No description provided for @updateRequiredTitle.
  ///
  /// In tr, this message translates to:
  /// **'Güncelleme gerekli'**
  String get updateRequiredTitle;

  /// No description provided for @updateRequiredBody.
  ///
  /// In tr, this message translates to:
  /// **'Bu Lunchly sürümü artık desteklenmiyor. Oy vermeye devam etmek için uygulamayı güncelle.'**
  String get updateRequiredBody;

  /// No description provided for @updateInstalledLabel.
  ///
  /// In tr, this message translates to:
  /// **'Yüklü sürüm'**
  String get updateInstalledLabel;

  /// No description provided for @updateRequiredLabel.
  ///
  /// In tr, this message translates to:
  /// **'Gereken'**
  String get updateRequiredLabel;

  /// Minimum build number on the update-required screen.
  ///
  /// In tr, this message translates to:
  /// **'Derleme {build} veya üstü'**
  String updateRequiredValue(int build);

  /// No description provided for @updateButton.
  ///
  /// In tr, this message translates to:
  /// **'Güncelle'**
  String get updateButton;

  /// No description provided for @updateReopenHint.
  ///
  /// In tr, this message translates to:
  /// **'Güncelledikten sonra Lunchly\'yi yeniden aç.'**
  String get updateReopenHint;

  /// No description provided for @updateOpenFailed.
  ///
  /// In tr, this message translates to:
  /// **'Güncelleme sayfası açılamadı. TestFlight ya da Google Play\'den güncelle.'**
  String get updateOpenFailed;

  /// No description provided for @updateBannerTitle.
  ///
  /// In tr, this message translates to:
  /// **'Yeni sürüm hazır'**
  String get updateBannerTitle;

  /// No description provided for @updateBannerBody.
  ///
  /// In tr, this message translates to:
  /// **'Lunchly\'nin yeni sürümü indirilebilir.'**
  String get updateBannerBody;

  /// No description provided for @updateBannerDismiss.
  ///
  /// In tr, this message translates to:
  /// **'Kapat'**
  String get updateBannerDismiss;

  /// No description provided for @carsHeading.
  ///
  /// In tr, this message translates to:
  /// **'ARABALAR'**
  String get carsHeading;

  /// No description provided for @carsHint.
  ///
  /// In tr, this message translates to:
  /// **'Boş bir koltuğa dokun. Seçmezsen şoför “Yola çıkıyoruz” deyince boş bir koltuğa yerleşirsin.'**
  String get carsHint;

  /// No description provided for @carSeatDriver.
  ///
  /// In tr, this message translates to:
  /// **'Şoför'**
  String get carSeatDriver;

  /// No description provided for @carSeatAuto.
  ///
  /// In tr, this message translates to:
  /// **'OTO'**
  String get carSeatAuto;

  /// No description provided for @carSeatFront.
  ///
  /// In tr, this message translates to:
  /// **'Ön yolcu koltuğu'**
  String get carSeatFront;

  /// No description provided for @carsUnseated.
  ///
  /// In tr, this message translates to:
  /// **'Koltuk seçmedi: {names}'**
  String carsUnseated(String names);

  /// No description provided for @carsUnseatedNote.
  ///
  /// In tr, this message translates to:
  /// **'Şoför “Yola çıkıyoruz” deyince boş koltuklara yerleşirler.'**
  String get carsUnseatedNote;

  /// No description provided for @carNotGoing.
  ///
  /// In tr, this message translates to:
  /// **'Bugün gelmiyorum'**
  String get carNotGoing;

  /// No description provided for @carComingBack.
  ///
  /// In tr, this message translates to:
  /// **'Ben de geliyorum'**
  String get carComingBack;

  /// No description provided for @carNotGoingNote.
  ///
  /// In tr, this message translates to:
  /// **'Gelenler listesinden çıktın; koltuğun boşaldı.'**
  String get carNotGoingNote;

  /// No description provided for @carDepart.
  ///
  /// In tr, this message translates to:
  /// **'Yola çıkıyoruz'**
  String get carDepart;

  /// No description provided for @carDeparted.
  ///
  /// In tr, this message translates to:
  /// **'{name} “Yola çıkıyoruz” dedi · {time}'**
  String carDeparted(String name, String time);

  /// No description provided for @carDepartedYou.
  ///
  /// In tr, this message translates to:
  /// **'“Yola çıkıyoruz” dedin · {time}'**
  String carDepartedYou(String time);

  /// No description provided for @carDepartPlaced.
  ///
  /// In tr, this message translates to:
  /// **'{count, plural, =0{Herkesin koltuğu vardı.} other{{count} kişi boş koltuklara yerleştirildi.}}'**
  String carDepartPlaced(int count);

  /// No description provided for @driverBannerTitle.
  ///
  /// In tr, this message translates to:
  /// **'Bugün arabayı sen alıyorsun'**
  String get driverBannerTitle;

  /// No description provided for @driverReasonNever.
  ///
  /// In tr, this message translates to:
  /// **'Sıra sendeydi: daha önce hiç almamıştın.'**
  String get driverReasonNever;

  /// No description provided for @driverReasonDays.
  ///
  /// In tr, this message translates to:
  /// **'Sıra sendeydi: en son {days} gün önce aldın.'**
  String driverReasonDays(int days);

  /// No description provided for @driverReasonFewest.
  ///
  /// In tr, this message translates to:
  /// **'Sıra sendeydi: en az sen almışsın.'**
  String get driverReasonFewest;

  /// No description provided for @driverReasonRandom.
  ///
  /// In tr, this message translates to:
  /// **'Kurayla seçildin.'**
  String get driverReasonRandom;

  /// No description provided for @carReasonNever.
  ///
  /// In tr, this message translates to:
  /// **'Seçildi: hiç araba almamıştı'**
  String get carReasonNever;

  /// No description provided for @carReasonDays.
  ///
  /// In tr, this message translates to:
  /// **'Seçildi: en son {days} gün önce aldı'**
  String carReasonDays(int days);

  /// No description provided for @carReasonFewest.
  ///
  /// In tr, this message translates to:
  /// **'Seçildi: en az o almış'**
  String get carReasonFewest;

  /// No description provided for @carReasonRandom.
  ///
  /// In tr, this message translates to:
  /// **'Seçildi: kurayla'**
  String get carReasonRandom;

  /// No description provided for @driverDrop.
  ///
  /// In tr, this message translates to:
  /// **'Bugün alamam'**
  String get driverDrop;

  /// No description provided for @dropSheetTitle.
  ///
  /// In tr, this message translates to:
  /// **'Bugün arabayı alamıyor musun?'**
  String get dropSheetTitle;

  /// No description provided for @dropSheetConfirm.
  ///
  /// In tr, this message translates to:
  /// **'Evet, bugün alamam'**
  String get dropSheetConfirm;

  /// No description provided for @carFallbackTitle.
  ///
  /// In tr, this message translates to:
  /// **'Arabalar yetmedi'**
  String get carFallbackTitle;

  /// No description provided for @carFallbackBody.
  ///
  /// In tr, this message translates to:
  /// **'{place} kazandı ama {going} kişiye {seats} koltuk vardı. Kural gereği yemekhane seçildi.'**
  String carFallbackBody(String place, int going, int seats);

  /// No description provided for @carFallbackBodyShort.
  ///
  /// In tr, this message translates to:
  /// **'Gelenlere yetecek araba yoktu. Kural gereği yemekhane seçildi.'**
  String get carFallbackBodyShort;

  /// No description provided for @carWarnTitle.
  ///
  /// In tr, this message translates to:
  /// **'Koltuklar yetmiyor'**
  String get carWarnTitle;

  /// No description provided for @carWarnBody.
  ///
  /// In tr, this message translates to:
  /// **'{going} kişi uygun dedi, gelenlerin arabalarında {seats} koltuk var. Böyle kapanırsa yemekhane seçilir.'**
  String carWarnBody(int going, int seats);

  /// No description provided for @carWarnAdd.
  ///
  /// In tr, this message translates to:
  /// **'Arabamı ekle'**
  String get carWarnAdd;

  /// No description provided for @profileCar.
  ///
  /// In tr, this message translates to:
  /// **'Araba'**
  String get profileCar;

  /// No description provided for @profileCarNone.
  ///
  /// In tr, this message translates to:
  /// **'Arabam yok'**
  String get profileCarNone;

  /// No description provided for @profileCarSeats.
  ///
  /// In tr, this message translates to:
  /// **'{seats} koltuk'**
  String profileCarSeats(int seats);

  /// No description provided for @profileCarAwayToday.
  ///
  /// In tr, this message translates to:
  /// **'{seats} koltuk · bugün arabasız'**
  String profileCarAwayToday(int seats);

  /// No description provided for @carSheetTitle.
  ///
  /// In tr, this message translates to:
  /// **'Araba'**
  String get carSheetTitle;

  /// No description provided for @carHave.
  ///
  /// In tr, this message translates to:
  /// **'Arabam var'**
  String get carHave;

  /// No description provided for @carHaveBody.
  ///
  /// In tr, this message translates to:
  /// **'Tüm gruplarında geçerli. Arabayla gidilen günlerde şoförler bu bilgiyle seçilir.'**
  String get carHaveBody;

  /// No description provided for @carSeatsLabel.
  ///
  /// In tr, this message translates to:
  /// **'KOLTUK SAYISI · SÜRÜCÜ DAHİL'**
  String get carSeatsLabel;

  /// No description provided for @carNoCarToday.
  ///
  /// In tr, this message translates to:
  /// **'Bugün arabam yok'**
  String get carNoCarToday;

  /// No description provided for @carNoCarTodayBody.
  ///
  /// In tr, this message translates to:
  /// **'Sadece bugün için; yarın kendiliğinden kapanır. Bugün şoför seçildiysen sıradaki kişi seçilir.'**
  String get carNoCarTodayBody;

  /// No description provided for @carSave.
  ///
  /// In tr, this message translates to:
  /// **'Kaydet'**
  String get carSave;

  /// No description provided for @carSeatsSetting.
  ///
  /// In tr, this message translates to:
  /// **'Araba ve koltuk seçimi'**
  String get carSeatsSetting;

  /// No description provided for @carSeatsSettingBody.
  ///
  /// In tr, this message translates to:
  /// **'Arabayla gidilen günlerde şoförleri uygulama seçer, herkes sonuç ekranından koltuğunu seçer.'**
  String get carSeatsSettingBody;

  /// No description provided for @errorSeatTaken.
  ///
  /// In tr, this message translates to:
  /// **'Bu koltuk az önce doldu. Başka bir koltuk seç.'**
  String get errorSeatTaken;

  /// No description provided for @errorSeatNotFound.
  ///
  /// In tr, this message translates to:
  /// **'Bu koltuk artık yok; arabalar değişmiş olabilir.'**
  String get errorSeatNotFound;

  /// No description provided for @errorPollNotDrive.
  ///
  /// In tr, this message translates to:
  /// **'Bugün arabayla gidilmiyor.'**
  String get errorPollNotDrive;

  /// No description provided for @errorAlreadyDriving.
  ///
  /// In tr, this message translates to:
  /// **'Şoför sensin; koltuğun sabit.'**
  String get errorAlreadyDriving;

  /// No description provided for @errorNotDriving.
  ///
  /// In tr, this message translates to:
  /// **'Bunu sadece şoförler ve yöneticiler yapabilir.'**
  String get errorNotDriving;

  /// No description provided for @errorInvalidCarSeats.
  ///
  /// In tr, this message translates to:
  /// **'Koltuk sayısı 2, 4, 5 ya da 7 olmalı.'**
  String get errorInvalidCarSeats;

  /// No description provided for @resultDriveEyebrow.
  ///
  /// In tr, this message translates to:
  /// **'BUGÜN DIŞARIDAYIZ · ARABAYLA'**
  String get resultDriveEyebrow;

  /// No description provided for @carDriveMinutes.
  ///
  /// In tr, this message translates to:
  /// **'Arabayla {minutes} dk'**
  String carDriveMinutes(int minutes);

  /// No description provided for @carOf.
  ///
  /// In tr, this message translates to:
  /// **'{owner} arabası'**
  String carOf(String owner);

  /// No description provided for @carOfYou.
  ///
  /// In tr, this message translates to:
  /// **'Senin araban'**
  String get carOfYou;

  /// No description provided for @carsGoingLine.
  ///
  /// In tr, this message translates to:
  /// **'{going} kişi geliyor · {seats} koltuk'**
  String carsGoingLine(int going, int seats);

  /// No description provided for @carLegendFree.
  ///
  /// In tr, this message translates to:
  /// **'Boş · dokun, otur'**
  String get carLegendFree;

  /// No description provided for @carLegendMine.
  ///
  /// In tr, this message translates to:
  /// **'Senin koltuğun'**
  String get carLegendMine;

  /// No description provided for @carSeatMiddle.
  ///
  /// In tr, this message translates to:
  /// **'Orta koltuk'**
  String get carSeatMiddle;

  /// No description provided for @carSeatBack.
  ///
  /// In tr, this message translates to:
  /// **'Arka koltuk'**
  String get carSeatBack;

  /// No description provided for @carSeatDriverSeat.
  ///
  /// In tr, this message translates to:
  /// **'Şoför koltuğu'**
  String get carSeatDriverSeat;

  /// No description provided for @carSeatAria.
  ///
  /// In tr, this message translates to:
  /// **'{seat}, {who}'**
  String carSeatAria(String seat, String who);

  /// No description provided for @carSeatAriaFree.
  ///
  /// In tr, this message translates to:
  /// **'boş'**
  String get carSeatAriaFree;

  /// No description provided for @carSeatAriaMine.
  ///
  /// In tr, this message translates to:
  /// **'senin'**
  String get carSeatAriaMine;

  /// No description provided for @carDriverStatus.
  ///
  /// In tr, this message translates to:
  /// **'Arabanda {passengers} kişi var, {free} koltuk boş. Herkes hazır olunca “Yola çıkıyoruz” de.'**
  String carDriverStatus(int passengers, int free);

  /// No description provided for @carDriverFull.
  ///
  /// In tr, this message translates to:
  /// **'Araban dolu. Herkes hazır olunca “Yola çıkıyoruz” de.'**
  String get carDriverFull;

  /// No description provided for @carDepartedAuto.
  ///
  /// In tr, this message translates to:
  /// **'Koltuk seçmeyen {names} boş koltuklara yerleştirildi.'**
  String carDepartedAuto(String names);

  /// No description provided for @dropSheetSeats.
  ///
  /// In tr, this message translates to:
  /// **'{count, plural, =1{Arabandaki 1 kişinin koltuğu boşalır; yeniden seçmesi için bildirim gider.} other{Arabandaki {count} kişinin koltuğu boşalır; yeniden seçmeleri için bildirim gider.}}'**
  String dropSheetSeats(int count);

  /// No description provided for @dropSheetNext.
  ///
  /// In tr, this message translates to:
  /// **'Koltuklar yetmezse sıradaki kişi seçilir; araba alabilecek kimse yoksa bugün yemekhaneye dönülür.'**
  String get dropSheetNext;

  /// No description provided for @dropSheetStay.
  ///
  /// In tr, this message translates to:
  /// **'Sen gelmeye devam ediyorsun; istersen boş bir koltuğa geçebilirsin.'**
  String get dropSheetStay;

  /// No description provided for @awayByDefault.
  ///
  /// In tr, this message translates to:
  /// **'Genelde katılmıyorum'**
  String get awayByDefault;

  /// No description provided for @awayByDefaultHintOff.
  ///
  /// In tr, this message translates to:
  /// **'İzleyici ol: anket ve dürtme bildirimi gelmez, oy sayımına girmezsin'**
  String get awayByDefaultHintOff;

  /// No description provided for @awayByDefaultHintOn.
  ///
  /// In tr, this message translates to:
  /// **'Her gün katılmıyor sayılırsın. Oy verdiğin gün katılırsın. Sonuç bildirimi gelir.'**
  String get awayByDefaultHintOn;

  /// No description provided for @awayByDefaultOnToast.
  ///
  /// In tr, this message translates to:
  /// **'İzleyici oldun. Oy verdiğin gün katılmış sayılırsın.'**
  String get awayByDefaultOnToast;

  /// No description provided for @awayByDefaultOnVotedToast.
  ///
  /// In tr, this message translates to:
  /// **'İzleyici oldun. Bugün oy verdiğin için bugün katılıyorsun.'**
  String get awayByDefaultOnVotedToast;

  /// No description provided for @awayByDefaultOffToast.
  ///
  /// In tr, this message translates to:
  /// **'Artık her gün katılıyor sayılırsın.'**
  String get awayByDefaultOffToast;

  /// No description provided for @joiningToday.
  ///
  /// In tr, this message translates to:
  /// **'Bugün katılıyorum'**
  String get joiningToday;

  /// No description provided for @joiningTodayHint.
  ///
  /// In tr, this message translates to:
  /// **'Yarın yine izleyici olursun'**
  String get joiningTodayHint;

  /// No description provided for @watcherBannerTitle.
  ///
  /// In tr, this message translates to:
  /// **'Bu grupta izleyicisin'**
  String get watcherBannerTitle;

  /// No description provided for @watcherBannerBody.
  ///
  /// In tr, this message translates to:
  /// **'Her gün katılmıyor sayılırsın: oy sayımına girmezsin, hatırlatma ve dürtme gelmez. Oy verirsen bugün katılmış olursun.'**
  String get watcherBannerBody;

  /// No description provided for @watcherJoinedTitle.
  ///
  /// In tr, this message translates to:
  /// **'Bugün katılıyorsun'**
  String get watcherJoinedTitle;

  /// No description provided for @watcherJoinedBody.
  ///
  /// In tr, this message translates to:
  /// **'Yarın yine izleyici olursun.'**
  String get watcherJoinedBody;

  /// No description provided for @watcherJoinedToast.
  ///
  /// In tr, this message translates to:
  /// **'Bugün katılıyorsun. Yarın yine izleyici olursun.'**
  String get watcherJoinedToast;

  /// No description provided for @watchingYou.
  ///
  /// In tr, this message translates to:
  /// **'Sen izliyorsun'**
  String get watchingYou;

  /// No description provided for @watchingCount.
  ///
  /// In tr, this message translates to:
  /// **'{count} izliyor'**
  String watchingCount(int count);

  /// No description provided for @peopleWatchingHeading.
  ///
  /// In tr, this message translates to:
  /// **'İZLİYOR · {count}'**
  String peopleWatchingHeading(int count);

  /// No description provided for @peopleWatchingFoot.
  ///
  /// In tr, this message translates to:
  /// **'Genelde katılmıyorlar. Oy verirlerse o gün katılmış sayılırlar.'**
  String get peopleWatchingFoot;

  /// No description provided for @scheduleLineWatching.
  ///
  /// In tr, this message translates to:
  /// **'Bu grupta izleyicisin; oy verirsen bugün katılırsın'**
  String get scheduleLineWatching;

  /// No description provided for @tourArtWatcher.
  ///
  /// In tr, this message translates to:
  /// **'Grup sayfası: “Genelde katılmıyorum” açık'**
  String get tourArtWatcher;

  /// No description provided for @tourArtWatcherHint.
  ///
  /// In tr, this message translates to:
  /// **'Oy verdiğin gün katılırsın'**
  String get tourArtWatcherHint;

  /// No description provided for @tourArtWatcherChip.
  ///
  /// In tr, this message translates to:
  /// **'Sen izliyorsun · sonuç yine gelir'**
  String get tourArtWatcherChip;

  /// No description provided for @themesLabel.
  ///
  /// In tr, this message translates to:
  /// **'Temalı günler'**
  String get themesLabel;

  /// No description provided for @themesOnHint.
  ///
  /// In tr, this message translates to:
  /// **'Sivas Kongresi gibi özel günlerde listeden güne uygun bir yer de oylanır. Yoksa anket aynı kalır.'**
  String get themesOnHint;

  /// No description provided for @themesOffHint.
  ///
  /// In tr, this message translates to:
  /// **'Kapalı: özel günlerde ankete tema mekânı eklenmez.'**
  String get themesOffHint;

  /// No description provided for @themeCardBody.
  ///
  /// In tr, this message translates to:
  /// **'{place} bugün oylamada.'**
  String themeCardBody(String place);

  /// No description provided for @sourceTheme.
  ///
  /// In tr, this message translates to:
  /// **'Tema'**
  String get sourceTheme;

  /// No description provided for @sourceThemeNamed.
  ///
  /// In tr, this message translates to:
  /// **'Tema · {name}'**
  String sourceThemeNamed(String name);

  /// No description provided for @sourceThemeCuisine.
  ///
  /// In tr, this message translates to:
  /// **'Tema · {cuisine} mutfağı'**
  String sourceThemeCuisine(String cuisine);

  /// No description provided for @themeVegetarian.
  ///
  /// In tr, this message translates to:
  /// **'Vejetaryen'**
  String get themeVegetarian;

  /// No description provided for @placesFilterNoCuisine.
  ///
  /// In tr, this message translates to:
  /// **'Tema mutfağı yok'**
  String get placesFilterNoCuisine;

  /// No description provided for @placeFieldThemeCuisine.
  ///
  /// In tr, this message translates to:
  /// **'Tema mutfağı'**
  String get placeFieldThemeCuisine;

  /// No description provided for @themeCuisineAdd.
  ///
  /// In tr, this message translates to:
  /// **'Ekle'**
  String get themeCuisineAdd;

  /// No description provided for @themeCuisineAddLabel.
  ///
  /// In tr, this message translates to:
  /// **'Tema mutfağı ekle'**
  String get themeCuisineAddLabel;

  /// No description provided for @themeCuisineChange.
  ///
  /// In tr, this message translates to:
  /// **'Değiştir'**
  String get themeCuisineChange;

  /// No description provided for @themeCuisineChangeLabel.
  ///
  /// In tr, this message translates to:
  /// **'Tema mutfaklarını değiştir'**
  String get themeCuisineChangeLabel;

  /// No description provided for @themeCuisineRemove.
  ///
  /// In tr, this message translates to:
  /// **'{cuisine} mutfağını kaldır'**
  String themeCuisineRemove(String cuisine);

  /// No description provided for @themeCuisineSheetHint.
  ///
  /// In tr, this message translates to:
  /// **'Bu mekâna uyan en fazla {max} mutfak seç.'**
  String themeCuisineSheetHint(int max);

  /// No description provided for @themeCuisineSheetFull.
  ///
  /// In tr, this message translates to:
  /// **'{max} mutfak seçtin. Değiştirmek için birini kaldır.'**
  String themeCuisineSheetFull(int max);

  /// No description provided for @themeCuisineLimit.
  ///
  /// In tr, this message translates to:
  /// **'En fazla {max} mutfak seçebilirsin. Önce birini kaldır.'**
  String themeCuisineLimit(int max);

  /// No description provided for @themeCuisineSearch.
  ///
  /// In tr, this message translates to:
  /// **'Mutfak veya yemek (ör. mantı)'**
  String get themeCuisineSearch;

  /// No description provided for @themeCuisineGroupTurkiye.
  ///
  /// In tr, this message translates to:
  /// **'TÜRKİYE'**
  String get themeCuisineGroupTurkiye;

  /// No description provided for @themeCuisineGroupWorld.
  ///
  /// In tr, this message translates to:
  /// **'DÜNYA'**
  String get themeCuisineGroupWorld;

  /// No description provided for @themeCuisineGroupFood.
  ///
  /// In tr, this message translates to:
  /// **'YEMEK TÜRÜ'**
  String get themeCuisineGroupFood;

  /// No description provided for @themeCuisineNotFound.
  ///
  /// In tr, this message translates to:
  /// **'“{query}” bulunamadı'**
  String themeCuisineNotFound(String query);

  /// No description provided for @themeCuisineNotFoundHint.
  ///
  /// In tr, this message translates to:
  /// **'Bu mutfak için temalı gün yok. İstersen “Mutfak / kategori” alanına yazabilirsin.'**
  String get themeCuisineNotFoundHint;

  /// Tema mutfağı adları (F-45)
  ///
  /// In tr, this message translates to:
  /// **'{cuisine, select, adana{Adana} afyon{Afyon} ankara{Ankara} antep{Antep} bursa{Bursa} edirne{Edirne} erzurum{Erzurum} eskisehir{Eskişehir} hatay{Hatay} izmir{İzmir} karadeniz{Karadeniz} kars{Kars} kayseri{Kayseri} mersin{Mersin} sivas{Sivas} tekirdag{Tekirdağ} urfa{Urfa} van{Van} chinese{Çin} french{Fransız} georgian{Gürcü} indian{Hint} italian{İtalyan} japanese{Japon} korean{Kore} lebanese{Lübnan} mexican{Meksika} thai{Tay} fish{Balık} homeCooking{Ev yemekleri} burger{Hamburger} pizza{Pizza} other{}}'**
  String cuisineName(String cuisine);

  /// Aramanın bir mutfağı bulmasını sağlayan yemekler, virgülle
  ///
  /// In tr, this message translates to:
  /// **'{cuisine, select, ankara{aspava} bursa{iskender} edirne{tava ciğer} erzurum{cağ kebap, oltu} eskisehir{çibörek} hatay{antakya} izmir{kumru, boyoz} karadeniz{trabzon, rize} kayseri{mantı} mersin{tantuni} van{kahvaltı} italian{makarna} japanese{suşi} mexican{taco, burrito} fish{deniz ürünleri} homeCooking{esnaf lokantası} burger{burger} other{}}'**
  String cuisineDishes(String cuisine);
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
