"""tool/sync_menus.py ayrıştırıcılarının testleri (internet gerektirmez).

    python3 -m unittest discover -s tool

Örnek sayfalar tool/fixtures/ altında; gerçek sayfalardan kısaltılarak
alındı. Bir okul sitesini değiştirince ilgili örnek de güncellenmeli.
"""

import json
import pathlib
import sys
import tempfile
import unittest
from datetime import date

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import sync_menus as m  # noqa: E402

FIXTURES = pathlib.Path(__file__).resolve().parent / "fixtures"


def fixture(name):
    return (FIXTURES / name).read_text(encoding="utf-8")


class OdtuTest(unittest.TestCase):
    def test_ogle_aksam_vejetaryen(self):
        day = m.parse_odtu_day(fixture("odtu.html"))
        self.assertEqual(day["breakfast"], ["ALBİBER ÇORBA"])
        self.assertEqual(day["lunch"], ["ALBİBER ÇORBA", "ETLİ TAZE FASULYE", "SU BÖREĞİ", "SÜTLAÇ"])
        self.assertEqual(day["lunchVegetarian"][1], "TAZE FASULYE")
        self.assertEqual(day["dinner"][1], "MEKSİKA KÖFTE")
        self.assertEqual(day["dinnerVegetarian"][1], "KURU FASULYE")
        # Kafeterya Kafe bölümü alınmaz.
        self.assertNotIn("KAFE TOST", day["dinner"])

    def test_etsiz_secenek_etli_yemegin_yerine_gecer(self):
        items = ["KÖZ DOMATES ÇORBA", "YEŞİL MERCİMEK", "ETLİ PİRİNÇ PİLAVI", "KASE YOĞURT"]
        self.assertEqual(
            m._with_vegetarian_main(items, "PİRİNÇ PİLAVI"),
            ["KÖZ DOMATES ÇORBA", "YEŞİL MERCİMEK", "PİRİNÇ PİLAVI", "KASE YOĞURT"],
        )
        # Et kelimesi yoksa 2. satır.
        self.assertEqual(m._with_vegetarian_main(["Ç", "A", "B"], "V"), ["Ç", "V", "B"])

    def test_bos_gun(self):
        self.assertEqual(m.parse_odtu_day("<html></html>"), {})


class HacettepeTest(unittest.TestCase):
    def test_gunluk_gorunum(self):
        day = m.parse_hacettepe_day(fixture("hacettepe.html"))
        self.assertEqual(day["breakfast"], ["Çay", "Kek", "Haşlanmış Yumurta", "Ekmek (50 gr)"])
        self.assertEqual(day["lunch"][0], "Şehriye Çorbası (218 kcal)")
        self.assertEqual(len(day["lunch"]), 4)
        self.assertEqual(day["dinner"][1], "Etli Kuru Fasulye (428 kcal)")
        self.assertIn("Etsiz Kuru Fasulye (260 kcal)", day["lunchVegetarian"])
        self.assertEqual(day["dinnerVegetarian"], day["lunchVegetarian"])
        self.assertIn("Turşu", day["lunchVegetarian"])  # 0 kcal yazılmaz
        for items in day.values():
            self.assertFalse(any("HAFTALIK" in i for i in items))


class GaziTest(unittest.TestCase):
    def test_haftalik_tablolar(self):
        days = m.parse_gazi(fixture("gazi.html"))
        self.assertEqual(
            days["2026-12-07"]["lunch"],
            ["Tarhana Çorbası", "Şehriyeli Güveç", "Nohut Salatası", "Baklava"],
        )
        self.assertEqual(days["2026-12-07"]["lunchVegetarian"][1], "Şehriye Pilavı")
        self.assertIn("2026-12-09", days)  # &Ccedil;arşamba
        self.assertEqual(days["2026-12-31"]["lunch"][0], "Kafkas Çorbası")
        self.assertNotIn("2027-01-01", days)  # Tatil
        self.assertFalse(any("Kalori" in i for d in days.values() for i in d["lunch"]))


