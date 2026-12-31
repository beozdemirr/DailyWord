# Daily Word

[English](README.md)

Seviyene göre (A1–C2) her gün birkaç İngilizce kelime gösteren, ana ekran ve kilit ekranı widget'ları olan çevrimdışı bir iPhone uygulaması.

Kişisel bir öğrenme projesidir, App Store'da yer almaz. Arayüzü Türkçedir.

| Bugün | Kelime | Çengel bulmaca | İstatistik |
| --- | --- | --- | --- |
| <img src="docs/images/today.png" width="160" alt="Şu anki kelimeyi ve günün kelimelerini gösteren Bugün ekranı"> | <img src="docs/images/word.png" width="160" alt="Anlam, telaffuz ve örnek cümlelerin olduğu kelime ekranı"> | <img src="docs/images/crossword.png" width="160" alt="Türkçe ipuçlu, bir İngilizce kelimesi çözülmüş çengel bulmaca"> | <img src="docs/images/stats.png" width="160" alt="Seri ve haftalık grafiğin olduğu istatistik ekranı"> |
| <img src="docs/images/today-dark.png" width="160" alt="Şu anki kelimeyi ve günün kelimelerini gösteren Bugün ekranı, koyu tema"> | <img src="docs/images/word-dark.png" width="160" alt="Anlam, telaffuz ve örnek cümlelerin olduğu kelime ekranı, koyu tema"> | <img src="docs/images/crossword-dark.png" width="160" alt="Türkçe ipuçlu, bir İngilizce kelimesi çözülmüş çengel bulmaca, koyu tema"> | <img src="docs/images/stats-dark.png" width="160" alt="Seri ve haftalık grafiğin olduğu istatistik ekranı, koyu tema"> |

Widget'lar:

| Ana ekran | Ana ekran, koyu | Kilit ekranı |
| --- | --- | --- |
| <img src="docs/images/widget.png" width="160" alt="Ana ekranda orta boy widget"> | <img src="docs/images/widget-dark.png" width="160" alt="Ana ekranda orta boy widget, koyu tema"> | <img src="docs/images/lockscreen.png" width="160" alt="Kelimeyi ve anlamını gösteren dikdörtgen widget'lı kilit ekranı"> |

## Özellikler

- **Günlük kelimeler:** Seçili seviyeden günde 1–10 kelime. Kelime, seçtiğin saatten başlayarak düzenli aralıklarla değişir.
- **Ana ekran widget'ları:** Küçük, orta ve büyük boy. Dokununca o kelime açılır.
- **Kilit ekranı widget'ları:** Dikdörtgen (kelime ve anlamı), dairesel (yalnızca kelime) ve satır içi (kelime ve anlamı tek satırda).
- **Kelime detayı:** Türkçe anlam, IPA, sözcük türü, sesli telaffuz ve çevirisiyle iki örnek cümle.
- **Seviye testi:** Başlangıç seviyesi öneren 18 soru.
- **Aralıklı tekrar:** Öğrenildi olarak işaretlenen kelimeler 1, 3, 7, 14, 30 ve 60 gün arayla yeniden sorulur. Yanlış cevap kelimeyi 1 güne döndürür.
- **Oyunlar:** Doğru anlamı bulma, eşleştirme ve İngilizce ya da Türkçe oynanabilen çengel bulmaca.
- **Arşiv:** Seviyeye ve öğrenme durumuna göre filtrelenebilen bütün kelimeler.
- **İstatistik:** Seri, son 7 günde öğrenilen kelimeler ve oyunlara göre başarı oranı.
- **Tema:** Açık, koyu veya sistem.

Uygulamada 1.000 kelime var:

| A1 | A2 | B1 | B2 | C1 | C2 |
| --- | --- | --- | --- | --- | --- |
| 150 | 200 | 250 | 200 | 120 | 80 |

## Kullanılan teknolojiler

- Swift ve SwiftUI
- WidgetKit ve günlük planı widget'la paylaşmak için App Group
- Öğrenme kayıtları için SwiftData
- İstatistikler için Swift Charts
- Telaffuz için AVFoundation
- Birim testleri için XCTest

