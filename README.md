# Kampüs Sofra

Üniversite yemekhaneleri ile aynı ildeki KYK yurt menülerini tek
ekranda gösteren Flutter uygulaması. Android, iOS ve web'de aynı kodla çalışır.

İlk açılışta il ve üniversite sorulur (sonradan üstteki 🎓 düğmesiyle
değiştirilir). "Konumumla bul" ili ve en yakın kampüsün üniversitesini
otomatik seçer; konum izni sadece bu düğmeye basılınca istenir, konum
cihazdan çıkmaz ve kaydedilmez. İzin vermeyen listeden elle seçer. Şu an desteklenenler:

- **İstanbul:** YTÜ, Boğaziçi, Galatasaray, İstanbul Üniversitesi, İTÜ, Marmara, MSGSÜ
- **Ankara:** ODTÜ, Hacettepe, Gazi, Bilkent
- **Eskişehir:** ESOGÜ
- **İzmir:** Ege
- **Bursa:** Bursa Uludağ
- **Sakarya:** Sakarya Üniversitesi

Diğer iller "ileride eklenecek" olarak görünür.

> Resmi bir uygulama değildir. Menüler üniversitelerin kendi sitelerinden alınır.

<p align="center"><img src="docs/screenshot.png" alt="Kampüs Sofra: açık temada öğle, koyu temada akşam menüsü" width="620"></p>

## Kullan