class BilkentTest(unittest.TestCase):
    def test_fiks_menu_ve_vegan(self):
        days = m.parse_bilkent(fixture("bilkent.html"))
        monday = days["2026-11-30"]
        self.assertEqual(
            monday["lunch"],
            ["Ekşili Anadolu Çorba", "Ispanaklı Tavuk", "Fettucini Arabiatta", "Muzlu Puding"],
        )
        self.assertEqual(
            monday["lunchVegetarian"],
            ["Ekşili Anadolu Çorba", "Ispanak", "Fettucini Arabiatta", "Muzlu Puding"],
        )
        self.assertEqual(monday["dinnerVegetarian"][1], "Bezelye")
        self.assertFalse(any("SEÇMELİ" in i for i in monday["lunch"] + monday["dinner"]))
        self.assertEqual(days["2026-12-01"]["lunch"], ["Ezogelin Çorba", "İzmir Köfte"])
        self.assertNotIn("lunchVegetarian", days["2026-12-01"])


class EsoguTest(unittest.TestCase):
    def test_haftalar_ve_kalori(self):
        days = m.parse_esogu(fixture("esogu.html"))
        self.assertEqual(
            days["2026-11-30"],
            ["MERCİMEK ÇORBA (164 kcal)", "İÇLİ KÖFTE-FIRIN PATATES (380 kcal)",
             "ŞEHRİYELİ PİRİNÇ PİLAVI (312 kcal)", "AYRAN (67 kcal)"],
        )
        self.assertEqual(days["2026-12-01"][1], "ELBASAN TAVA (475 kcal)")
        self.assertEqual(days["2026-12-29"], ["YAYLA ÇORBA (163 kcal)"])  # "Karbonhidrat :"
        # Yıl dönümü haftası; 1 Ocak tatil, hafta sonu boş.
        self.assertEqual(days["2026-12-31"], ["TAVUKLU ŞEHRİYE ÇORBA (166 kcal)"])
        self.assertEqual(sorted(days), ["2026-11-30", "2026-12-01", "2026-12-29", "2026-12-31"])


class MarmaraTest(unittest.TestCase):
    def test_alternatif_kalorisiz(self):
        days = m.parse_marmara(fixture("marmara.html"))
        self.assertEqual(days["2026-11-30"]["lunch"][2], "Etli Bezelye (Alternatif)")
        self.assertEqual(len(days["2026-11-30"]["lunchVegetarian"]), 4)


class MergeTest(unittest.TestCase):
    def test_eski_gunler_korunur_ay_ayrilir(self):
        with tempfile.TemporaryDirectory() as tmp:
            old_root, m.ROOT = m.ROOT, pathlib.Path(tmp)
            try:
                (m.ROOT / "x").mkdir()
                (m.ROOT / "x" / "x-2026-12.json").write_text(
                    json.dumps({"days": [{"date": "2026-12-01", "lunch": ["Eski"]}]}),
                    encoding="utf-8",
                )
                page = {"2026-12-01": {"lunch": ["Yeni"]}, "2026-12-02": {"lunch": ["B"]},
                        "2027-01-01": {"lunch": ["Ocak"]}}
                dec = m.merge_with_existing("x", date(2026, 12, 1), page)
                self.assertEqual([d["date"] for d in dec], ["2026-12-01", "2026-12-02"])
                self.assertEqual(dec[0]["lunch"], ["Yeni"])
                jan = m.merge_with_existing("x", date(2027, 1, 1), page)
                self.assertEqual(jan, [{"date": "2027-01-01", "lunch": ["Ocak"]}])
            finally:
                m.ROOT = old_root


class EgeTest(unittest.TestCase):
    def test_bag_lantilar_vegan_ve_glutensiz_haric(self):
        links = m.ege_links(fixture("ege.html"), date(2026, 12, 1))
        self.assertEqual(set(links), {"lunch", "dinner", "lunchVegetarian", "dinnerVegetarian"})
        self.assertTrue(links["lunch"].endswith("/aralikogle.docx"))
        self.assertTrue(links["dinnerVegetarian"].endswith("/aksamvej.docx"))
        self.assertEqual(m.ege_links(fixture("ege.html"), date(2027, 1, 1)), {})

    def test_word_tablosu(self):
        data = (FIXTURES / "ege-ogle.docx").read_bytes()
        days = m.parse_ege_docx(data, date(2026, 12, 1))
        self.assertEqual(len(days), 31)
        self.assertEqual(days["2026-12-01"], ["MERCİMEK ÇORBASI", "İZMİR KÖFTE", "FES. SOS. MAKARNA", "MEYVE"])
        # Kalori satırı yemek sayılmaz; başka yılın dosyası okunmaz.
        self.assertFalse(any("CAL" in i for d in days.values() for i in d))
        self.assertEqual(m.parse_ege_docx(data, date(2027, 12, 1)), {})


