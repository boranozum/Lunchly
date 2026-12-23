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
  String appVersion(String version, String build) {
    return 'Sürüm $version ($build)';
  }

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
  String get done => 'Tamam';

  @override
  String get leaveGroup => 'Gruptan ayrıl';

  @override
  String leaveGroupConfirm(String name) {
    return '“$name” grubundan ayrılmak istediğine emin misin? Tekrar katılmak için davet kodu gerekir.';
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
  String get codeAutofillHint =>
      'Telefonun, kodu e-postandan otomatik olarak önerebilir.';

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
      'Her iş günü 10:30’da grubunla oy ver, 11:45’te karar çıksın. Yemekhane mi, dışarı mı? Dışarıysa nereye?';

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

  @override
  String groupChoiceTitle(String name) {
    return 'Merhaba $name! Şimdi bir grup lazım.';
  }

  @override
  String get groupChoiceSubtitle =>
      'Her grubun kendi anketi, mekânları ve menüsü olur. En fazla 10 gruba katılabilirsin.';

  @override
  String get joinWithCode => 'Davet koduyla katıl';

  @override
  String get createNewGroup => 'Yeni grup oluştur';

  @override
  String get joinTitle => 'Davet kodunu gir';

  @override
  String get joinSubtitle =>
      'Kodu gruptaki herhangi birinden isteyebilirsin. Grup ayarlarında herkes görebilir.';

  @override
  String get inviteCodeFieldLabel => 'Davet kodu · 10 karakter';

  @override
  String get inviteCodeWrong =>
      'Davet kodu hatalı. Kod yenilenmiş olabilir; gruptan güncel kodu iste.';

  @override
  String get pasteFromClipboard => 'Panodan yapıştır';

  @override
  String get clipboardNoCode => 'Panoda davet kodu bulunamadı.';

  @override
  String get joinCta => 'Gruba katıl';

  @override
  String newGroupStep(int step, int total) {
    return 'Yeni grup · $step/$total';
  }

  @override
  String get scheduleTitle => 'Anket saatleri';

  @override
  String get scheduleSubtitle =>
      'Varsayılanlar çoğu ofise uyar. Hepsini sonra grup ayarlarından değiştirebilirsin.';

  @override
  String get workdaysLabel => 'İş günleri';

  @override
  String get pollOpenLabel => 'Anket açılışı';

  @override
  String get pollOpenHint => 'Herkese bildirim gider';

  @override
  String get menuReminderLabel => 'Menü hatırlatması';

  @override
  String get menuReminderHint => 'Menü yüklenmediyse';

  @override
  String get pollCloseLabel => 'Anket kapanışı';

  @override
  String get pollCloseHint => 'Sonuç bu saatte çıkar';

  @override
  String get scheduleNoWorkdays => 'En az bir iş günü seç.';

  @override
  String get errorInvalidSchedule =>
      'Saatler sırayla olmalı: açılış, menü hatırlatması, kapanış.';

  @override
  String get createGroupCta => 'Grubu oluştur';

  @override
  String get createNameTitle => 'Grubun adı ne?';

  @override
  String get createNameSubtitle =>
      'Üyeler bu adı görecek. Sonra değiştirebilirsin.';

  @override
  String get groupNameHint => 'ör. Kızılay Ofis Öğle';

  @override
  String get onboardingProgressGroup => 'Adım 3/3: Grup';

  @override
  String get permissionNotifications => 'Bildirimler';

  @override
  String get permissionNotificationsPurpose =>
      'Anket, menü ve karar bildirimlerini almak';

  @override
  String get groupReadyEyebrow => 'Grubun hazır';

  @override
  String groupReadyBody(String time) {
    return 'Şimdi ekibini davet et. Anketler iş günlerinde saat $time itibarıyla açılır.';
  }

  @override
  String get inviteCodeCaption => 'DAVET KODU';

  @override
  String get copyCode => 'Kodu kopyala';

  @override
  String get inviteCodeCopied => 'Davet kodu kopyalandı.';

  @override
  String get groupReadyAdminNote =>
      'Yöneticisi sensin. Kodu istediğin zaman grup ayarlarında bulabilirsin.';

  @override
  String get shareInviteCode => 'Davet kodunu paylaş';

  @override
  String get shareLater => 'Sonra paylaşırım';

  @override
  String shareInviteText(String group, String code) {
    return 'Lunchly’de “$group” öğle grubumuza katıl. Davet kodu: $code';
  }

  @override
  String get notifyTitle => 'Kararı kaçırma';

  @override
  String get notifyBody =>
      'Lunchly bildirimlerle çalışır. Günde birkaç tane gelir, her birini sonra ayrı ayrı kapatabilirsin.';

  @override
  String get notifySamplesLabel => 'Örnek bildirimler';

  @override
  String get notifySamplePollTitle => 'Anket açıldı';

  @override
  String get notifySamplePollBody =>
      'Yemekhane mi, dışarı mı? Son oy saati 11:45.';

  @override
  String get notifySampleMenuTitle => 'Menü henüz yok';

  @override
  String get notifySampleMenuBody => 'Bugünkü menüyü gören var mı?';

  @override
  String get notifySampleNudgeTitle => 'Oyunu bekliyoruz';

  @override
  String get notifySampleNudgeBody => 'Kapanışa 10 dakika kaldı.';

  @override
  String get notifySampleResultTitle => 'Bugün: Usta Dürüm';

  @override
  String get notifySampleResultBody => '6 dk yürüme · 5 kişi gidiyor';

  @override
  String get allowNotifications => 'Bildirimlere izin ver';

  @override
  String joinedGroup(String group) {
    return '$group grubuna katıldın.';
  }

  @override
  String get homeTitle => 'Bugün öğlen?';

  @override
  String get historyTooltip => 'Geçmiş ve istatistikler';

  @override
  String get profileTooltip => 'Profil';

  @override
  String switchGroupTo(String group) {
    return '$group: grup ayarları ve grup değiştirme';
  }

  @override
  String get pillOpens => 'açılış';

  @override
  String pillMinutesLeft(int minutes) {
    return '· $minutes dk';
  }

  @override
  String get pillClosed => 'kapandı';

  @override
  String get pillNoPoll => 'Anket yok';

  @override
  String get statusNoPoll => 'Bugün anket yok';

  @override
  String memberCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count üye',
      one: '1 üye',
    );
    return '$_temp0';
  }

  @override
  String placeCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count mekân',
      one: '1 mekân',
    );
    return '$_temp0';
  }

  @override
  String get joinWithCodeShort => 'Kodla katıl';

  @override
  String get groupPickerTitle => 'Grup seç';

  @override
  String groupSelectorLabel(String group, String meta) {
    return '$group, $meta. Grubu değiştir';
  }

  @override
  String get absentToday => 'Bugün katılmıyorum';

  @override
  String get absentTodayHint => 'Yalnızca bu grup için geçerli';

  @override
  String get absentMarked => 'Bugün katılmıyor olarak işaretlendin.';

  @override
  String get absentCleared => 'Tekrar katılıyorsun.';

  @override
  String get membersRow => 'Üyeler';

  @override
  String get placesRow => 'Mekânlar';

  @override
  String get groupSettings => 'Grup ayarları';

  @override
  String get groupSettingsHint => 'saatler, ofis, kurallar';

  @override
  String get forceClosePoll => 'Anketi şimdi kapat';

  @override
  String get forceClosePollHint => '“Çıkıyoruz!”';

  @override
  String get profileSectionHeading => 'PROFİLİN';

  @override
  String get edit => 'Düzenle';

  @override
  String get language => 'Dil';

  @override
  String get theme => 'Tema';

  @override
  String get themeSystem => 'Sistem';

  @override
  String get themeLight => 'Açık';

  @override
  String get themeDark => 'Koyu';

  @override
  String get signOutConfirmBody =>
      'Tekrar girmek için e-postana yeni bir kod göndereceğiz.';

  @override
  String get comingSoon => 'Bu bölüm yakında geliyor.';

  @override
  String get locationTitle => 'Ofis nerede?';

  @override
  String get locationSubtitle =>
      'Yürüme ve araba süreleri, hava durumu ve yakındaki mekânlar bu noktaya göre hesaplanır.';

  @override
  String get locationSearchHint => 'Adres veya bina ara';

  @override
  String get locationUseMine => 'Konumumu kullan';

  @override
  String get locationMapLabel => 'Harita: ofis konumu';

  @override
  String get locationPinned => 'Seçilen konum';

  @override
  String get locationDragHint => 'Pini sürükleyerek binanın girişine taşı';

  @override
  String get locationNoPin => 'Henüz konum seçilmedi';

  @override
  String get locationNoPinHint => 'Adres ara ya da haritaya dokunarak pin koy';

  @override
  String get locationConfirm => 'Konumu onayla';

  @override
  String get locationNoResults => 'Sonuç bulunamadı.';

  @override
  String get locationSearchFailed =>
      'Arama şu an çalışmıyor. Haritaya dokunarak pin koyabilirsin.';

  @override
  String get locationUnavailable =>
      'Konumun alınamadı. Adres arayabilir ya da haritaya dokunabilirsin.';

  @override
  String get errorInvalidLocation =>
      'Bu konum geçerli değil. Haritada başka bir nokta seç.';

  @override
  String get permissionLocation => 'Konum';

  @override
  String get permissionLocationPurpose =>
      'Yeni grup kurarken ofisi haritada bulmak';

  @override
  String get step1Heading => '1 · YEMEKHANE Mİ, DIŞARI MI?';

  @override
  String get choiceCafeteria => 'Yemekhane';

  @override
  String get choiceOutside => 'Dışarı';

  @override
  String votesUnit(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'oy',
    );
    return '$_temp0';
  }

  @override
  String votedOf(int voted, int total) {
    return '$voted/$total';
  }

  @override
  String get votedSuffix => 'oy verdi';

  @override
  String get you => 'Sen';

  @override
  String nameAndName(String first, String second) {
    return '$first ve $second';
  }

  @override
  String awayNames(String names) {
    return '$names katılmıyor';
  }

  @override
  String get awayYou => 'Bugün katılmıyorsun';

  @override
  String awayYouAnd(String name) {
    return 'Sen ve $name katılmıyorsunuz';
  }

  @override
  String awayCount(int count) {
    return '$count kişi katılmıyor';
  }

  @override
  String get beforeEyebrow => 'Anket açılıyor';

  @override
  String beforeIn(String duration, String time) {
    return '$duration sonra · $time';
  }

  @override
  String durationMinutes(int minutes) {
    return '$minutes dk';
  }

  @override
  String durationHoursMinutes(int hours, int minutes) {
    return '$hours sa $minutes dk';
  }

  @override
  String durationHours(int hours) {
    return '$hours sa';
  }

  @override
  String get beforeBody => 'Anket açılınca burada oy verebilirsin.';

  @override
  String get openingTitle => 'Anket açılıyor…';

  @override
  String get openingBody => 'Birkaç saniye içinde burada olacak.';

  @override
  String get absentBannerTitle => 'Bugün katılmıyorsun';

  @override
  String get absentBannerBody =>
      'Oy sayımına ve hatırlatmalara dâhil değilsin. Sonucu buradan canlı izleyebilirsin.';

  @override
  String get imIn => 'Katılıyorum';

  @override
  String get imInToast => 'Tekrar katılıyorsun. Oyunu ver!';

  @override
  String get absentBlocksVote =>
      'Bugün katılmıyor olarak işaretlisin. Oy vermek için “Katılıyorum”a dokun.';

  @override
  String get holidayEyebrow => 'Resmî tatil · anket açılmayacak';

  @override
  String get holidayFallbackTitle => 'Tatil günü';

  @override
  String get notWorkdayEyebrow => 'Çalışma günü değil';

  @override
  String get nextPoll => 'Sonraki anket';

  @override
  String nextPollAt(String date, String time) {
    return '$date, $time';
  }

  @override
  String get resultEyebrow => 'Anket kapandı';

  @override
  String get outcomeCafeteria => 'Bugün yemekhane';

  @override
  String get outcomeOutside => 'Bugün dışarı';

  @override
  String get outcomeNoDecision => 'Karar çıkmadı';

  @override
  String get noVotesBody => 'Kimse oy vermedi.';

  @override
  String resultCounts(int cafeteria, int outside) {
    return 'Yemekhane $cafeteria · Dışarı $outside';
  }

  @override
  String get closedEarlyAllVoted => 'Herkes oy verdi, erken kapandı.';

  @override
  String get closedEarlyForced => 'Bir yönetici erken kapattı.';

  @override
  String get closingTitle => 'Anket kapanıyor…';

  @override
  String get pillHoliday => 'Tatil';

  @override
  String get forceCloseTitle => 'Anket şimdi kapansın mı?';

  @override
  String get forceCloseBody => 'Oylama biter ve sonuç herkese gösterilir.';

  @override
  String get forceCloseConfirm => 'Kapat';

  @override
  String get pollClosedToast => 'Anket kapandı.';

  @override
  String get errorPollClosed => 'Anket kapandı; oyun kaydedilmedi.';

  @override
  String get errorNotAdmin => 'Bunu yalnızca yöneticiler yapabilir.';

  @override
  String get loadFailed => 'Bugünkü anket yüklenemedi.';

  @override
  String get placesLoadFailed => 'Mekânlar yüklenemedi.';

  @override
  String refreshFailed(String time) {
    return 'Güncellenemedi. $time itibarıyla olan durum gösteriliyor.';
  }

  @override
  String get devAccountsHeading => 'TEST HESAPLARI (DEBUG)';

  @override
  String get devAddAccount => 'Hesap ekle';

  @override
  String get devForgetAccount => 'Listeden çıkar';

  @override
  String get devAccountSwitchFailed =>
      'Bu hesabın oturumu sona ermiş; listeden çıkarıldı. Yeniden eklemek için tekrar giriş yap.';

  @override
  String get placesTitle => 'Mekânlar';

  @override
  String get placesSearchList => 'Listede ara';

  @override
  String get placesFilterAll => 'Tümü';

  @override
  String get placesFilterLongAgo => 'Uzun süredir gidilmeyen';

  @override
  String get placesFilterFavourites => 'Favoriler';

  @override
  String get placesFilterNear => '5 dk yürüme';

  @override
  String get placesSortWalk => 'Yürüme';

  @override
  String get placesSortLast => 'Son gidiş';

  @override
  String get placesSortLike => 'Yıldız';

  @override
  String placesSortTooltip(String label) {
    return 'Sıralama: $label';
  }

  @override
  String get placeOnTodaysList => 'Bugün listede';

  @override
  String get placeLikeNew => 'yeni';

  @override
  String placeStarsAverage(String average) {
    return '★ $average';
  }

  @override
  String get placeNeverVisited => 'hiç gidilmedi';

  @override
  String get placeVisitedToday => 'bugün';

  @override
  String get placeVisitedYesterday => 'dün';

  @override
  String placeDaysAgo(int days) {
    return '$days gün önce';
  }

  @override
  String placeWeeksAgo(int weeks) {
    return '$weeks hafta önce';
  }

  @override
  String placesShowArchived(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Arşivdeki $count mekânı göster',
      one: 'Arşivdeki 1 mekânı göster',
    );
    return '$_temp0';
  }

  @override
  String get placesHideArchived => 'Arşivi gizle';

  @override
  String get placeArchivedBadge => 'Arşivde';

  @override
  String get placesAdd => 'Mekân ekle';

  @override
  String get placesEmptyTitle => 'Gidilecek yerleri ekle';

  @override
  String get placesEmptyBody =>
      'Anket her gün bu listeden 5 yer önerir. İlk anketten önce en az 5 mekân eklemeni öneririz.';

  @override
  String placesStarterProgress(int count) {
    return '$count/5 eklendi';
  }

  @override
  String get placesStarterHeading => 'OFİSİNE YAKIN · GOOGLE';

  @override
  String get placesSearchElsewhere => 'Başka bir yer ara';

  @override
  String get placesNoMatches => 'Bu filtreye uyan mekân yok.';

  @override
  String get placeAdd => 'Ekle';

  @override
  String get placeAdded => 'Eklendi';

  @override
  String get placeTagFast => 'Hızlı';

  @override
  String get placeTagVegetarian => 'Vejetaryen dostu';

  @override
  String get placeTagTakeaway => 'Paket servis';

  @override
  String get placeTagCozy => 'Samimi';

  @override
  String get placeStatWalk => 'yürüme';

  @override
  String get placeStatPrice => 'fiyat';

  @override
  String get placeStatLastVisit => 'son gidiş';

  @override
  String placeStatRatings(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count değerlendirme',
      zero: 'değerlendirme yok',
    );
    return '$_temp0';
  }

  @override
  String get placeRecentVisits => 'SON GİDİŞLER';

  @override
  String get placeNoVisits => 'Henüz gidilmedi.';

  @override
  String get placeProposeToday => 'Bugün öner';

  @override
  String get placeProposedToday => 'Bugün önerdin';

  @override
  String get placeProposalUsed => 'Bugünkü önerini kullandın';

  @override
  String placeProposedToast(String place) {
    return '$place bugünkü listeye eklendi.';
  }

  @override
  String get placeDirections => 'Yol tarifi';

  @override
  String get placeEditTitle => 'Mekânı düzenle';

  @override
  String get placeEditSubtitle => 'Gruptaki herkes düzenleyebilir';

  @override
  String get placeNewTitle => 'Yeni mekân';

  @override
  String get placeFieldName => 'Ad';

  @override
  String get placeFieldCuisine => 'Mutfak / kategori';

  @override
  String get placeFieldWalk => 'Yürüme süresi';

  @override
  String get placeWalkAuto => 'Google’dan otomatik hesaplandı';

  @override
  String get placeWalkManual => 'Elle ayarlandı';

  @override
  String get placeWalkLess => 'Bir dakika azalt';

  @override
  String get placeWalkMore => 'Bir dakika artır';

  @override
  String get placeFieldPrice => 'Fiyat';

  @override
  String get placeFieldTags => 'Etiketler';

  @override
  String get placeFieldNote => 'Not (grupta herkes görür)';

  @override
  String get placeLinkedToGoogle => 'Google’a bağlı';

  @override
  String get placeLinkedToGoogleHint => 'Konum ve yol süreleri oradan gelir';

  @override
  String get placeArchive => 'Arşivle';

  @override
  String get placeUnarchive => 'Arşivden çıkar';

  @override
  String get placeSave => 'Kaydet';

  @override
  String placeArchivedToast(String place) {
    return '$place arşivlendi.';
  }

  @override
  String placeRestoredToast(String place) {
    return '$place listeye geri döndü.';
  }

  @override
  String get placeSavedToast => 'Kaydedildi.';

  @override
  String get placesSearchTitle => 'Mekân ekle';

  @override
  String get placesSearchSubtitle => 'Google’da ara';

  @override
  String get placesSearchHint => 'Mekân adı veya yemek (ör. köfte)';

  @override
  String placesSearchResults(String query, int count) {
    return '“$query” için ofise yakın $count sonuç';
  }

  @override
  String placesSearchNone(String query) {
    return '“$query” için sonuç yok.';
  }

  @override
  String get placesSearchFooter =>
      'Kaynak: Google Places · süreler ofisten yürüyerek';

  @override
  String get placeInList => 'Listede';

  @override
  String placeAddToListLabel(String place) {
    return '$place: listeye ekle';
  }

  @override
  String get placesSearchUnavailable =>
      'Google araması şu an kullanılamıyor. Mekânı elle ekleyebilirsin.';

  @override
  String get placesAddManually => 'Elle ekle';

  @override
  String get placeImportFromGoogle => 'Google’dan';

  @override
  String get placeFactWalk => 'yürüme';

  @override
  String get placeFactPrice => 'fiyat (Google)';

  @override
  String get placeFactRating => 'Google puanı';

  @override
  String get placeAlsoPropose => 'Bugünkü ankete de öner';

  @override
  String get placeAlsoProposeHint => 'Günlük öneri hakkını kullanır';

  @override
  String get placeAddToList => 'Listeye ekle';

  @override
  String placeAddedToast(String place) {
    return '$place listeye eklendi.';
  }

  @override
  String get errorPlaceExists => 'Bu mekân zaten listede.';

  @override
  String get errorProposalUsed =>
      'Bugünkü önerini kullandın. Bir sonraki ankette yeni hakkın olur.';

  @override
  String get errorAlreadyOnShortlist => 'Bu mekân bugünkü listede zaten var.';

  @override
  String get settingsYouAreAdmin => 'Yöneticisin';

  @override
  String settingsAdminCount(int count) {
    return '$count yönetici';
  }

  @override
  String get settingsSectionGroup => 'GRUP';

  @override
  String get settingsSectionPoll => 'ANKET';

  @override
  String get settingsSectionMembers => 'ÜYELER';

  @override
  String get settingsSectionDanger => 'TEHLİKELİ BÖLGE';

  @override
  String get settingsOfficeRow => 'Ofis konumu';

  @override
  String get settingsOfficeNotSet => 'Ayarlanmadı';

  @override
  String get settingsPollTimesRow => 'Anket saatleri';

  @override
  String get settingsHolidaysRow => 'Tatil günleri';

  @override
  String settingsHolidayExceptions(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count istisna',
      zero: 'İstisna yok',
    );
    return '$_temp0';
  }

  @override
  String get settingsBadWeatherRow => 'Kötü hava eşiği';

  @override
  String settingsBadWeatherValue(String degrees) {
    return 'Yağmur / < $degrees°C';
  }

  @override
  String get settingsMembersRow => 'Üyeler ve davet kodu';

  @override
  String settingsPeopleCount(int count) {
    return '$count kişi';
  }

  @override
  String get settingsDeleteGroup => 'Grubu sil';

  @override
  String get settingsDeleteGroupHint => 'Herkes için, geri alınamaz';

  @override
  String get settingsSave => 'Kaydet';

  @override
  String get settingsSaved => 'Kaydedildi.';

  @override
  String get settingsTimelineHeading => 'BİR İŞ GÜNÜ';

  @override
  String get settingsTimelineOpen => 'Anket açılır, herkese bildirim';

  @override
  String get settingsTimelineMenu => 'Menü yoksa yükleme hatırlatması';

  @override
  String get settingsTimelineNudge => 'Oy vermeyenlere hatırlatma';

  @override
  String get settingsTimelineClose => 'Anket kapanır, sonuç bildirilir';

  @override
  String get settingsTimelineRate => 'Dışarı gidildiyse değerlendirme';

  @override
  String settingsScheduleFootnote(String timezone) {
    return 'Saat dilimi: $timezone. Bugünkü anket açıldıysa etkilenmez; değişiklik sonraki anketten itibaren geçerli olur.';
  }

  @override
  String get settingsLoadFailed => 'Grup ayarları yüklenemedi.';

  @override
  String get errorInvalidGroupName => 'Grup adı 1–60 karakter olmalı.';

  @override
  String get step2Heading => '2 · DIŞARI ÇIKARSAK NEREYE?';

  @override
  String get step2Hint =>
      'Uygun olan her yeri işaretle. Yalnızca Dışarı kazanırsa sayılır.';

  @override
  String get step2Empty =>
      'Bugünkü listede henüz yer yok. Bir yer öner ya da Mekânlar’dan ekle.';

  @override
  String get superTokenAvailable => 'Süper beğeni · 1 hak';

  @override
  String get superTokenToday => 'Süper beğeni · bugün kullandın';

  @override
  String get superTokenWeek => 'Süper beğeni · bu hafta kullandın';

  @override
  String get superTokenTomorrow => 'Süper beğeni · bugün kullanılamaz';

  @override
  String get vetoTokenAvailable => 'Veto · 1 hak';

  @override
  String get vetoTokenToday => 'Veto · bugün kullandın';

  @override
  String get vetoTokenWeek => 'Veto · bu hafta kullandın';

  @override
  String get vetoTokenTomorrow => 'Veto · bugün kullanılamaz';

  @override
  String get leaderBadge => 'Önde';

  @override
  String get leadByLastVisit => 'Puanlar eşit · daha uzun süredir gidilmedi';

  @override
  String get leadByRating => 'Puanlar eşit · ortalama yıldızı daha yüksek';

  @override
  String get leadBySuperLike => 'Puanlar eşit · süper beğeni aldı';

  @override
  String get sourceFavourite => 'Favori';

  @override
  String get sourceRotation => 'Rotasyon';

  @override
  String sourceRotationAgo(String ago) {
    return 'Rotasyon · $ago';
  }

  @override
  String get sourceDiscovery => 'Keşif';

  @override
  String sourceProposedBy(String name) {
    return '$name önerdi';
  }

  @override
  String get pointsUnit => 'puan';

  @override
  String get noApprovalsYet => 'Henüz oy yok';

  @override
  String approvedByLabel(String names) {
    return 'Uygun diyenler: $names';
  }

  @override
  String get approve => 'Uygun';

  @override
  String approveLabel(String place) {
    return '$place: uygun';
  }

  @override
  String approveUndoLabel(String place) {
    return '$place: uygun, geri al';
  }

  @override
  String superLabel(String place) {
    return '$place: süper beğen (+2)';
  }

  @override
  String superUndoLabel(String place) {
    return '$place: süper beğeniyi geri al';
  }

  @override
  String vetoLabel(String place) {
    return '$place: veto et';
  }

  @override
  String get superBlockedVeto =>
      'Aynı gün hem süper beğeni hem veto kullanılamaz.';

  @override
  String get superBlockedWeek =>
      'Süper beğeni hakkını bu hafta kullandın. Pazartesi yenilenir.';

  @override
  String get vetoBlockedSuper =>
      'Aynı gün hem süper beğeni hem veto kullanılamaz. Vetoyu başka bir gün kullanabilirsin.';

  @override
  String get vetoBlockedWeek =>
      'Veto hakkını bu hafta kullandın. Pazartesi yenilenir.';

  @override
  String superLikedToast(String place) {
    return '$place süper beğenildi: +2 puan. Bu haftaki hakkını kullandın.';
  }

  @override
  String get superUndoneToast => 'Süper beğeni geri alındı. Hakkın duruyor.';

  @override
  String vetoTitle(String place) {
    return '$place veto edilsin mi?';
  }

  @override
  String vetoBody(String from, String to) {
    return 'Bugünkü puanı 2 düşer: $from → $to. Listede kalır, oyları silinmez.';
  }

  @override
  String get vetoRuleWeekly =>
      'Haftalık tek veto hakkın kullanılır (Pazartesi yenilenir)';

  @override
  String get vetoRuleNoSuper => 'Bugün süper beğeni kullanamazsın';

  @override
  String get vetoRuleFinal => 'Geri alınamaz';

  @override
  String get vetoConfirm => 'Veto et';

  @override
  String vetoedToast(String place) {
    return '$place veto edildi: −2 puan. Bugün süper beğeni kullanamazsın.';
  }

  @override
  String vetoChip(String names, String points) {
    return 'Veto: $names · $points';
  }

  @override
  String vetoedByYouLabel(String place) {
    return '$place: veto ettin';
  }

  @override
  String get proposeButton => 'Yer öner';

  @override
  String get proposeDaily => '· günde 1';

  @override
  String get proposeTitle => 'Bugün için yer öner';

  @override
  String get proposeBody =>
      'Günde 1 öneri hakkın var. Önerdiğin yer bugünkü listeye girer, herkes oylayabilir.';

  @override
  String proposeUsedNote(String place) {
    return 'Bugünkü önerini kullandın: $place. Bir sonraki ankette yeni hakkın olur.';
  }

  @override
  String get proposeGroupLongAgo => 'UZUN SÜREDİR GİDİLMEYEN';

  @override
  String get proposeGroupOthers => 'DİĞERLERİ';

  @override
  String get proposeAction => 'Öner';

  @override
  String get proposedAction => 'Önerdin';

  @override
  String proposeRowLabel(String place) {
    return '$place: bugün için öner';
  }

  @override
  String get proposeSearchGoogle => 'Listede yok mu? Google’da ara';

  @override
  String get proposeNoPlaces => 'Grubun listesinde henüz mekân yok.';

  @override
  String get resultOutEyebrow => 'BUGÜN DIŞARIDAYIZ';

  @override
  String get resultCafEyebrow => 'BUGÜN YEMEKHANEDEYİZ';

  @override
  String resultPeople(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'puan · $count kişi uygun dedi',
      zero: 'puan',
    );
    return '$_temp0';
  }

  @override
  String resultSuperNote(String name) {
    return '$name süper beğendi';
  }

  @override
  String get resultSuperNoteYou => 'Süper beğendin';

  @override
  String resultPeopleNote(int count) {
    return '$count kişi uygun dedi';
  }

  @override
  String get resultNoneTitle => 'Karar çıkmadı';

  @override
  String get resultNoneBody =>
      'Bugün kimse oy vermedi. Herkes kendi planını yapıyor.';

  @override
  String get resultNoneTokens => 'Süper beğeni ve veto hakların duruyor';

  @override
  String get resultNoneHistory => 'Bugün istatistiklere sayılmaz';

  @override
  String resultNoneNext(String day, String time) {
    return 'Sonraki anket: $day $time';
  }

  @override
  String get resultCafFallbackSub => 'Dışarı kazandı ama gidecek yer kalmadı';

  @override
  String get noticeForcedTitle => 'Anket erken kapatıldı';

  @override
  String noticeForcedBody(String name, String time) {
    return '$name (yönetici) anketi erken kapattı ($time). O ana kadar verilen oylar sayıldı.';
  }

  @override
  String noticeForcedBodyYou(String time) {
    return 'Anketi erken kapattın ($time). O ana kadar verilen oylar sayıldı.';
  }

  @override
  String noticeTieTitle(int a, int b) {
    return 'Berabere: $a–$b';
  }

  @override
  String get noticeTieBadWeather =>
      'Hava kötü olduğu için eşitlikte yemekhane kazandı.';

  @override
  String get noticeTieGoodWeather =>
      'Hava iyi olduğu için eşitlikte dışarı kazandı.';

  @override
  String noticePlaceTieLongest(String other) {
    return '$other ile eşitti. En uzun süredir gidilmeyen yer kazandı.';
  }

  @override
  String noticePlaceTieRating(String other) {
    return '$other ile eşitti. Ortalama yıldızı daha yüksek olan yer kazandı.';
  }

  @override
  String noticePlaceTieSuper(String other) {
    return '$other ile eşitti. Süper beğeni alan yer kazandı.';
  }

  @override
  String noticePlaceTieRandom(String other) {
    return '$other ile eşitti. Diğer kurallar eşitliği bozmadığı için yer kura ile seçildi.';
  }

  @override
  String get noticeFallbackTitle => 'Yemekhaneye dönüldü';

  @override
  String get noticeFallbackBody =>
      'Dışarı kazandı ama listede gidilecek yer kalmadı. Liste boş kalınca kural gereği yemekhane seçilir.';

  @override
  String get breakdownHeading => 'NASIL KARAR VERİLDİ';

  @override
  String get breakdownStep1 => '1 · Yemekhane mi, dışarı mı?';

  @override
  String get breakdownStep2 => '2 · Dışarı çıkarsak nereye?';

  @override
  String get tieBadge => 'Berabere';

  @override
  String get breakdownNotCounted =>
      'Dışarı kazanmadığı için yer oyları sayılmadı. Kullanılan süper beğeni ve vetolar bu hafta için harcandı.';

  @override
  String get breakdownEmpty => 'Bugünkü listede yer yoktu.';

  @override
  String pointsCount(int count) {
    return '$count puan';
  }

  @override
  String vetoByShort(String name, String points) {
    return 'veto · $name · $points';
  }

  @override
  String get winnerLabel => 'Kazanan';

  @override
  String directionsWithWalk(String duration) {
    return 'Yol tarifi · $duration';
  }

  @override
  String get enjoyMeal => 'Afiyet olsun!';

  @override
  String step1BarLabel(int caf, int out) {
    return 'Yemekhane $caf, Dışarı $out';
  }

  @override
  String get errorCandidateUnavailable => 'Bu yer artık bugünkü listede değil.';

  @override
  String get errorSuperUsedWeek =>
      'Süper beğeni hakkını bu hafta kullandın. Pazartesi yenilenir.';

  @override
  String get errorVetoUsedWeek =>
      'Veto hakkını bu hafta kullandın. Pazartesi yenilenir.';

  @override
  String get errorSuperVetoSameDay =>
      'Aynı gün hem süper beğeni hem veto kullanılamaz.';

  @override
  String get errorLastPlace => 'Son kalan yer veto edilemez.';

  @override
  String get weatherNoon => '12:00';

  @override
  String get weatherNow => 'Şimdi';

  @override
  String weatherTitle(String time, int temp) {
    return '$time · $temp°';
  }

  @override
  String weatherFeels(int temp) {
    return 'hissedilen $temp°';
  }

  @override
  String weatherPrecip(String mm) {
    return '$mm mm/sa';
  }

  @override
  String get weatherBadBadge => 'Kötü hava';

  @override
  String weatherBadRule(int minutes) {
    return 'Eşitlikte yemekhane · en fazla $minutes dk yürüyüş';
  }

  @override
  String get weatherClear => 'Açık';

  @override
  String get weatherMainlyClear => 'Az bulutlu';

  @override
  String get weatherPartlyCloudy => 'Parçalı bulutlu';

  @override
  String get weatherOvercast => 'Kapalı';

  @override
  String get weatherFog => 'Sisli';

  @override
  String get weatherDrizzle => 'Çiseleyen yağmur';

  @override
  String get weatherRain => 'Yağmurlu';

  @override
  String get weatherSnow => 'Karlı';

  @override
  String get weatherShowers => 'Sağanak yağışlı';

  @override
  String get weatherThunder => 'Gök gürültülü';

  @override
  String get notifSettingsTitle => 'Bildirimler';

  @override
  String get notifSettingsSub => 'Tüm gruplarında geçerli';

  @override
  String get notifSection => 'BİLDİRİMLER';

  @override
  String get notifPollOpen => 'Anket açılışı';

  @override
  String get notifPollOpenHint => 'Her grubun açılış saatinde';

  @override
  String get notifMenuReminder => 'Menü hatırlatması';

  @override
  String get notifMenuReminderHint => 'Menü henüz eklenmediyse';

  @override
  String get notifVoteNudge => 'Oy vermediysen hatırlat';

  @override
  String get notifVoteNudgeHint => 'Kapanıştan önce';

  @override
  String get notifResult => 'Sonuç';

  @override
  String get notifResultHint => 'Anket kapanınca';

  @override
  String get notifFoot => 'Katılmadığın günlerde bildirim gelmez.';

  @override
  String get notifBlockedTitle => 'Bildirimler kapalı';

  @override
  String get notifBlockedBody =>
      'Telefonun Lunchly bildirimlerini göstermiyor. Açarsan anket ve karar bildirimleri gelir.';

  @override
  String get notifBlockedAction => 'Aç';

  @override
  String get notifPhoneSection => 'TELEFON';

  @override
  String get menuCardTitle => 'Yemekhane menüsü';

  @override
  String menuCardBy(String name, String time) {
    return '$name yükledi · $time';
  }

  @override
  String get menuJustNow => 'şimdi';

  @override
  String get menuChange => 'Menüyü değiştir';

  @override
  String get menuEmptyTitle => 'Menü henüz yüklenmedi';

  @override
  String get menuEmptyBody =>
      'Yemekhanenin Instagram hikâyesinin ekran görüntüsünü paylaş, menüyü Lunchly çıkarsın.';

  @override
  String get menuAdd => 'Menüyü ekle';

  @override
  String get menuCatSoup => 'ÇORBA';

  @override
  String get menuCatMain => 'ANA YEMEK';

  @override
  String get menuCatSide => 'YAN YEMEK';

  @override
  String get menuCatDessert => 'TATLI';

  @override
  String get menuCatOther => 'DİĞER';

  @override
  String get menuAddSoup => 'Çorba ekle';

  @override
  String get menuAddMain => 'Ana yemek ekle';

  @override
  String get menuAddSide => 'Yan yemek ekle';

  @override
  String get menuAddDessert => 'Tatlı ekle';

  @override
  String get menuAddOther => 'Diğer ekle';

  @override
  String get menuSourceTitle => 'Bugünün menüsünü ekle';

  @override
  String get menuSourceBody =>
      'Yemekhane menüyü Instagram hikâyelerinde paylaşıyor. Ekran görüntülerini ver, gerisini Lunchly halletsin.';

  @override
  String get menuHowTo1 => 'Instagram’da yemekhanenin hikâyelerini aç';

  @override
  String get menuHowTo2 =>
      'Menünün olduğu her hikâyenin ekran görüntüsünü al (ana yemek, tatlılar…)';

  @override
  String get menuHowTo3 => 'Ekran görüntülerini buradan seç';

  @override
  String get menuHowTo3Share => 'Buradan hepsini seç ya da Paylaş → Lunchly';

  @override
  String get menuShareUnusable =>
      'Paylaşılan görseli açamadık. 10 MB’tan küçük bir PNG, JPG ya da WebP ekran görüntüsü paylaş.';

  @override
  String get menuPickGallery => 'Galeriden ekran görüntüleri seç';

  @override
  String menuPickLimit(int max) {
    return 'Bir seferde en fazla $max görsel';
  }

  @override
  String get menuManual => 'Elle yaz';

  @override
  String get menuClose => 'Kapat';

  @override
  String get menuFlowAddTitle => 'Menü ekle';

  @override
  String get menuFlowReadingTitle => 'Menü okunuyor';

  @override
  String get menuFlowAddingTitle => 'Hikâye ekleniyor';

  @override
  String get menuFlowReviewTitle => 'Kontrol et ve yayınla';

  @override
  String get menuFlowManualTitle => 'Menüyü elle yaz';

  @override
  String get menuFlowFailedTitle => 'Menü okunamadı';

  @override
  String get menuIntakeTitle => 'Bugünün menüsü bu mu?';

  @override
  String get menuIntakeTitleMany => 'Bugünün menüsü bunlar mı?';

  @override
  String get menuIntakeBody =>
      'Yemekleri okuyup Türkçe ve İngilizce listeleriz. Menü birden fazla hikâyedeyse hepsini ekle; aynı yemek bir kez yazılır. Yayınlamadan önce kontrol edersin.';

  @override
  String menuShotsLabel(int count, int max) {
    return 'EKRAN GÖRÜNTÜLERİ · $count/$max';
  }

  @override
  String get menuShotAdd => 'Ekle';

  @override
  String get menuShotAddLabel => 'Ekran görüntüsü ekle';

  @override
  String menuShotRemove(int n) {
    return '$n. görseli çıkar';
  }

  @override
  String menuShotZoom(int n) {
    return '$n. görseli büyüt';
  }

  @override
  String menuShotsFull(int max) {
    return 'En fazla $max görsel eklenebilir';
  }

  @override
  String menuSharedAdded(int count, int max) {
    return 'Paylaşılan görsel bu menüye eklendi · $count/$max';
  }

  @override
  String get menuForGroup => 'HANGİ GRUP İÇİN?';

  @override
  String get menuGroupHasMenuAdd => 'Menü var · yeni yemekler eklenir';

  @override
  String get menuGroupNoMenu => 'Bugün için henüz menü yok';

  @override
  String get menuReplaceWarnTitle => 'Bugünün menüsüne eklenecek';

  @override
  String menuReplaceWarnBody(String name, String time, int count) {
    return 'Menüyü $name yükledi ($time · $count yemek). Okunan yeni yemekler bu menüye eklenir, aynı olanlar atlanır. İstersen yayınlarken menünün tamamını değiştirebilirsin.';
  }

  @override
  String get menuRead => 'Menüyü oku';

  @override
  String menuReadMany(int count) {
    return '$count görseli oku';
  }

  @override
  String menuImageCount(int count) {
    return '$count görsel';
  }

  @override
  String get menuStageUploaded => 'Görsel yüklendi';

  @override
  String menuStageUploadedMany(int count) {
    return '$count görsel yüklendi';
  }

  @override
  String get menuStageReading => 'Yemekler okunuyor';

  @override
  String get menuStageReadingMany => 'Yemekler okunuyor, tekrarlar ayıklanıyor';

  @override
  String get menuStageUploadedNew => 'Yeni görsel yüklendi';

  @override
  String get menuStageAdding => 'Listeye ekleniyor';

  @override
  String get menuStageTranslating => 'İngilizceye çevriliyor';

  @override
  String get menuReadingNote => 'Genelde 5–10 saniye sürer.';

  @override
  String get menuNotFoundTitle => 'Bu görselde menü bulamadık';

  @override
  String get menuNotFoundBody =>
      'Görsel bulanık olabilir ya da menünün olduğu kısım kesilmiş olabilir. Hikâyenin tamamı görünecek şekilde yeni bir ekran görüntüsü dene.';

  @override
  String get menuReadErrorTitle => 'Menüyü şu an okuyamadık';

  @override
  String get menuReadErrorBody =>
      'Bağlantı ya da okuma servisi yanıt vermedi. Biraz sonra tekrar dene ya da menüyü elle yaz.';

  @override
  String get menuReadLimitBody =>
      'Bugün çok sayıda menü okuttun. Yarın tekrar dene ya da menüyü elle yaz.';

  @override
  String get menuImagesTooLarge =>
      'Görsellerin toplam boyutu çok büyük. Daha az görselle tekrar dene ya da menüyü elle yaz.';

  @override
  String get menuPickOther => 'Başka görsel seç';

  @override
  String menuFound(int count) {
    return '$count yemek bulundu';
  }

  @override
  String menuFoundMany(int dishes, int images) {
    return '$dishes yemek · $images görsel';
  }

  @override
  String menuAddShot(int count, int max) {
    return 'Başka hikâye ekle (tatlılar, yan yemekler…) · $count/$max';
  }

  @override
  String menuAddedNote(int count) {
    return 'Yeni görselden $count yemek eklendi.';
  }

  @override
  String menuAddedSkipped(int count) {
    return '$count tanesi zaten listede olduğu için atlandı.';
  }

  @override
  String get menuAddedNone => 'Yeni görseldeki yemeklerin hepsi zaten listede.';

  @override
  String get menuFresh => 'YENİ';

  @override
  String get menuReviewHint =>
      'Yanlış okunan varsa düzelt. İngilizce adları otomatik çevirdik.';

  @override
  String menuUnsureCount(int count) {
    return '$count tanesinden emin değiliz';
  }

  @override
  String get menuManualHint =>
      'Kategoriye göre ekle. İngilizce boş kalırsa yayınlarken otomatik çevrilir.';

  @override
  String get menuNameTrHint => 'Türkçe adı';

  @override
  String get menuNameEnHint => 'İngilizcesi (isteğe bağlı)';

  @override
  String get menuUnsureItem => 'Görselde net değil, kontrol et';

  @override
  String get menuItemOk => 'Doğru';

  @override
  String menuItemDelete(String name) {
    return '$name: sil';
  }

  @override
  String get menuEmptyRow => 'Boş satır';

  @override
  String get menuPublish => 'Menüyü yayınla';

  @override
  String get menuPublishNote =>
      'Bu grubun bugünkü menü hatırlatması gönderilmez';

  @override
  String get menuAddToMenu => 'Menüye ekle';

  @override
  String get menuAddNote => 'Mevcut menüye eklenir, aynı yemekler atlanır';

  @override
  String get menuAddSheetTitle => 'Bugünün menüsüne eklensin mi?';

  @override
  String get menuAddSheetNew => 'EKLENECEK';

  @override
  String menuAddSheetCount(int count) {
    return '+$count yemek';
  }

  @override
  String menuAddSheetTotal(int count) {
    return 'Eklenince $count yemek olur.';
  }

  @override
  String menuAddSheetSkipped(int count) {
    return '$count yemek zaten menüde olduğu için atlanır.';
  }

  @override
  String menuReplaceAll(int count) {
    return 'Hepsini değiştir ($count yemek)';
  }

  @override
  String get menuReplaceCurrent => 'ŞU ANKİ';

  @override
  String menuDishCount(int count) {
    return '$count yemek';
  }

  @override
  String get menuReplaceYou => 'Sen · şimdi';

  @override
  String get menuReplaceBody =>
      'Gruba bildirim gitmez; menü kartı sessizce güncellenir.';

  @override
  String get menuPublishedTitle => 'Menü yayınlandı';

  @override
  String menuPublishedBody(String group) {
    return '$group için bugünün menüsü hazır. Teşekkürler, ekip sana bir çay borçlu.';
  }

  @override
  String get menuUpdatedTitle => 'Menü güncellendi';

  @override
  String menuUpdatedBody(String group, int count) {
    return '$group menüsüne $count yemek eklendi. Teşekkürler, ekip sana bir çay borçlu.';
  }

  @override
  String menuCardByTwo(String first, String second, String time) {
    return '$first ve $second yükledi · $time';
  }

  @override
  String get menuBackToToday => 'Bugün’e dön';

  @override
  String get errorMenuReadLimit =>
      'Bugün çok sayıda menü okuttun. Yarın tekrar dene.';

  @override
  String get errorMenuItemsRequired => 'En az bir yemek ekle.';

  @override
  String get errorTooManyImages => 'En fazla 4 görsel eklenebilir.';

  @override
  String get membersTitle => 'Üyeler';

  @override
  String get membersShare => 'Paylaş';

  @override
  String membersHeader(int count, int admins) {
    return '$count ÜYE · $admins YÖNETİCİ';
  }

  @override
  String get membersLimit => 'en fazla 50';

  @override
  String membersYou(String name) {
    return '$name (sen)';
  }

  @override
  String membersJoined(String date) {
    return '$date tarihinde katıldı';
  }

  @override
  String membersRowAdmin(String name) {
    return '$name, yönetici';
  }

  @override
  String get membersSelfHint =>
      'Kendi rolünü burada değiştiremezsin; “Gruptan ayrıl”ı kullan.';

  @override
  String get membersMakeAdmin => 'Yönetici yap';

  @override
  String get membersDropAdmin => 'Yöneticilikten çıkar';

  @override
  String get membersRemove => 'Gruptan çıkar';

  @override
  String get membersRemoveFoot =>
      'Çıkarılan kişi davet koduyla yeniden katılabilir. Tekrar katılmasını önlemek için kodu yenile.';

  @override
  String membersRemoveTitle(String name) {
    return '$name gruptan çıkarılsın mı?';
  }

  @override
  String get membersRemoveBody =>
      'Bugünkü açık anketteki oyları silinir. Geçmiş günler olduğu gibi kalır.';

  @override
  String get membersRemoveConfirm => 'Çıkar';

  @override
  String membersRemoved(String name) {
    return '$name gruptan çıkarıldı.';
  }

  @override
  String membersNowAdmin(String name) {
    return '$name artık yönetici.';
  }

  @override
  String membersNowMember(String name) {
    return '$name artık üye.';
  }

  @override
  String get membersRegen => 'Davet kodunu yenile';

  @override
  String get membersRegenTitle => 'Davet kodu yenilensin mi?';

  @override
  String get membersRegenBody =>
      'Eski kod çalışmayı bırakır. Mevcut üyeler etkilenmez.';

  @override
  String get membersRegenConfirm => 'Yenile';

  @override
  String get membersRegenDone => 'Yeni davet kodu hazır.';

  @override
  String get leaveHeirTitle => 'Ayrılmadan önce yönetici seç';

  @override
  String get leaveHeirBody =>
      'Grubun tek yöneticisi sensin. Grubun devam edebilmesi için birini yönetici yap.';

  @override
  String leaveHeirCta(String name) {
    return '$name yönetici olsun ve ayrıl';
  }

  @override
  String get leaveHeirPickFirst => 'Önce bir yönetici seç';

  @override
  String get leaveOrDelete => 'Ya da grubu herkes için sil';

  @override
  String deleteGroupTitle(String name) {
    return '$name silinsin mi?';
  }

  @override
  String deleteGroupMembers(int count) {
    return '$count üye gruptan çıkarılır';
  }

  @override
  String get deleteGroupData =>
      'Mekânlar, anket geçmişi ve tüm menüler silinir';

  @override
  String get deleteGroupIrreversible => 'Bu işlem geri alınamaz';

  @override
  String get deleteGroupTypeName => 'Onaylamak için grubun adını yaz';

  @override
  String get deleteGroupConfirm => 'Grubu kalıcı olarak sil';

  @override
  String get groupDeleted => 'Grup silindi.';

  @override
  String get errorMemberNotFound => 'Bu kişi artık grupta değil.';

  @override
  String get historyTitle => 'Geçmiş';

  @override
  String get historyFilterAll => 'Tümü';

  @override
  String get historyFilterMine => 'Süper beğenim kazandı';

  @override
  String get historyThisWeek => 'BU HAFTA';

  @override
  String historyLastWeek(String range) {
    return 'GEÇEN HAFTA · $range';
  }

  @override
  String get historyNoDecisionTitle => 'Karar çıkmadı';

  @override
  String historyMetaOutside(int out, int caf) {
    return 'Dışarı $out–$caf';
  }

  @override
  String historyMetaCafeteria(int caf, int out) {
    return 'Yemekhane $caf–$out';
  }

  @override
  String get historyMetaBadWeather => 'kötü hava';

  @override
  String get historyMetaForced => 'erken kapandı';

  @override
  String get historyMetaTieLastVisit => 'eşitlik: en uzun süredir gidilmeyen';

  @override
  String get historyMetaTieRating => 'eşitlik: ortalama yıldız';

  @override
  String get historyMetaTieSuper => 'eşitlik: süper beğeni';

  @override
  String get historyMetaTieRandom => 'eşitlik: kura';

  @override
  String get historyMetaFallback => 'Dışarı kazandı, yer yoktu → yemekhane';

  @override
  String get historyMetaNoVotes => 'Kimse oy vermedi';

  @override
  String get historyHolidayTitle => 'Resmî tatil';

  @override
  String get historyClosedTitle => 'Ofis kapalı';

  @override
  String get historyMetaSkipped => 'Anket açılmadı';

  @override
  String get historySkippedToast => 'Tatil günü: anket açılmadı.';

  @override
  String get historyMySuperWon => 'Senin süper beğenin kazandı';

  @override
  String get historyNoMatch => 'Bu filtreye uyan gün yok.';

  @override
  String get historyEmptyTitle => 'Henüz geçmiş yok';

  @override
  String get historyEmptyBody => 'İlk anket kapandığında sonuç burada görünür.';

  @override
  String get historyLoadMore => 'Daha eski günler';

  @override
  String get historyStep1Heading => '1. ADIM · YEMEKHANE / DIŞARI';

  @override
  String get historyStep2Heading => '2. ADIM · PUANLAR';

  @override
  String get historyNoStep2 => 'Dışarı kazanmadığı için yer oyları sayılmadı.';

  @override
  String historyVetoNote(String name) {
    return 'veto · $name';
  }

  @override
  String historyWeather(int temp, String condition) {
    return 'Öğle havası: $temp°, $condition';
  }

  @override
  String get historyRatingTitle => 'Değerlendirme';

  @override
  String historyRatingCount(int count) {
    return '$count kişi değerlendirdi';
  }

  @override
  String get historyRatingNone => 'Henüz değerlendirme yok';

  @override
  String historyMenuLine(String items) {
    return 'Yemekhane menüsü: $items';
  }

  @override
  String get historyDetailError => 'Bu günün ayrıntıları yüklenemedi.';

  @override
  String get scheduleHeading => 'ANKET SAATLERİ';

  @override
  String scheduleChipOpen(String duration) {
    return 'Açık · $duration kaldı';
  }

  @override
  String scheduleChipOpensIn(String duration) {
    return '$duration sonra açılıyor';
  }

  @override
  String get scheduleChipOpening => 'Açılıyor…';

  @override
  String get scheduleChipClosed => 'Kapandı';

  @override
  String get scheduleOpensLabel => 'AÇILIŞ';

  @override
  String get scheduleOpenedLabel => 'AÇILDI';

  @override
  String get scheduleClosesLabel => 'KAPANIŞ';

  @override
  String get scheduleClosedLabel => 'KAPANDI';

  @override
  String scheduleProgressLabel(String open, String close) {
    return 'Anket saatleri: $open–$close';
  }

  @override
  String get scheduleLineBefore => 'Açılınca bildirim gelecek';

  @override
  String get scheduleLineNotVoted => 'Henüz oy vermedin';

  @override
  String get scheduleLineVoted => 'Oylarını kapanışa kadar değiştirebilirsin';

  @override
  String get scheduleLineAbsent =>
      'Bugün katılmıyorsun; sonucu canlı izleyebilirsin';

  @override
  String get scheduleLineClosed => 'Bugünkü anket bitti';

  @override
  String get scheduleNoPoll => 'Bugün anket yok.';

  @override
  String scheduleNoPollHoliday(String name) {
    return 'Resmî tatil: $name.';
  }

  @override
  String get scheduleUpcomingHeading => 'SONRAKİ ANKETLER';

  @override
  String get scheduleTomorrow => 'Yarın';

  @override
  String get scheduleFootnote => 'Resmî tatillerde anket açılmaz.';

  @override
  String get scheduleEdit => 'Saatleri düzenle';

  @override
  String get ratingEyebrow => 'ÖĞLE YEMEĞİ NASILDI?';

  @override
  String ratingQuestion(String place) {
    return '$place nasıldı?';
  }

  @override
  String get ratingNotWent => 'Gitmedim';

  @override
  String get ratingStar1 => 'Kötü';

  @override
  String get ratingStar2 => 'İdare eder';

  @override
  String get ratingStar3 => 'İyi';

  @override
  String get ratingStar4 => 'Çok iyi';

  @override
  String get ratingStar5 => 'Harika';

  @override
  String ratingStarButton(int count, String label) {
    return '$count yıldız, $label';
  }

  @override
  String get ratingLater => 'Sonra';

  @override
  String get ratingSheetLabel => 'Öğle yemeğini değerlendir';

  @override
  String ratingSaved(String place) {
    return '$place · kaydedildi';
  }

  @override
  String get ratingReasonsTitle => 'Ne daha iyi olabilirdi?';

  @override
  String get ratingReasonsHint =>
      'İsteğe bağlı. Gruba isimsiz özet olarak görünür, kim ne dedi gösterilmez.';

  @override
  String get ratingReasonSlow => 'Servis yavaştı';

  @override
  String get ratingReasonTaste => 'Lezzetsizdi';

  @override
  String get ratingReasonPortion => 'Porsiyon küçük';

  @override
  String get ratingReasonPrice => 'Pahalı';

  @override
  String get ratingReasonCrowded => 'Çok kalabalık';

  @override
  String get ratingReasonClean => 'Temiz değildi';

  @override
  String get ratingReasonParking => 'Otopark yetersiz';

  @override
  String get ratingNoteHint => 'Not ekle (isteğe bağlı)';

  @override
  String get ratingSend => 'Gönder';

  @override
  String get ratingSkip => 'Geç';

  @override
  String get ratingDoneUpTitle => 'Teşekkürler!';

  @override
  String ratingDoneUpBody(String place) {
    return 'Değerlendirmen, $place mekânının sıralamasını ve eşitlik durumunda kazananı etkiler.';
  }

  @override
  String get ratingDoneDownTitle => 'Not aldık';

  @override
  String get ratingDoneDownBody =>
      'Bir süre bu yer günlük listeye daha seyrek girer. Fikrini her zaman değiştirebilirsin.';

  @override
  String get ratingDoneNotWentTitle => 'Anlaşıldı';

  @override
  String get ratingDoneNotWentBody =>
      'Bugün gitmediğin için oyun sayılmaz. Bir sonraki ankette görüşürüz.';

  @override
  String get ratingGroupVotes => 'Grubun oyları · şimdiye kadar';

  @override
  String ratingVotedOf(int voted, int going) {
    return '$voted/$going kişi oy verdi';
  }

  @override
  String ratingAverageLabel(String average, int count) {
    return 'Ortalama $average yıldız, $count değerlendirme';
  }

  @override
  String ratingDistRow(int stars, int count) {
    return '$stars yıldız: $count';
  }

  @override
  String ratingPlaceScore(String place) {
    return '$place · tüm değerlendirmeler';
  }

  @override
  String get ratingOk => 'Tamam';

  @override
  String get ratingChangeMine => 'Oyumu değiştir';

  @override
  String get ratingChange => 'Değiştir';

  @override
  String ratingCardMine(String place, String label) {
    return '$place için “$label” dedin';
  }

  @override
  String get ratingCardNotWent => 'Bugün gitmedin';

  @override
  String get notifRating => 'Öğle sonrası değerlendirme';

  @override
  String get notifRatingHint => 'Dışarı çıkılan günlerde, öğleden sonra';

  @override
  String get errorNotRateable => 'Bu gün değerlendirilemez.';

  @override
  String historyReasons(String reasons) {
    return 'Nedenler: $reasons';
  }

  @override
  String get profileSaved => 'Profilin güncellendi.';

  @override
  String get editProfileTitle => 'Profili düzenle';

  @override
  String get editProfileHint =>
      'Tüm gruplarında bu ad ve fotoğrafla görünürsün.';

  @override
  String get weatherSettingsIntro =>
      'Kötü hava günlerinde eşitlikte yemekhane kazanır ve listeye yalnızca yakın yerler girer. Öğle saatinin tahmini bu eşiklerden birini geçerse gün kötü hava sayılır.';

  @override
  String get weatherSettingsCold => 'Soğuk';

  @override
  String get weatherSettingsColdHint => 'Hissedilen bunun altındaysa';

  @override
  String get weatherSettingsHot => 'Sıcak';

  @override
  String get weatherSettingsHotHint => 'Hissedilen bunun üstündeyse';

  @override
  String get weatherSettingsRain => 'Yağış';

  @override
  String get weatherSettingsRainHint => 'Saatte en az bu kadar yağarsa';

  @override
  String weatherSettingsRainValue(String mm) {
    return '$mm mm';
  }

  @override
  String get weatherSettingsWalk => 'Yürüme sınırı';

  @override
  String get weatherSettingsWalkHint => 'Kötü havada en fazla';

  @override
  String weatherSettingsWalkValue(int minutes) {
    return '$minutes dk';
  }

  @override
  String weatherSettingsLower(String label) {
    return '$label değerini azalt';
  }

  @override
  String weatherSettingsRaise(String label) {
    return '$label değerini artır';
  }

  @override
  String get weatherSettingsFootnote =>
      'Kar her zaman kötü hava sayılır. Değişiklik bir sonraki hava kontrolünden itibaren geçerli olur.';

  @override
  String get holidaysIntro =>
      'Resmî tatillerde anket otomatik açılmaz. Ofisin o gün açıksa anketi yine de açabilirsin. Ofisin kapalı olduğu başka günleri de ekleyebilirsin.';

  @override
  String get holidaysUpcoming => 'YAKLAŞAN TATİLLER';

  @override
  String get holidaysNone =>
      'Önümüzdeki 12 ayda iş günlerine denk gelen tatil yok.';

  @override
  String holidaysMetaOpen(String dates) {
    return '$dates · anket açılacak';
  }

  @override
  String holidaysMetaSkipped(String dates) {
    return '$dates · anket yok';
  }

  @override
  String holidaysMetaClosed(String dates) {
    return '$dates · grup için kapalı';
  }

  @override
  String get holidaysClosedDefault => 'Ofis kapalı';

  @override
  String holidaysOpenPoll(String name) {
    return '$name günü anketi aç';
  }

  @override
  String holidaysRemove(String name) {
    return '$name gününü kaldır';
  }

  @override
  String get holidaysSwitchHint =>
      'Anahtar açıksa o gün anket her zamanki gibi açılır.';

  @override
  String get holidaysAddClosed => 'Ofisin kapalı olduğu gün ekle';

  @override
  String get holidaysPickDate => 'Ofisin kapalı olduğu gün';

  @override
  String get holidaysNoteLabel => 'Neden kapalı?';

  @override
  String get holidaysNoteHint => 'ör. Ofis taşınması (isteğe bağlı)';

  @override
  String get holidaysOpened => 'O gün anket açılacak.';

  @override
  String get holidaysSkipped => 'O gün anket açılmayacak.';

  @override
  String get holidaysRemoved => 'Kaldırıldı. O gün anket açılır.';

  @override
  String get holidaysClosedAdded =>
      'Eklendi. O gün bu grup için anket açılmaz.';

  @override
  String get errorDateInPast => 'Geçmiş bir gün seçilemez.';

  @override
  String get errorWeatherSettings => 'Bu değerler geçerli değil.';

  @override
  String get placeStatDrive => 'araba';

  @override
  String get placeFieldDrive => 'Araba süresi';

  @override
  String get placeDriveLess => 'Araba süresini bir dakika azalt';

  @override
  String get placeDriveMore => 'Araba süresini bir dakika artır';

  @override
  String get placeFieldTravelMode => 'Nasıl gidilir';

  @override
  String get placeTravelAuto => 'Otomatik';

  @override
  String get placeTravelWalk => 'Yürüyerek';

  @override
  String get placeTravelDrive => 'Arabayla';

  @override
  String get placeTravelAutoHint =>
      'Yürüme sınırından uzaksa arabayla gidilir.';

  @override
  String get placeTravelWalkHint =>
      'Uzak olsa da hep yürünür (ör. park yeri yoksa).';

  @override
  String get placeTravelDriveHint => 'Yakın olsa da hep arabayla gidilir.';

  @override
  String get placeFactDrive => 'araba';

  @override
  String get travelByCar => 'Arabayla';

  @override
  String travelDriveMinutes(int minutes) {
    return '$minutes dk araba';
  }

  @override
  String get settingsTravelRow => 'Ulaşım';

  @override
  String settingsTravelValue(int walk, int drive) {
    return '$walk dk yürüyüş · $drive dk araba';
  }

  @override
  String get travelSettingsIntro =>
      'Yürüme sınırına kadar olan yerlere yürünür, daha uzaklara arabayla gidilir. Bir mekânın düzenleme ekranından hep yürüyerek ya da hep arabayla gidilecek şekilde sabitlenebilir.';

  @override
  String get travelSettingsWalk => 'Yürüme sınırı';

  @override
  String get travelSettingsWalkHint => 'Daha uzağa arabayla';

  @override
  String get travelSettingsDrive => 'Araba sınırı';

  @override
  String get travelSettingsDriveHint => 'Listeye girmek için en fazla';

  @override
  String get travelSettingsFootnote =>
      'Araba sınırını aşan yerler listeye kendiliğinden girmez ama önerilebilir. Kötü havada yalnızca yürünen yerler kısıtlanır (Kötü hava eşiği); arabayla gidilenler listede kalır.';

  @override
  String get errorTravelSettings => 'Bu değerler geçerli değil.';

  @override
  String get refreshing => 'Yenileniyor';

  @override
  String get offlineLabel => 'Çevrimdışı ·';

  @override
  String offlinePending(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count değişiklik bağlanınca gönderilecek',
      zero: 'Son bilinen durum gösteriliyor',
    );
    return '$_temp0';
  }

  @override
  String get notSynced => 'Senkronize edilmedi';

  @override
  String pillLastSync(String time) {
    return '· son güncelleme $time';
  }

  @override
  String get offlineNeedsConnection =>
      'Çevrimdışısın. Bunun için bağlantı gerekiyor.';

  @override
  String get deleteAccount => 'Hesabı sil';

  @override
  String get deleteAccountHint => 'Profilin ve oyların silinir';

  @override
  String get deleteAccountHandOverTitle => 'Önce yöneticiliği devret';

  @override
  String get deleteAccountHandOverBody =>
      'Bu grupların tek yöneticisi sensin. Hesabını silmeden önce her biri için yeni bir yönetici seç ya da grubu sil.';

  @override
  String get deleteAccountTitle => 'Hesabın silinsin mi?';

  @override
  String get deleteAccountPersonal =>
      'Profilin, fotoğrafın, oyların ve değerlendirmelerin silinir';

  @override
  String get deleteAccountShared =>
      'Tüm gruplarından ayrılırsın; grupların geçmişi, eklediğin mekânlar ve menüler kalır';

  @override
  String deleteAccountSoloGroups(String names) {
    return 'Yalnız olduğun gruplar da silinir: $names';
  }

  @override
  String get deleteAccountWord => 'SİL';

  @override
  String deleteAccountTypeWord(String word) {
    return 'Onaylamak için $word yaz';
  }

  @override
  String get deleteAccountConfirm => 'Hesabımı kalıcı olarak sil';

  @override
  String get errorAccountLastAdmin =>
      'Hesabını silmeden önce tek yöneticisi olduğun gruplara yeni bir yönetici seç.';

  @override
  String get privacyPolicy => 'Gizlilik politikası';

  @override
  String get support => 'Destek';

  @override
  String get feedbackRow => 'Geri bildirim gönder';

  @override
  String get feedbackRowHint => 'Hata, öneri veya aklına takılan bir şey';

  @override
  String get feedbackTitle => 'Geri bildirim';

  @override
  String get feedbackIntro =>
      'Lunchly’nin test sürümündesin. Takıldığın, garip bulduğun ya da daha iyi olabilecek her şeyi yaz. Küçük şeyler de işe yarar.';

  @override
  String get feedbackKindHeading => 'NE HAKKINDA?';

  @override
  String get feedbackKindBug => 'Hata';

  @override
  String get feedbackKindIdea => 'Öneri';

  @override
  String get feedbackKindOther => 'Diğer';

  @override
  String get feedbackMessageHeading => 'ANLAT';

  @override
  String get feedbackHintBug => 'Ne yaptın, ne bekliyordun, ne oldu?';

  @override
  String get feedbackHintIdea => 'Neyi, nasıl isterdin?';

  @override
  String get feedbackHintOther => 'Aklındakini yaz.';

  @override
  String get feedbackScreenshotHeading => 'EKRAN GÖRÜNTÜSÜ · İSTEĞE BAĞLI';

  @override
  String get feedbackCapturePrevious => 'Önceki ekranı al';

  @override
  String get feedbackPickGallery => 'Galeriden seç';

  @override
  String get feedbackShotPrevious => 'Önceki ekran';

  @override
  String get feedbackShotGallery => 'Galeriden';

  @override
  String feedbackMarks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count işaret eklendi',
      zero: 'İşaret yok',
    );
    return '$_temp0';
  }

  @override
  String get feedbackEditMarks => 'İşaretlemeyi düzenle';

  @override
  String get feedbackRemoveShot => 'Ekran görüntüsünü kaldır';

  @override
  String get feedbackSentWith => 'Seninle birlikte gönderilenler';

  @override
  String get feedbackInfoName => 'Ad';

  @override
  String get feedbackInfoGroup => 'Grup';

  @override
  String get feedbackInfoVersion => 'Sürüm';

  @override
  String get feedbackInfoDevice => 'Cihaz';

  @override
  String get feedbackSend => 'Gönder';

  @override
  String get feedbackNeedText => 'Önce birkaç kelime yaz.';

  @override
  String get feedbackOffline =>
      'Gönderilemedi. İnternet bağlantını kontrol edip tekrar dene. Yazdıkların silinmedi.';

  @override
  String get feedbackThanksTitle => 'Teşekkürler!';

  @override
  String get feedbackThanksBody =>
      'Geri bildirimin geliştiriciye ulaştı. Her biri tek tek okunuyor.';

  @override
  String get feedbackBackToToday => 'Bugün’e dön';

  @override
  String get feedbackAnother => 'Bir tane daha yaz';

  @override
  String get feedbackDiscardTitle => 'Geri bildirimden vazgeçilsin mi?';

  @override
  String get feedbackDiscardBody => 'Yazdıkların ve eklediğin görüntü silinir.';

  @override
  String get feedbackDiscard => 'Vazgeç';

  @override
  String get feedbackAnnotateTitle => 'Sorunu işaretle';

  @override
  String get feedbackAnnotateDone => 'Bitti';

  @override
  String get feedbackUndoStroke => 'Son çizgiyi geri al';

  @override
  String get feedbackPenOrange => 'Turuncu kalem';

  @override
  String get feedbackPenYellow => 'Sarı fosforlu kalem';

  @override
  String get feedbackPenWhite => 'Beyaz kalem';

  @override
  String get feedbackPenBlack => 'Siyah kalem';

  @override
  String get errorFeedbackRateLimited =>
      'Bugün çok fazla geri bildirim gönderdin. Yarın tekrar dene.';

  @override
  String get peopleOpenHint => 'Kimlerin oy verdiğini gör';

  @override
  String get peopleEyebrow => 'BUGÜN';

  @override
  String get peopleTitle => 'Kimler var?';

  @override
  String peopleSummary(int voted, int waiting, int away) {
    return '$voted oy verdi · $waiting bekleniyor · $away katılmıyor';
  }

  @override
  String peopleVotedHeading(int count) {
    return 'OY VERDİ · $count';
  }

  @override
  String peopleWaitingHeading(int count) {
    return 'HENÜZ OY VERMEDİ · $count';
  }

  @override
  String peopleAwayHeading(int count) {
    return 'BUGÜN KATILMIYOR · $count';
  }

  @override
  String get peopleWaiting => 'Bekleniyor';

  @override
  String get peopleYouWaiting => 'Oy vermedin';

  @override
  String get peopleFootOpen =>
      'Oylar grupta herkese açık. Anket kapanana kadar değişebilir.';

  @override
  String get peopleFootClosed => 'Anket kapandı; bunlar son oylar.';

  @override
  String get nudgeButton => 'Bekleyenleri dürt';

  @override
  String nudgeHintOpen(int count) {
    return '$count kişiye senin adınla bildirim gider. Her ankette bir kez.';
  }

  @override
  String nudgeHintLater(int minutes, String time) {
    return 'Anketin son $minutes dakikasında açılır · $time. Her ankette bir kez.';
  }

  @override
  String nudgeNotYet(int minutes) {
    return 'Dürtme anketin son $minutes dakikasında açılır.';
  }

  @override
  String nudgeSent(int count) {
    return '$count kişiye bildirim gitti.';
  }

  @override
  String nudgedByMe(String time) {
    return 'Bekleyenleri sen dürttün · $time';
  }

  @override
  String nudgedBy(String name, String time) {
    return '$name bekleyenleri dürttü · $time';
  }

  @override
  String get tourSkip => 'Geç';

  @override
  String get tourLater => 'Sonra';

  @override
  String get tourMoreNews => 'Diğer yenilikler';

  @override
  String tourPage(int page, int total) {
    return 'Sayfa $page / $total';
  }

  @override
  String get tourArtCarSeats =>
      'Üstten araba: şoför ve iki yolcu yerinde, iki koltuk boş';

  @override
  String get tourArtCarProfile => 'Profilde araba: 5 koltuk seçili';

  @override
  String get tourArtDriver => 'ŞOFÖR';

  @override
  String get tourArtDriverSince => '9 gündür almadı';

  @override
  String get tourArtFreeSeats => 'BOŞ KOLTUK';

  @override
  String get tourArtTapToSit => 'Dokun, otur';

  @override
  String get tourArtProfile => 'Profil';

  @override
  String get tourArtCar => 'Araba';

  @override
  String get tourArtNoCar => 'Yok';

  @override
  String get tourArtSeatsHint =>
      'Sürücü dahil koltuk sayısı · tüm gruplarında geçerli';

  @override
  String get carsOffTipTitle => 'Arabayla gidiyorsunuz';

  @override
  String get carsOffTipBody =>
      'Kimin araba alacağını Lunchly sırayla seçebilir, herkes koltuğunu seçer.';

  @override
  String get carsOffTipOpen => 'Ulaşım’da aç';

  @override
  String get carsOffTipDismiss => 'Bir daha gösterme';

  @override
  String get placesImportSection => 'DİĞER GRUPLARINDAN';

  @override
  String placesImportMissing(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tanesi bu listede yok',
      zero: 'hepsi bu listede',
    );
    return '$_temp0';
  }

  @override
  String get placesImportPick => 'Seç';

  @override
  String placesImportPickLabel(String group) {
    return '$group grubundan mekân seç';
  }

  @override
  String get placesImportTitle => 'Diğer gruptan ekle';

  @override
  String placesImportSubtitle(String group) {
    return '$group listesine';
  }

  @override
  String get placesImportSourcesLabel => 'Kaynak grup';

  @override
  String get placesImportSameOfficeTitle => 'Ofisler aynı yerde';

  @override
  String get placesImportSameOfficeBody =>
      'Yürüme ve araç süreleri olduğu gibi gelir.';

  @override
  String placesImportFarOfficeTitle(String distance) {
    return 'Bu grubun ofisi $distance uzakta';
  }

  @override
  String get placesImportOtherOfficeTitle => 'Süreler yeniden hesaplanacak';

  @override
  String get placesImportFarOfficeBody =>
      'Yürüme ve araç süreleri bu grubun ofisine göre yeniden hesaplanır.';

  @override
  String placesImportSelected(int selected, int total) {
    return '$selected / $total seçili';
  }

  @override
  String get placesImportSelectAll => 'Tümünü seç';

  @override
  String get placesImportSelectNone => 'Hiçbirini seçme';

  @override
  String get placesImportInList => 'Listede';

  @override
  String get placesImportManual => 'elle eklendi';

  @override
  String get placesImportFootnote =>
      'Notlar, puanlar ve gidiş geçmişi aktarılmaz. Arşivdeki mekânlar listelenmez.';

  @override
  String placesImportCta(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count mekânı ekle',
      one: '1 mekânı ekle',
    );
    return '$_temp0';
  }

  @override
  String get placesImportChooseCta => 'Mekân seç';

  @override
  String get placesImportChooseFirst => 'Önce en az bir mekân seç.';

  @override
  String placesImportAdded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count mekân eklendi.',
      one: '1 mekân eklendi.',
    );
    return '$_temp0';
  }

  @override
  String placesImportSkipped(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tanesi zaten listedeydi.',
      one: '1 tanesi zaten listedeydi.',
    );
    return '$_temp0';
  }

  @override
  String get placesImportNothingNew => 'Seçtiğin mekânlar zaten listede.';

  @override
  String get placesAddChoiceSearch => 'Google’da ara';

  @override
  String get placesAddChoiceSearchBody => 'Ofisine yakın yeni bir yer bul';

  @override
  String get placesAddChoiceImport => 'Diğer gruplarından al';

  @override
  String get placesAddChoiceImportBody =>
      'Üyesi olduğun gruplardaki mekânları bu listeye kopyala';

  @override
  String get placeBadgeNew => 'Yeni';

  @override
  String get placeTravelPending => 'Süre hesaplanıyor…';

  @override
  String get errorInvalidImport => '1 ile 100 arasında mekân seç.';

  @override
  String get errorPlaceNotFound =>
      'Seçtiğin mekânlardan biri artık yok ya da arşivlendi. Listeyi yenileyip tekrar dene.';

  @override
  String get sourceManual => 'Yönetici seçti';

  @override
  String sourcePickedBy(String name) {
    return '$name seçti';
  }

  @override
  String get errorInvalidPollTimes =>
      'Anket bugün açılıp gece yarısından önce kapanmalı ve en az 5 dakika sürmeli.';

  @override
  String get errorInvalidPlacePicks => '2 ile 20 arasında mekân seç.';

  @override
  String get errorPollExists => 'Bugün bu grupta zaten bir anket var.';

  @override
  String get errorPollNotOpenYet => 'Anket henüz açılmadı.';

  @override
  String get errorPollAlreadyOpen => 'Anket açıldı; artık iptal edilemez.';

  @override
  String get errorNudgeNotYet => 'Dürtme anketin son dakikalarında açılır.';

  @override
  String get errorNudgeAlreadySent => 'Bu ankette bekleyenler zaten dürtüldü.';

  @override
  String get errorNobodyWaiting => 'Oy bekleyen kimse kalmadı.';

  @override
  String get manualPollsEyebrow => 'Bu grupta anketler elle açılır';

  @override
  String get noPollOpenedTitle => 'Bugün anket açılmadı';

  @override
  String get manualNoPollAdminBody =>
      'Bugün buluşuyorsanız anketi sen aç: menüyü ekle, mekânları seç, süreyi belirle.';

  @override
  String get manualNoPollMemberBody =>
      'Bugün buluşulacaksa yöneticiler anketi açar. Açılınca bildirim gelecek.';

  @override
  String get noPollAdminHint => 'Bugün buluşuyorsanız anketi elle açabilirsin.';

  @override
  String get openPollCta => 'Anket aç';

  @override
  String scheduledEyebrow(String name) {
    return 'Anket açılıyor · $name planladı';
  }

  @override
  String scheduledBody(String time) {
    return 'Açılınca herkese bildirim gelecek. Kapanış saati $time.';
  }

  @override
  String get scheduledPlaces => 'Mekânlar';

  @override
  String get scheduledMenu => 'Menü';

  @override
  String get scheduledMenuAdded => 'Eklendi';

  @override
  String get scheduledMenuMissing => 'Eklenmedi';

  @override
  String get scheduledCancel => 'Anketi iptal et';

  @override
  String get scheduledCancelTitle => 'Anket iptal edilsin mi?';

  @override
  String get scheduledCancelBody =>
      'Planlanan anket silinir ve kimseye bildirim gitmez. Bugün yeniden açabilirsin.';

  @override
  String get scheduledCancelConfirm => 'İptal et';

  @override
  String get scheduledCancelledToast => 'Anket iptal edildi.';

  @override
  String get pollOpenedToast => 'Anket açıldı. Herkese bildirim gidiyor.';

  @override
  String pollScheduledToast(String time) {
    return 'Anket planlandı. Saat $time olunca herkese bildirim gidecek.';
  }

  @override
  String get offDayHolidayTitle => 'Bugün resmî tatil';

  @override
  String offDayHolidayBody(String name) {
    return '$name günü anket otomatik açılmaz. Ofis açıksa yine de anket açabilirsin.';
  }

  @override
  String get offDayNotPollDayTitle => 'Bugün anket günü değil';

  @override
  String offDayNotPollDayBody(String group) {
    return '$group grubunun anketi bugün otomatik açılmaz. Bugün buluşuyorsanız yine de anket açabilirsin.';
  }

  @override
  String get offDayGo => 'Yine de anket aç';

  @override
  String get openPollTitle => 'Anket aç';

  @override
  String openPollProgress(int step, int total) {
    return 'Adım $step/$total';
  }

  @override
  String get openPollStepMenu => 'Menü';

  @override
  String get openPollStepPlaces => 'Mekânlar';

  @override
  String get openPollStepTime => 'Saat';

  @override
  String get openPollMenuTitle => 'Yemekhane menüsü';

  @override
  String get openPollMenuBody =>
      'İlk adımda herkes yemekhane mi dışarı mı diye oy verir. Menüyü görmek kararı kolaylaştırır.';

  @override
  String get openPollAddMenu => 'Menüyü ekle';

  @override
  String get openPollAddMenuHint =>
      'Instagram hikâyesinin ekran görüntüsünden okunur ya da elle yazılır';

  @override
  String get openPollMenuAdded => 'Bugünün menüsü eklendi';

  @override
  String get openPollMenuChange => 'Değiştir';

  @override
  String get openPollMenuLater =>
      'Menüyü sonra da ekleyebilirsin; anket açıkken Bugün ekranından eklenir.';

  @override
  String get openPollSkipMenu => 'Menüsüz devam et';

  @override
  String get openPollPlacesTitle => 'Hangi mekânlar oylansın?';

  @override
  String get openPollPlacesBody =>
      'Dışarı çıkılırsa ikinci adımda bu listeden seçilecek.';

  @override
  String get openPollModeApp => 'Uygulama seçsin';

  @override
  String get openPollModePick => 'Ben seçeyim';

  @override
  String get openPollAppPicksTitle => 'Her günkü gibi bir liste hazırlanır';

  @override
  String get openPollSlotFavourites => 'Favoriler';

  @override
  String get openPollSlotFavouritesBody => 'En çok yıldız alanlar';

  @override
  String get openPollSlotRotation => 'Uzun süredir gidilmeyenler';

  @override
  String get openPollSlotRotationBody => 'Bir süredir uğranmayan yerler';

  @override
  String get openPollSlotDiscovery => 'Keşif';

  @override
  String get openPollSlotDiscoveryBody => 'Henüz hiç gidilmemiş bir yer';

  @override
  String get openPollAppPicksNote =>
      'Hava kötüyse uzak yürüme mesafesindekiler çıkarılır. Üyeler yine günde bir yer önerebilir.';

  @override
  String openPollPickedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count mekân seçili',
      zero: 'Mekân seçilmedi',
    );
    return '$_temp0';
  }

  @override
  String openPollPickMin(int count) {
    return 'en az $count';
  }

  @override
  String get openPollPickAtLeast => 'En az 2 mekân seç.';

  @override
  String openPollPickAtMost(int count) {
    return 'En fazla $count mekân seçebilirsin.';
  }

  @override
  String get openPollNotEnoughPlaces =>
      'Listede en az 2 mekân olmalı. Önce Mekânlar\'dan ekle ya da uygulama seçsin.';

  @override
  String get openPollPickNote =>
      'Seçtiğin yerler kötü havada da listede kalır. Üyeler yine günde bir yer önerebilir.';

  @override
  String get openPollTimesTitle => 'Ne zaman açılsın?';

  @override
  String get openPollTimesBody => 'Anket bitiş saatinde kendiliğinden kapanır.';

  @override
  String get openPollStart => 'Başlangıç';

  @override
  String openPollStartNow(String time) {
    return 'Şimdi · $time';
  }

  @override
  String get openPollStartLater => 'Saat seç';

  @override
  String get openPollToday => 'Bugün';

  @override
  String get openPollStartEarlier => 'Başlangıcı 5 dakika erkene al';

  @override
  String get openPollStartLaterBy5 => 'Başlangıcı 5 dakika ileri al';

  @override
  String get openPollStartTooEarly =>
      'Başlangıç en erken 5 dakika sonra olabilir.';

  @override
  String get openPollEnd => 'Bitiş';

  @override
  String openPollStaysOpen(String duration) {
    return '$duration açık kalır';
  }

  @override
  String get openPollEndEarlier => 'Bitişi 5 dakika erkene al';

  @override
  String get openPollEndLater => 'Bitişi 5 dakika ileri al';

  @override
  String get openPollMinLength => 'Anket en az 5 dakika açık kalmalı.';

  @override
  String get openPollCloseBeforeMidnight =>
      'Anket gece yarısından önce kapanmalı.';

  @override
  String get openPollQuickLength => 'Hızlı süre';

  @override
  String openPollPlusMinutes(int minutes) {
    return '+$minutes dk';
  }

  @override
  String openPollSummaryMenu(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Eklendi · $count yemek',
      zero: 'Eklendi',
    );
    return '$_temp0';
  }

  @override
  String get openPollSummaryApp => 'Uygulama seçecek';

  @override
  String openPollSummaryPicked(int count) {
    return '$count mekân seçildi';
  }

  @override
  String get openPollSummaryVoting => 'Oylama';

  @override
  String get openPollNowNote => 'Anket hemen açılır ve herkese bildirim gider.';

  @override
  String get openPollLaterNote =>
      'Başlangıç saatinde herkese bildirim gider, sana da. O saate kadar oy verilemez.';

  @override
  String get openPollNowCta => 'Anketi şimdi aç';

  @override
  String openPollScheduleCta(String time) {
    return 'Anketi planla · $time';
  }

  @override
  String get autoPollsLabel => 'Her gün otomatik aç';

  @override
  String get autoPollsOnHint =>
      'Anket iş günlerinde saatinde kendiliğinden açılır.';

  @override
  String get autoPollsOffHint =>
      'Kapalı: anketi yöneticiler gerektiğinde açar.';

  @override
  String get manualPollsCreateNote =>
      'Anket saatleri ve günleri sorulmaz. Buluştuğunuz günlerde yöneticiler Bugün ekranından anketi açar; saatini o an seçerler.';

  @override
  String get settingsPollTimesManual => 'Elle açılır';

  @override
  String get whatsNewTitle => 'Yenilikler';

  @override
  String whatsNewSubtitleOne(String version, String build) {
    return 'Sürüm $version ($build) ile gelenler';
  }

  @override
  String whatsNewSubtitleMany(int count) {
    return 'Son açtığından beri $count güncelleme geldi';
  }

  @override
  String get whatsNewOk => 'Tamam';

  @override
  String get whatsNewSeeAll => 'Tüm yenilikleri gör';

  @override
  String get whatsNewInstalled => 'Yüklü';

  @override
  String get whatsNewRowHint => 'Son güncellemelerle gelenler';

  @override
  String get updateRequiredTitle => 'Güncelleme gerekli';

  @override
  String get updateRequiredBody =>
      'Bu Lunchly sürümü artık desteklenmiyor. Oy vermeye devam etmek için uygulamayı güncelle.';

  @override
  String get updateInstalledLabel => 'Yüklü sürüm';

  @override
  String get updateRequiredLabel => 'Gereken';

  @override
  String updateRequiredValue(int build) {
    return 'Derleme $build veya üstü';
  }

  @override
  String get updateButton => 'Güncelle';

  @override
  String get updateReopenHint => 'Güncelledikten sonra Lunchly\'yi yeniden aç.';

  @override
  String get updateOpenFailed =>
      'Güncelleme sayfası açılamadı. TestFlight ya da Google Play\'den güncelle.';

  @override
  String get updateBannerTitle => 'Yeni sürüm hazır';

  @override
  String get updateBannerBody => 'Lunchly\'nin yeni sürümü indirilebilir.';

  @override
  String get updateBannerDismiss => 'Kapat';

  @override
  String get carsHeading => 'ARABALAR';

  @override
  String get carsHint =>
      'Boş bir koltuğa dokun. Seçmezsen şoför “Yola çıkıyoruz” deyince boş bir koltuğa yerleşirsin.';

  @override
  String get carSeatDriver => 'Şoför';

  @override
  String get carSeatAuto => 'OTO';

  @override
  String get carSeatFront => 'Ön yolcu koltuğu';

  @override
  String carsUnseated(String names) {
    return 'Koltuk seçmedi: $names';
  }

  @override
  String get carsUnseatedNote =>
      'Şoför “Yola çıkıyoruz” deyince boş koltuklara yerleşirler.';

  @override
  String get carNotGoing => 'Bugün gelmiyorum';

  @override
  String get carComingBack => 'Ben de geliyorum';

  @override
  String get carNotGoingNote =>
      'Gelenler listesinden çıktın; koltuğun boşaldı.';

  @override
  String get carDepart => 'Yola çıkıyoruz';

  @override
  String carDeparted(String name, String time) {
    return '$name “Yola çıkıyoruz” dedi · $time';
  }

  @override
  String carDepartedYou(String time) {
    return '“Yola çıkıyoruz” dedin · $time';
  }

  @override
  String carDepartPlaced(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count kişi boş koltuklara yerleştirildi.',
      zero: 'Herkesin koltuğu vardı.',
    );
    return '$_temp0';
  }

  @override
  String get driverBannerTitle => 'Bugün arabayı sen alıyorsun';

  @override
  String get driverReasonNever => 'Sıra sendeydi: daha önce hiç almamıştın.';

  @override
  String driverReasonDays(int days) {
    return 'Sıra sendeydi: en son $days gün önce aldın.';
  }

  @override
  String get driverReasonFewest => 'Sıra sendeydi: en az sen almışsın.';

  @override
  String get driverReasonRandom => 'Kurayla seçildin.';

  @override
  String get carReasonNever => 'Seçildi: hiç araba almamıştı';

  @override
  String carReasonDays(int days) {
    return 'Seçildi: en son $days gün önce aldı';
  }

  @override
  String get carReasonFewest => 'Seçildi: en az o almış';

  @override
  String get carReasonRandom => 'Seçildi: kurayla';

  @override
  String get driverDrop => 'Bugün alamam';

  @override
  String get dropSheetTitle => 'Bugün arabayı alamıyor musun?';

  @override
  String get dropSheetConfirm => 'Evet, bugün alamam';

  @override
  String get carFallbackTitle => 'Arabalar yetmedi';

  @override
  String carFallbackBody(String place, int going, int seats) {
    return '$place kazandı ama $going kişiye $seats koltuk vardı. Kural gereği yemekhane seçildi.';
  }

  @override
  String get carFallbackBodyShort =>
      'Gelenlere yetecek araba yoktu. Kural gereği yemekhane seçildi.';

  @override
  String get carWarnTitle => 'Koltuklar yetmiyor';

  @override
  String carWarnBody(int going, int seats) {
    return '$going kişi uygun dedi, gelenlerin arabalarında $seats koltuk var. Böyle kapanırsa yemekhane seçilir.';
  }

  @override
  String get carWarnAdd => 'Arabamı ekle';

  @override
  String get profileCar => 'Araba';

  @override
  String get profileCarNone => 'Arabam yok';

  @override
  String profileCarSeats(int seats) {
    return '$seats koltuk';
  }

  @override
  String profileCarAwayToday(int seats) {
    return '$seats koltuk · bugün arabasız';
  }

  @override
  String get carSheetTitle => 'Araba';

  @override
  String get carHave => 'Arabam var';

  @override
  String get carHaveBody =>
      'Tüm gruplarında geçerli. Arabayla gidilen günlerde şoförler bu bilgiyle seçilir.';

  @override
  String get carSeatsLabel => 'KOLTUK SAYISI · SÜRÜCÜ DAHİL';

  @override
  String get carNoCarToday => 'Bugün arabam yok';

  @override
  String get carNoCarTodayBody =>
      'Sadece bugün için; yarın kendiliğinden kapanır. Bugün şoför seçildiysen sıradaki kişi seçilir.';

  @override
  String get carSave => 'Kaydet';

  @override
  String get carSeatsSetting => 'Araba ve koltuk seçimi';

  @override
  String get carSeatsSettingBody =>
      'Arabayla gidilen günlerde şoförleri uygulama seçer, herkes sonuç ekranından koltuğunu seçer.';

  @override
  String get errorSeatTaken => 'Bu koltuk az önce doldu. Başka bir koltuk seç.';

  @override
  String get errorSeatNotFound =>
      'Bu koltuk artık yok; arabalar değişmiş olabilir.';

  @override
  String get errorPollNotDrive => 'Bugün arabayla gidilmiyor.';

  @override
  String get errorAlreadyDriving => 'Şoför sensin; koltuğun sabit.';

  @override
  String get errorNotDriving =>
      'Bunu sadece şoförler ve yöneticiler yapabilir.';

  @override
  String get errorInvalidCarSeats => 'Koltuk sayısı 2, 4, 5 ya da 7 olmalı.';

  @override
  String get resultDriveEyebrow => 'BUGÜN DIŞARIDAYIZ · ARABAYLA';

  @override
  String carDriveMinutes(int minutes) {
    return 'Arabayla $minutes dk';
  }

  @override
  String carOf(String owner) {
    return '$owner arabası';
  }

  @override
  String get carOfYou => 'Senin araban';

  @override
  String carsGoingLine(int going, int seats) {
    return '$going kişi geliyor · $seats koltuk';
  }

  @override
  String get carLegendFree => 'Boş · dokun, otur';

  @override
  String get carLegendMine => 'Senin koltuğun';

  @override
  String get carSeatMiddle => 'Orta koltuk';

  @override
  String get carSeatBack => 'Arka koltuk';

  @override
  String get carSeatDriverSeat => 'Şoför koltuğu';

  @override
  String carSeatAria(String seat, String who) {
    return '$seat, $who';
  }

  @override
  String get carSeatAriaFree => 'boş';

  @override
  String get carSeatAriaMine => 'senin';

  @override
  String carDriverStatus(int passengers, int free) {
    return 'Arabanda $passengers kişi var, $free koltuk boş. Herkes hazır olunca “Yola çıkıyoruz” de.';
  }

  @override
  String get carDriverFull =>
      'Araban dolu. Herkes hazır olunca “Yola çıkıyoruz” de.';

  @override
  String carDepartedAuto(String names) {
    return 'Koltuk seçmeyen $names boş koltuklara yerleştirildi.';
  }

  @override
  String dropSheetSeats(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Arabandaki $count kişinin koltuğu boşalır; yeniden seçmeleri için bildirim gider.',
      one: 'Arabandaki 1 kişinin koltuğu boşalır; yeniden seçmesi için bildirim gider.',
    );
    return '$_temp0';
  }

  @override
  String get dropSheetNext =>
      'Koltuklar yetmezse sıradaki kişi seçilir; araba alabilecek kimse yoksa bugün yemekhaneye dönülür.';

  @override
  String get dropSheetStay =>
      'Sen gelmeye devam ediyorsun; istersen boş bir koltuğa geçebilirsin.';

  @override
  String get awayByDefault => 'Genelde katılmıyorum';

  @override
  String get awayByDefaultHintOff =>
      'İzleyici ol: anket ve dürtme bildirimi gelmez, oy sayımına girmezsin';

  @override
  String get awayByDefaultHintOn =>
      'Her gün katılmıyor sayılırsın. Oy verdiğin gün katılırsın. Sonuç bildirimi gelir.';

  @override
  String get awayByDefaultOnToast =>
      'İzleyici oldun. Oy verdiğin gün katılmış sayılırsın.';

  @override
  String get awayByDefaultOnVotedToast =>
      'İzleyici oldun. Bugün oy verdiğin için bugün katılıyorsun.';

  @override
  String get awayByDefaultOffToast => 'Artık her gün katılıyor sayılırsın.';

  @override
  String get joiningToday => 'Bugün katılıyorum';

  @override
  String get joiningTodayHint => 'Yarın yine izleyici olursun';

  @override
  String get watcherBannerTitle => 'Bu grupta izleyicisin';

  @override
  String get watcherBannerBody =>
      'Her gün katılmıyor sayılırsın: oy sayımına girmezsin, hatırlatma ve dürtme gelmez. Oy verirsen bugün katılmış olursun.';

  @override
  String get watcherJoinedTitle => 'Bugün katılıyorsun';

  @override
  String get watcherJoinedBody => 'Yarın yine izleyici olursun.';

  @override
  String get watcherJoinedToast =>
      'Bugün katılıyorsun. Yarın yine izleyici olursun.';

  @override
  String get watchingYou => 'Sen izliyorsun';

  @override
  String watchingCount(int count) {
    return '$count izliyor';
  }

  @override
  String peopleWatchingHeading(int count) {
    return 'İZLİYOR · $count';
  }

  @override
  String get peopleWatchingFoot =>
      'Genelde katılmıyorlar. Oy verirlerse o gün katılmış sayılırlar.';

  @override
  String get scheduleLineWatching =>
      'Bu grupta izleyicisin; oy verirsen bugün katılırsın';

  @override
  String get tourArtWatcher => 'Grup sayfası: “Genelde katılmıyorum” açık';

  @override
  String get tourArtWatcherHint => 'Oy verdiğin gün katılırsın';

  @override
  String get tourArtWatcherChip => 'Sen izliyorsun · sonuç yine gelir';

  @override
  String get themesLabel => 'Temalı günler';

  @override
  String get themesOnHint =>
      'Sivas Kongresi gibi özel günlerde listeden güne uygun bir yer de oylanır. Yoksa anket aynı kalır.';

  @override
  String get themesOffHint =>
      'Kapalı: özel günlerde ankete tema mekânı eklenmez.';

  @override
  String themeCardBody(String place) {
    return '$place bugün oylamada.';
  }

  @override
  String get sourceTheme => 'Tema';

  @override
  String sourceThemeNamed(String name) {
    return 'Tema · $name';
  }

  @override
  String sourceThemeCuisine(String cuisine) {
    return 'Tema · $cuisine mutfağı';
  }

  @override
  String get themeVegetarian => 'Vejetaryen';

  @override
  String get placesFilterNoCuisine => 'Tema mutfağı yok';

  @override
  String get placeFieldThemeCuisine => 'Tema mutfağı';

  @override
  String get themeCuisineAdd => 'Ekle';

  @override
  String get themeCuisineAddLabel => 'Tema mutfağı ekle';

  @override
  String get themeCuisineChange => 'Değiştir';

  @override
  String get themeCuisineChangeLabel => 'Tema mutfaklarını değiştir';

  @override
  String themeCuisineRemove(String cuisine) {
    return '$cuisine mutfağını kaldır';
  }

  @override
  String themeCuisineSheetHint(int max) {
    return 'Bu mekâna uyan en fazla $max mutfak seç.';
  }

  @override
  String themeCuisineSheetFull(int max) {
    return '$max mutfak seçtin. Değiştirmek için birini kaldır.';
  }

  @override
  String themeCuisineLimit(int max) {
    return 'En fazla $max mutfak seçebilirsin. Önce birini kaldır.';
  }

  @override
  String get themeCuisineSearch => 'Mutfak veya yemek (ör. mantı)';

  @override
  String get themeCuisineGroupTurkiye => 'TÜRKİYE';

  @override
  String get themeCuisineGroupWorld => 'DÜNYA';

  @override
  String get themeCuisineGroupFood => 'YEMEK TÜRÜ';

  @override
  String themeCuisineNotFound(String query) {
    return '“$query” bulunamadı';
  }

  @override
  String get themeCuisineNotFoundHint =>
      'Bu mutfak için temalı gün yok. İstersen “Mutfak / kategori” alanına yazabilirsin.';

  @override
  String cuisineName(String cuisine) {
    String _temp0 = intl.Intl.selectLogic(cuisine, {
      'adana': 'Adana',
      'afyon': 'Afyon',
      'ankara': 'Ankara',
      'antep': 'Antep',
      'bursa': 'Bursa',
      'edirne': 'Edirne',
      'erzurum': 'Erzurum',
      'eskisehir': 'Eskişehir',
      'hatay': 'Hatay',
      'izmir': 'İzmir',
      'karadeniz': 'Karadeniz',
      'kars': 'Kars',
      'kayseri': 'Kayseri',
      'mersin': 'Mersin',
      'sivas': 'Sivas',
      'tekirdag': 'Tekirdağ',
      'urfa': 'Urfa',
      'van': 'Van',
      'chinese': 'Çin',
      'french': 'Fransız',
      'georgian': 'Gürcü',
      'indian': 'Hint',
      'italian': 'İtalyan',
      'japanese': 'Japon',
      'korean': 'Kore',
      'lebanese': 'Lübnan',
      'mexican': 'Meksika',
      'thai': 'Tay',
      'fish': 'Balık',
      'homeCooking': 'Ev yemekleri',
      'burger': 'Hamburger',
      'pizza': 'Pizza',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String cuisineDishes(String cuisine) {
    String _temp0 = intl.Intl.selectLogic(cuisine, {
      'ankara': 'aspava',
      'bursa': 'iskender',
      'edirne': 'tava ciğer',
      'erzurum': 'cağ kebap, oltu',
      'eskisehir': 'çibörek',
      'hatay': 'antakya',
      'izmir': 'kumru, boyoz',
      'karadeniz': 'trabzon, rize',
      'kayseri': 'mantı',
      'mersin': 'tantuni',
      'van': 'kahvaltı',
      'italian': 'makarna',
      'japanese': 'suşi',
      'mexican': 'taco, burrito',
      'fish': 'deniz ürünleri',
      'homeCooking': 'esnaf lokantası',
      'burger': 'burger',
      'other': '',
    });
    return '$_temp0';
  }
}