- **Web:** https://talha24052050.github.io/yemekhane_app/
- **Android:** [Releases](https://github.com/talha24052050/yemekhane_app/releases/latest) sayfasından son `.apk` dosyasını indirip kur. Telefon "bilinmeyen kaynak" uyarısı verirse kurulum için izin ver. Yeni sürümler eskisinin üzerine kurulur.

## Veri nereden geliyor?

```
Üniversite siteleri ──(GitHub Actions, günde 2 kez)──► data/<üni>/<üni>-YYYY-MM.json ─┐
                                                                                     ├─► Uygulama
KYK ve MSGSÜ PDF'leri ──(elle, ayda 1 kez)───────────► data/kyk*/…csv, data/msgsu/…csv ┘
```

| Üniversite | Kaynak | Nasıl çekiliyor |
| --- | --- | --- |
| YTÜ | `sks.yildiz.edu.tr/api/food-menu` | Aylık JSON API, aynen kopyalanır |
| Boğaziçi | `yemekhane.bogazici.edu.tr/tr/json_calendar` | Aylık JSON (takvim sayfasının kullandığı uç), kahvaltı dahil |
| İÜ | `sks.istanbul.edu.tr/meals-by-date` | Gün + öğün başına JSON, kahvaltı dahil |
| GSÜ | `sks.gsu.edu.tr/tr/hizmetlerimiz/yemek-menusu` | Haftalık HTML sayfası |
| İTÜ | `bidb.itu.edu.tr/.../yemek-menu.aspx` | Gün + öğün başına HTML sayfası |
| Marmara | `sks.marmara.edu.tr/yemek` | Haftalık HTML sayfası (hafta içi öğle, vejetaryen menü, kaloriler); geçmiş günler dosyada korunur |
| MSGSÜ | Aylık PDF | Elle CSV'ye çevrilir (site otomatik istekleri engelliyor) |
| ODTÜ | `kafeterya.metu.edu.tr` | Gün başına HTML sayfası (öğle, akşam, vejetaryen ana yemek) |
| Hacettepe | `beslenme.hacettepe.edu.tr` | Gün başına HTML sayfası (kahvaltı, öğle, akşam, vegan, kaloriler) |
| Gazi | `mediko.gazi.edu.tr/.../yemek-listesi` | Birkaç haftalık HTML tablosu (hafta içi öğle; `*` işaretli yemek vejetaryen seçenek) |
| Bilkent | `bais.bilkent.edu.tr/menu` | Haftalık HTML sayfası (fiks öğle ve akşam, vegan seçenek); geçmiş günler dosyada korunur |
| ESOGÜ | `yemekhane.ogu.edu.tr/Menu` | Haftalık HTML sayfaları (standart ve vejetaryen menü, kaloriler) |
| Ege | `sksdb.ege.edu.tr/tr-8417/aylik_yemek_menuleri.html` | Aylık Word (.docx) dosyaları (öğle, akşam, vejetaryen); kahvaltı eski .doc olduğu için yok |
| Bursa Uludağ | `uludag.edu.tr/yemek` | Aylık HTML sekmesi (kahvaltı, öğle, akşam, vejetaryen); geçmiş günler dosyada korunur |
| Sakarya | `menu.sabis.sakarya.edu.tr/Home/GetirGunlukMenu` | Gün başına HTML (öğle, kaloriler; "etsiz" satırından vejetaryen seçenek) |

Eklenemeyenler: **Ankara Üniversitesi** menüyü sadece resim olarak yayınlıyor;
**Anadolu** ve **ESTÜ**'nün menüsü giriş yapmadan görünmüyor.
**DEÜ** (İzmir) ve **Akdeniz** (Antalya) menüyü resim olarak yayınlıyor;
**Selçuk** (Konya) giriş istiyor. Kocaeli, Necmettin Erbakan, KTÜN, İYTE,
İKÇÜ ve Bursa Teknik'in otomatik okunabilir bir menüsü henüz bulunamadı.

Uygulama üniversite sitelerine **doğrudan gitmez**: çoğu tarayıcıdan gelen
isteklere izin vermediği (CORS) için web sürümü çalışmazdı. `tool/sync_menus.py`
hepsini ortak bir JSON biçimine çevirip `data/` klasörüne yazar, uygulama oradan
okur (`raw.githubusercontent.com`). Son başarılı yanıt cihazda saklanır, internet
yoksa o gösterilir.

Yeni üniversite eklemek: `tool/sync_menus.py`'ye bir `fetch_<id>` fonksiyonu,
`SOURCES`'a bir satır, `lib/features/university/university.dart`'a bir
`University` girişi, `tool/fixtures/`'a örnek sayfa ve `tool/test_sync_menus.py`'ye
test (`python3 -m unittest discover -s tool`). Başka ildeki bir okul eklenince o
il listede otomatik açılır.

## Çalıştırma

```bash
flutter pub get
flutter run                          # gerçek veri (GitHub'daki data/ klasörü)
flutter run --dart-define=MOCK=true  # internetsiz sahte veri
flutter run -d chrome                # web
flutter test                         # testler
```

## Yorum, beğeni ve fotoğraflar

Her öğün kartının altında beğeni ve yorum var; yoruma isteğe bağlı fotoğraf
eklenebilir. Veri Supabase'de (`kampus-sofra` projesi, Frankfurt).

- **Hesap yok:** ilk beğeni ya da yorumda arka planda anonim hesap açılır,
  ilk yorumda takma ad sorulur. Sadece okuyan kullanıcı için hesap açılmaz.
- **Güvenlik veritabanında (RLS):** herkes sadece kendi adına yazar, sadece
  kendi yorumunu/fotoğrafını siler. 10 dakikada en fazla 5 yorum.
  Şema: `supabase/migrations/`.
- **Denetim:** 3 farklı kişi şikayet edince yorum otomatik gizlenir (yazan
  kişi görmeye devam eder). Gizlenenleri görmek ve silmek için Supabase
  panelinde SQL Editor:
  ```sql
  select id, source, meal_date, body, photo_path, report_count
  from comments where hidden order by created_at desc;
  delete from comments where id = 123;   -- kalıcı sil
  ```
  Silinen yorumun fotoğrafı Storage → `meal-photos` altında kalır; oradan
  da silinmeli.
- Anonim giriş Supabase panelinde Authentication → Sign In / Providers →
  "Allow anonymous sign-ins" ile açık olmalı.

## Her ay yapılacak iş: KYK ve MSGSÜ menülerini girmek

1. Yeni ayın listesini CSV olarak gir: KYK İstanbul için `data/kyk/kyk-YYYY-MM.csv`,
   diğer illerin KYK'sı için `data/kyk<il>/kyk<il>-YYYY-MM.csv` (Türkçe harfsiz:
   `kykankara`, `kykeskisehir`), MSGSÜ için `data/msgsu/msgsu-YYYY-MM.csv`.
   ```
   tarih,ogun,yemek,kcal
   2026-12-01,kahvalti,Haşlanmış Yumurta,80
   2026-12-01,ogle,Mercimek Çorbası,
   2026-12-01,ogle_vej,Nohut Yemeği,
   2026-12-01,aksam,Etli Kuru Fasulye,390
   ```
   `ogun`: `kahvalti`, `ogle`, `ogle_vej`, `aksam`, `aksam_vej`. KYK'da sadece
   `kahvalti` ve `aksam` kullanılır. `kcal` boş kalabilir.