class UludagTest(unittest.TestCase):
    def test_aylik_sekmeler(self):
        days = m.parse_uludag(fixture("uludag.html"))
        day = days["2026-12-03"]
        self.assertEqual(day["lunch"][0], "Patlıcan Musakka")
        self.assertEqual(day["dinner"][0], "Galetalı Tavuk")
        self.assertIn("Sebzeli Nohut", day["lunchVegetarian"])
        self.assertIn("Zeytinyağlı Bezelye", day["dinnerVegetarian"])
        self.assertEqual(day["breakfast"][0], "Zeytinli Poğaça")
        # Alerjen kodları atılır; personel menüsü alınmaz.
        self.assertFalse(any("(" in i for d in days.values() for m_ in d.values() for i in m_))
        self.assertEqual(set(day), {"breakfast", "lunch", "dinner", "lunchVegetarian", "dinnerVegetarian"})


class SakaryaTest(unittest.TestCase):
    def test_genel_menu_ve_etsiz_secenek(self):
        day = m.parse_sakarya_day(fixture("sakarya.html"))
        self.assertEqual(day["lunch"][0], "Tarhana Ç. (160 kcal)")
        self.assertNotIn("ETSİZ BEZELYE YEMEĞİ", day["lunch"])
        # Etsiz satır, ortak kelimesi olan etli yemeğin yerine geçer; diyet menü alınmaz.
        self.assertEqual(day["lunchVegetarian"][2], "ETSİZ BEZELYE YEMEĞİ")
        self.assertEqual(day["lunchVegetarian"][1], "Gar. Tavuk Döner (172 kcal)")
        self.assertNotIn("Yayla Çorba (114 kcal)", day["lunch"])

    def test_bos_gun(self):
        self.assertEqual(m.parse_sakarya_day("<div></div>"), {})


class KykImportTest(unittest.TestCase):
    def test_secenekler_ve_il_adi(self):
        import kyk_csv_import as k
        self.assertEqual(k.split_options("Mercimek Çorbası/Kremalı Mantar Çorba"),
                         "Mercimek Çorbası / Kremalı Mantar Çorba")
        self.assertEqual(k.split_options("Siyah/Yeşil Zeytin"), "Siyah/Yeşil Zeytin")
        self.assertEqual(k.split_options("Brokoli/Çoban Salata"), "Brokoli / Çoban Salata")
        self.assertEqual(k.split_options("Ayran/Meyve Suyu"), "Ayran / Meyve Suyu")
        self.assertEqual(k.split_options("Menemen(Yumurtasız)"), "Menemen (Yumurtasız)")
        self.assertEqual(k.slug("Eskişehir"), "eskisehir")
        self.assertEqual(k.slug("İzmir"), "izmir")
        self.assertEqual(k.slug("Kahramanmaraş"), "kahramanmaras")


class MainTest(unittest.TestCase):
    """Bir okulun hatası işi ne zaman kırmızı yapar."""

    def run_main(self, fetcher, has_file):
        with tempfile.TemporaryDirectory() as tmp:
            old = m.ROOT, m.SOURCES, m.months_to_sync
            m.ROOT = pathlib.Path(tmp)
            m.SOURCES = {"x": (fetcher, "x.example")}
            m.months_to_sync = lambda now: [date(2026, 12, 1), date(2027, 1, 1)]
            if has_file:
                (m.ROOT / "x").mkdir()
                (m.ROOT / "x" / "x-2026-12.json").write_text("{}", encoding="utf-8")
            try:
                return m.main([])
            finally:
                m.ROOT, m.SOURCES, m.months_to_sync = old

    def test_ulasilamayan_site_dosya_varsa_kirmizi_degil(self):
        def down(month):
            raise m.urllib.error.URLError("timed out")
        self.assertEqual(self.run_main(down, has_file=True), 0)

    def test_ulasilamayan_site_dosya_yoksa_kirmizi(self):
        def down(month):
            raise m.urllib.error.URLError("timed out")
        self.assertEqual(self.run_main(down, has_file=False), 1)

    def test_sadece_gelecek_ay_ulasilamazsa_kirmizi_degil(self):
        def next_month_down(month):
            if month.month == 1:
                raise m.urllib.error.URLError("timed out")
            return []
        self.assertEqual(self.run_main(next_month_down, has_file=False), 0)

    def test_ayristirma_hatasi_kirmizi(self):
        def broken(month):
            return json.loads("<html>bakım</html>")
        self.assertEqual(self.run_main(broken, has_file=True), 1)