Üçüncü taraf paket kullanılmaz.

## Gereksinimler

- Xcode kurulu bir Mac. Proje en son Xcode 27.2 ile derlendi.
- iOS 17.0 veya üzeri
- Gerçek iPhone'a kurmak için Apple hesabı. Ücretsiz hesap yeterlidir.

## Kurulum

### Simülatör

```bash
git clone https://github.com/beozdemirr/DailyWord.git
cd DailyWord
open DailyWord.xcodeproj
```

`DailyWord` şemasını ve bir iPhone simülatörünü seçip Cmd+R'ye bas. İmzalama ayarını değiştirmen gerekmez.

### iPhone

Bundle identifier ve App Group kimlikleri tek bir geliştirici hesabına aittir, bu yüzden kendininkilerle değiştir.

1. Xcode'da **Settings > Accounts** bölümünden Apple hesabını ekle.
2. Projenin **Signing & Capabilities** sekmesinde `DailyWord`, `DailyWordWidgetExtension` ve `DailyWordTests` için kendi takımını seç.
3. Bundle identifier'ları değiştir. Widget'ınki uygulamanınkiyle başlamalıdır:

   | Hedef | Örnek |
   | --- | --- |
   | `DailyWord` | `com.adin.dailyword` |
   | `DailyWordWidgetExtension` | `com.adin.dailyword.widget` |
   | `DailyWordTests` | `com.adin.dailyword.tests` |

4. `group.com.burakdw.dailyword` kimliğini üç dosyada da kendi kimliğinle, örneğin `group.com.adin.dailyword` ile değiştir:
   - `Config/App.entitlements`
   - `Config/Widget.entitlements`
   - `Shared/AppGroup.swift`
5. iPhone'u bağla, telefonda **Ayarlar > Gizlilik ve Güvenlik > Geliştirici Modu**'nu aç ve uygulamayı Xcode'dan çalıştır.
6. iOS uygulamayı engellerse **Ayarlar > Genel > VPN ve Aygıt Yönetimi** bölümünden sertifikana güven.

Widget "Veri yok" gösterirse uygulamayı bir kez aç. Düzelmezse App Group kimliğinin üç dosyada da aynı olduğunu kontrol et.

## Klasör yapısı

```text
DailyWord/          Uygulama ekranları, oyunlar, öğrenme kayıtları ve tema
DailyWordWidget/    Ana ekran ve kilit ekranı widget'ları
Shared/             Uygulama ve widget'ın ortak kodu ve verisi
  Planner.swift     Günlük kelime seçimi ve saatleri
  words.json        Kelime listesi
DailyWordTests/     Birim testleri
Config/             Entitlements dosyaları ve widget'ın Info.plist'i
docs/images/        Ekran görüntüleri
```

## Testler

Xcode'da Cmd+U'ya bas ya da şunu çalıştır:

```bash
xcodebuild test -project DailyWord.xcodeproj -scheme DailyWord -destination 'platform=iOS Simulator,name=iPhone 17'
```

iPhone 17 simülatörün yoksa `xcrun simctl list devices available` çıktısındaki bir adı kullan.

Testler kelime verisini, günlük kelime seçimini, seviye filtresini ve kelime değişim saatlerini kapsar.

## Bilinen sınırlamalar

- Yalnızca iPhone'da ve dikey ekranda çalışır.
- Arayüz ve kelime anlamları yalnızca Türkçedir.
- Öğrenme kayıtları cihazda kalır. Eşitleme veya dışa aktarma yoktur.
- Ücretsiz Apple hesabıyla kurulan uygulama 7 gün sonra sona erer ve Xcode'dan yeniden çalıştırılması gerekir.

## İçerik kaynakları

Kelime listesi, çeviriler ve örnek cümleler Claude ile üretildi, hata içerebilir. Uygulama simgesi Gemini ile üretildi.

## Lisans

[MIT](LICENSE)