2. Dosyada `# ORNEK_VERI` satırı varsa uygulama KYK kartında "ÖRNEK VERİ" yazar.
   Gerçek liste girilince bu satırı sil.
3. `main`'e push et. Uygulama bir sonraki açılışta yeni menüyü gösterir;
   yeni sürüm yayınlamaya gerek yok.

İl il KYK listesi CSV'leri (`ankara_kyk_aralik_2026_yemek_listesi.csv` gibi)
tek komutla çevrilir: `python3 tool/kyk_csv_import.py ~/Downloads/*_kyk_*.csv`.
37 ilin Kasım listesi ve Ankara, Eskişehir, Bursa, Nevşehir'in Aralık listesi
bu yolla eklendi.

> **Şu an:** MSGSÜ'nün Aralık listesi ve KYK İzmir/Sakarya'nın Aralık listesi
> henüz girilmedi (Bursa'da sadece 1-5 Aralık var); uygulama o günlerde
> "henüz girilmedi" yazar.

## Otomatik işler (`.github/workflows/`)

| Dosya | Ne yapar | Ne zaman |
| --- | --- | --- |
| `sync-menus.yml` | `tool/sync_menus.py` ile 6 üniversitenin menüsünü `data/`'ya yazar, değiştiyse commit atar (~6 dk) | Her gün 07:17 ve 13:17 (İstanbul), elle de çalıştırılabilir |
| `ci.yml` | `flutter analyze` + `flutter test` | Her PR ve `main` push'u |
| `deploy-web.yml` | Web sürümünü GitHub Pages'e yayınlar | `lib/` veya `web/` değişince |
| `release.yml` | İmzalı APK derleyip Releases'a ekler | `v*` tag'i push edilince |

**İlk kurulumda bir kez:**
- Settings → Actions → General → Workflow permissions → **Read and write permissions** (sync işi commit atabilsin diye).
- Settings → Pages → Source → **GitHub Actions**. Site adresi: `https://talha24052050.github.io/yemekhane_app/`

## Yeni Android sürümü çıkarmak

1. `pubspec.yaml`'daki `version` satırını artır. `+`'dan sonraki sayı her sürümde
   bir artmalı (ör. `1.0.0+1` → `1.1.0+2`), yoksa telefon güncellemeyi kurmaz.
2. Commit + push, sonra tag at:
   ```bash
   git tag v1.1.0
   git push origin v1.1.0
   ```
3. Actions sekmesinde "Android sürümü yayınla" biter, APK Releases sayfasına düşer.

### İmza anahtarı (sadece bir kez, ilk sürümden önce)

Tüm sürümler aynı anahtarla imzalanmalı; yoksa telefonlar güncellemeyi reddeder
ve kullanıcı uygulamayı silip yeniden kurmak zorunda kalır. Anahtar **asla** repoya
konmaz, GitHub Secrets'ta durur.

1. Anahtarı üret (Java/Android Studio kurulu bir bilgisayarda; şifre sorar, unutma):
   ```bash
   keytool -genkeypair -v -keystore upload-keystore.jks -storetype PKCS12 \
     -keyalg RSA -keysize 2048 -validity 10000 -alias upload -dname "CN=Kampus Sofra"
   ```
2. Dosyayı base64 metne çevir:
   - Windows PowerShell: `[Convert]::ToBase64String([IO.File]::ReadAllBytes("upload-keystore.jks")) | Set-Clipboard`
   - Linux/macOS: `base64 -w0 upload-keystore.jks`
3. Repo sahibi Settings → Secrets and variables → Actions → **New repository secret** ile üçünü ekler:

   | Secret | Değer |
   | --- | --- |
   | `ANDROID_KEYSTORE_BASE64` | 2. adımdaki metin |
   | `ANDROID_KEYSTORE_PASSWORD` | 1. adımda girilen şifre |
   | `ANDROID_KEY_ALIAS` | `upload` |
4. `upload-keystore.jks` dosyasını ve şifreyi güvenli bir yerde sakla (ör. şifre
   yöneticisi). Kaybolursa mevcut kullanıcılar güncelleme alamaz.

## Klasör yapısı

```
lib/
  main.dart                          Uygulama girişi, hangi repository'nin kullanılacağı
  core/
    config/app_config.dart           Veri adresleri
    theme/                           Tema ve açık/koyu mod
  features/university/
    university.dart                  Üniversite listesi, 81 il
    university_cubit.dart            Seçili üniversite (cihazda saklanır)
    presentation/university_picker_page.dart  İl → üniversite seçim ekranı
  features/menu/
    data/
      models/daily_menu_model.dart   FoodItem, MealMenu, CampusMenu, KykMenu, DailyMenuModel
      food_normalizer.dart           "TAVUK BAGET(el.dil.pat) (350 kcal)" → temiz yemek
      sources/ytu_menu_parser.dart   YTÜ JSON'unu okur
      sources/campus_json_parser.dart  sync_menus.py'nin ortak JSON'unu okur
      sources/menu_csv_parser.dart   KYK ve MSGSÜ CSV'lerini okur
      repositories/
        menu_repository.dart         Arayüz: Cubit sadece bunu bilir
        remote_menu_repository.dart  Gerçek veri (GitHub + cihaz önbelleği)
        mock_menu_repository.dart    Sahte veri
    logic/                           MenuCubit + MenuState (BLoC)
    presentation/pages/home_page.dart  Ekran
data/                                Menü verisi (uygulama buradan okur)
tool/sync_menus.py                   Üniversite menülerini çeken script
test/                                Parser ve Cubit testleri
```

Katmanlar tek yönlü: **Ekran → Cubit → MenuRepository → veri kaynağı.**
Ekran veri kaynağını bilmez, Cubit de verinin GitHub'dan mı sahte listeden mi
geldiğini bilmez.

## Bilinen sınırlar

- Yemeklerin kategori, vejetaryen ve protein etiketleri yemek adından kelime
  eşleştirmeyle tahmin edilir (`food_normalizer.dart`). Yanlış etiket görürsen
  oradaki listelere kelime ekle ve `test/menu_parsers_test.dart`'a bir test yaz.
- YTÜ menüyü gün gün yayınlıyor; ileri tarihlerde "henüz yayınlamadı" yazması normal.
- KYK servis saatleri sadece İstanbul için biliniyor; diğer illerde gösterilmez.
- KYK Al Götür kahvaltı paketleri (Bilgi sekmesi) sabit liste:
  `lib/features/menu/data/kyk_al_gotur.dart`. KYK'nın resmi şartnamesi
  internette açık değil; liste değişirse bu dosya elle güncellenir.
- Servis saatleri şimdilik sadece YTÜ, Hacettepe ve Bilkent için var; diğer okullarınki
  `university.dart`'a eklenince "Saatler" sekmesinde görünür.
- Bir okul sitesini değiştirirse o okulun çekicisi bozulur; Actions işi kırmızı
  olur ama diğer okulların verisi yine güncellenir.