class KodlamaTest(unittest.TestCase):
    """Ege'nin sayfası 7 Ara 2026'dan beri UTF-8 değil (0xC7 = "Ç")."""

    def test_utf8_aynen(self):
        self.assertEqual(m.decode_body("Aralık Ayı".encode("utf-8")), "Aralık Ayı")

    def test_windows_1254_sayfa(self):
        raw = "ÇORBA – Aralık Ayı Öğle Yemeği".encode("cp1254")
        self.assertEqual(m.decode_body(raw), "ÇORBA – Aralık Ayı Öğle Yemeği")
        self.assertEqual(m.decode_body(raw, "iso-8859-9"), "ÇORBA – Aralık Ayı Öğle Yemeği".replace("–", "\x96"))

    def test_karisik_sayfa(self):
        # Sayfa UTF-8, araya tek bir Windows-1254 "Ç" karışmış.
        raw = "Aralık Ayı ".encode("utf-8") + b"\xc7" + "orba".encode("utf-8")
        self.assertEqual(m.decode_body(raw), "Aralık Ayı Çorba")
        self.assertEqual(m.decode_body(raw, "utf-8"), "Aralık Ayı Çorba")

    def test_ege_baglantilari_windows_1254_sayfadan(self):
        raw = fixture("ege.html").encode("cp1254", errors="replace")
        links = m.ege_links(m.decode_body(raw), date(2026, 12, 1))
        self.assertEqual(set(links), {"lunch", "dinner", "lunchVegetarian", "dinnerVegetarian"})


class JsonYanitTest(unittest.TestCase):
    """İÜ 8 Ara 2026'dan beri JSON yerine başka bir şey döndürüyor; özet ne geldiğini söylemeli."""

    def fake_fetch(self, body, content_type):
        class Headers(dict):
            def get_content_charset(self):
                return None

        class Response:
            status = 200
            headers = Headers({"Content-Type": content_type})

            def geturl(self):
                return "https://x.example/anasayfa"

        def fetch(url, attempts=3, headers=None):
            self.sent_headers = headers
            return body, Response()
        return fetch

    def with_fetch(self, fetch, call):
        old = m.http_fetch
        m.http_fetch = fetch
        try:
            return call()
        finally:
            m.http_fetch = old

    def test_json(self):
        fetch = self.fake_fetch('{"success": true, "meal": "Çorba"}'.encode("utf-8"), "application/json")
        body = self.with_fetch(fetch, lambda: m.http_get_json("https://x.example/a"))
        self.assertEqual(body["meal"], "Çorba")
        self.assertEqual(self.sent_headers["Accept"], "application/json")

    def test_html_gelirse_ne_geldigi_yazilir(self):
        fetch = self.fake_fetch(b"\r\n\r\n<!DOCTYPE html><title>Bak\xc4\xb1m</title>", "text/html; charset=UTF-8")
        with self.assertRaises(m.UnexpectedResponse) as ctx:
            self.with_fetch(fetch, lambda: m.http_get_json("https://x.example/a"))
        message = str(ctx.exception)
        self.assertIn("text/html", message)
        self.assertIn("https://x.example/anasayfa", message)
        self.assertIn("<!DOCTYPE html><title>Bakım</title>", message)
        self.assertFalse(m.is_network_error(ctx.exception))


class SourcesTest(unittest.TestCase):
    def test_her_okulun_cekicisi_var(self):
        for uni in ["ytu", "iu", "boun", "gsu", "itu", "marmara", "odtu", "hacettepe", "gazi", "bilkent", "esogu",
                    "ege", "uludag", "sakarya"]:
            self.assertIn(uni, m.SOURCES)


if __name__ == "__main__":
    unittest.main()
