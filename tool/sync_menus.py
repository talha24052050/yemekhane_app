"""Üniversite yemek menülerini çekip data/<üni>/ klasörüne yazar.

GitHub Actions günde iki kez çalıştırır (.github/workflows/sync-menus.yml).
Elle çalıştırmak için:

    python3 tool/sync_menus.py            # hepsi
    python3 tool/sync_menus.py iu itu     # sadece bunlar

Bu ayı ve gelecek ayı çeker. Bir ay için hiç menü yoksa (henüz yayınlanmadıysa)
dosyaya dokunmaz. Dosya değişmediyse yeniden yazmaz, böylece boş commit olmaz.

Çıktı biçimleri:
  * YTÜ: SKS API'sinin döndürdüğü JSON aynen (data/ytu/ytu-YYYY-MM.json).
  * Diğerleri ortak biçim (data/<id>/<id>-YYYY-MM.json):
        {"source": "...", "days": [
            {"date": "2026-12-01",
             "breakfast": [...], "lunch": [...], "lunchVegetarian": [...],
             "dinner": [...], "dinnerVegetarian": [...]}]}
    Olmayan öğün anahtarı hiç yazılmaz. Yemek adları kaynaktaki gibi kalır;
    sınıflandırma ve düzeltme uygulamada (FoodNormalizer) yapılır.

MSGSÜ ve KYK burada yok: ikisi de PDF yayınlıyor, elle CSV'ye çevrilip
data/msgsu/ ve data/kyk*/ klasörlerine konuyor.

Ayrıştırıcıların testleri: python3 -m unittest discover -s tool
"""

import calendar
import codecs
import functools
import html
import json
import os
import pathlib
import re
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
from datetime import date, datetime, timedelta, timezone

ROOT = pathlib.Path(__file__).resolve().parent.parent / "data"
ISTANBUL = timezone(timedelta(hours=3))
USER_AGENT = "KampusSofra-sync/1.0 (+https://github.com/talha24052050/yemekhane_app)"
# Gün gün istek atan kaynaklarda sunucuyu yormamak için istekler arası bekleme.
POLITE_DELAY = 0.25


def _cp1254_fallback(error):
    """UTF-8 olmayan baytları Türkçe Windows kodlamasıyla okur (0xC7 -> "Ç")."""
    bad = error.object[error.start:error.end]
    return bad.decode("cp1254", errors="replace"), error.end


codecs.register_error("cp1254-fallback", _cp1254_fallback)


def decode_body(raw, charset=None):
    """Sayfayı metne çevirir. Bazı okul siteleri (ör. Ege, 7 Ara 2026'dan beri)
    UTF-8 yerine Windows-1254/ISO-8859-9 ya da ikisinin karışımını gönderiyor.
    Önce UTF-8 denenir; olmazsa sunucunun bildirdiği kodlama, o da yoksa
    UTF-8 + bozuk baytlar için Windows-1254."""
    try:
        return raw.decode("utf-8")
    except UnicodeDecodeError:
        pass
    if charset and charset.lower().replace("_", "-") not in ("utf-8", "utf8"):
        try:
            return raw.decode(charset)
        except (LookupError, UnicodeDecodeError):
            pass
    return raw.decode("utf-8", errors="cp1254-fallback")


def http_fetch(url, attempts=3, headers=None):
    """GET; (gövde baytları, yanıt) döner. Geçici ağ hatalarında (bağlantı
    sıfırlandı vb.) artan beklemeyle tekrar dener."""
    request = urllib.request.Request(url, headers={"User-Agent": USER_AGENT, **(headers or {})})
    for attempt in range(1, attempts + 1):
        try:
            with urllib.request.urlopen(request, timeout=30) as response:
                return response.read(), response
        except (urllib.error.URLError, ConnectionError, TimeoutError):
            if attempt == attempts:
                raise
            time.sleep(2 * attempt)


def http_get(url, attempts=3, headers=None):
    raw, response = http_fetch(url, attempts, headers)
    return decode_body(raw, response.headers.get_content_charset())


class UnexpectedResponse(ValueError):
    """JSON beklenen yerden başka bir şey (HTML sayfa vb.) geldi."""


def http_get_json(url, headers=None):
    """JSON GET. Gelen şey JSON değilse, Actions özetinde neyin geldiği
    görünsün diye durum kodu, içerik türü, son adres ve gövdenin başını
    hata mesajına koyar (site değişince log açmadan anlamak için)."""
    raw, response = http_fetch(url, headers={"Accept": "application/json", **(headers or {})})
    text = decode_body(raw, response.headers.get_content_charset())
    try:
        return json.loads(text)
    except json.JSONDecodeError as error:
        head = re.sub(r"\s+", " ", text[:160]).strip()
        raise UnexpectedResponse(
            f"JSON yerine başka bir yanıt geldi ({error}); "
            f"HTTP {getattr(response, 'status', '?')}, "
            f"{response.headers.get('Content-Type', 'içerik türü yok')}, "
            f"adres {response.geturl()}, başı: {head!r}"
        ) from error


def days_of(month):
    _, count = calendar.monthrange(month.year, month.month)
    return [date(month.year, month.month, d) for d in range(1, count + 1)]


def today():
    return datetime.now(ISTANBUL).date()


def load_existing_days(uni, month):
    """Daha önce yazılmış dosyadaki günler ({"2026-12-01": {...}})."""
    path = ROOT / uni / f"{uni}-{month:%Y-%m}.json"
    if not path.exists():
        return {}
    days = json.loads(path.read_text(encoding="utf-8")).get("days", [])
    return {d["date"]: {k: v for k, v in d.items() if k != "date"} for d in days}


def fetch_day_by_day(uni, month, fetch_day):
    """Gün başına istek atan kaynaklar için: geçmiş günler değişmez, onları
    mevcut dosyadan alır; sadece bugün ve sonrası için istek atar. Dosya hiç
    yoksa (ilk çalıştırma) bütün ayı çeker."""
    existing = load_existing_days(uni, month)
    days = []
    for day in days_of(month):
        key = day.isoformat()
        if existing and day < today():
            entry = existing.get(key, {})
        else:
            entry = fetch_day(day)
        if entry:
            days.append({"date": key, **entry})
    return days


def clean(text):
    text = html.unescape(re.sub(r"<[^>]+>", " ", text))
    return re.sub(r"\s+", " ", text).strip()


# --------------------------------------------------------------------------
# YTÜ: aylık JSON API (CORS yok, o yüzden kopyalıyoruz).
# --------------------------------------------------------------------------
def fetch_ytu(month):
    url = (
        "https://sks.yildiz.edu.tr/api/food-menu"
        f"?type=student_food_menu&list_date={month:%Y%m}&sort_by=date_asc"
    )
    data = json.loads(http_get(url))
    return data if isinstance(data, list) and data else None


# --------------------------------------------------------------------------
# İstanbul Üniversitesi: gün + öğün başına bir JSON isteği.
# {"success": true, "meal": "Çorba,\r\nKöfte,\r\n..."}
# --------------------------------------------------------------------------
IU_CATEGORIES = {
    "breakfast": "breakfast",
    "lunch": "lunch",
    "dinner": "dinner",
    # İÜ'nün tek bir vegan menüsü var; hem öğle hem akşam alternatifi sayılır.
    "vegan": "lunchVegetarian",
}


def split_iu(meal):
    """Virgül ve satır sonundan böler; parantez içindeki virgüllere dokunmaz
    ("Patates Kızartması (Ketçap, Mayonez)" tek yemektir)."""
    parts, depth, current = [], 0, ""
    for ch in meal:
        depth += ch == "("
        depth -= ch == ")" and depth > 0
        if depth == 0 and ch in ",\r\n":
            parts.append(current)
            current = ""
        else:
            current += ch
    parts.append(current)
    return [p.strip() for p in parts if p.strip()]


def fetch_iu_day(day):
    entry = {}
    for category, key in IU_CATEGORIES.items():
        url = (
            "https://sks.istanbul.edu.tr/meals-by-date"
            f"?date={day.isoformat()}&category={category}"
        )
        # Site bir AJAX uç noktası; tarayıcının gönderdiği başlıklarla istenir.
        body = http_get_json(url, headers={"X-Requested-With": "XMLHttpRequest"})
        time.sleep(POLITE_DELAY)
        if body.get("success") and body.get("meal"):
            entry[key] = split_iu(body["meal"])
        elif category == "breakfast":
            # Kahvaltı bile yoksa o gün kapalı; diğer öğünlere bakmaya gerek yok.
            break
    if "lunchVegetarian" in entry and "dinner" in entry:
        entry["dinnerVegetarian"] = entry["lunchVegetarian"]
    return entry


def fetch_iu(month):
    return fetch_day_by_day("iu", month, fetch_iu_day)


# --------------------------------------------------------------------------
# Boğaziçi: aylık JSON (sitenin kendi takvim sayfasının kullandığı uç).
# Her kayıt tek yemek: {"adi": "...", "ogun": "Öğle|Öğle Vegan|Akşam|
# Akşam Vegan|Kahvaltı", "start_date": "2026-12-01 00:00:00"}
# --------------------------------------------------------------------------
BOUN_MEALS = {
    "kahvaltı": "breakfast",
    "öğle": "lunch",
    "öğle vegan": "lunchVegetarian",
    "akşam": "dinner",
    "akşam vegan": "dinnerVegetarian",
}


def fetch_boun(month):
    first = date(month.year, month.month, 1)
    last = days_of(month)[-1]
    by_day = {}
    # type boş = öğle/akşam, type=1 = kahvaltı.
    for calendar_type in ("", "1"):
        query = urllib.parse.urlencode(
            {"type": calendar_type, "date": first.isoformat(), "last_date": last.isoformat()}
        )
        items = json.loads(http_get(f"https://yemekhane.bogazici.edu.tr/tr/json_calendar?{query}"))
        for item in items or []:
            key = BOUN_MEALS.get((item.get("ogun") or "").strip().lower())
            name = (item.get("adi") or "").strip()
            if not key or not name:
                continue
            day = item["start_date"][:10]
            by_day.setdefault(day, {}).setdefault(key, []).append(name)
    return [{"date": d, **by_day[d]} for d in sorted(by_day)]


# --------------------------------------------------------------------------
# Galatasaray: haftalık HTML sayfası. Her günün altında "Öğle yemeği" ve
# "Akşam yemeği" bölümleri, onların altında "Standart menü" ve "Vegan menü".
# Salata bar ve diyet menüsü alınmaz; sadece "Ana Yemek" ve "Tatlı / Meyve".
# --------------------------------------------------------------------------
GSU_GROUPS = ("Ana Yemek", "Tatlı / Meyve")


def parse_gsu_week(page):
    days = {}
    sections = re.split(r'<section class="ym-pano-gun"', page)[1:]
    for section in sections:
        date_match = re.search(r'<time[^>]*datetime="(\d{4}-\d{2}-\d{2})"', section)
        if not date_match:
            continue
        entry = {}
        meals = re.split(r'<h4 class="ym-pano-ogun-baslik">', section)[1:]
        for meal in meals:
            title = clean(meal[: meal.find("</h4>")]).lower()
            prefix = "lunch" if title.startswith("öğle") else "dinner" if title.startswith("akşam") else None
            if prefix is None:
                continue
            for menu in re.split(r'<div class="ym-h-menu', meal)[1:]:
                is_vegan = menu.startswith(" ym-h-menu--vegan")
                key = prefix + ("Vegetarian" if is_vegan else "")
                for group in re.split(r'<div class="ym-grup', menu)[1:]:
                    name_match = re.search(r'<p class="ym-grup-ad">(.*?)</p>', group, re.S)
                    if not name_match or clean(name_match.group(1)) not in GSU_GROUPS:
                        continue
                    # Sadece bu grubun listesi: haftanın son gününden sonra
                    # sayfanın alt menüsü gelir, o <li>'ler yemek değil.
                    items_html = re.search(r'<ul class="ym-kalemler">(.*?)</ul>', group, re.S)
                    if not items_html:
                        continue
                    for item in re.findall(r"<li>(.*?)</li>", items_html.group(1), re.S):
                        if clean(item):
                            entry.setdefault(key, []).append(clean(item))
        if entry:
            days[date_match.group(1)] = entry
    return days


def fetch_gsu(month):
    by_day = {}
    # Ayın ilk gününün haftasından başlayıp ay bitene kadar haftalık sayfalar.
    start = date(month.year, month.month, 1)
    start -= timedelta(days=start.weekday())
    last = days_of(month)[-1]
    while start <= last:
        page = http_get(
            f"https://sks.gsu.edu.tr/tr/hizmetlerimiz/yemek-menusu?tarih={start.isoformat()}"
        )
        by_day.update(parse_gsu_week(page))
        start += timedelta(days=7)
        time.sleep(POLITE_DELAY)
    prefix = f"{month:%Y-%m}"
    return [{"date": d, **by_day[d]} for d in sorted(by_day) if d.startswith(prefix)]


# --------------------------------------------------------------------------
# İTÜ: gün + öğün başına bir HTML sayfası (yemek-menu.aspx?tip=..&&value=GG-AA-YYYY).
# Satırlar: tür (Çorba, Ana Yemek, ...) ve yemek adı. Vejetaryen menü yok.
# --------------------------------------------------------------------------
ITU_URL = (
    "https://bidb.itu.edu.tr/ExternalPages/sks/yemek-menu-v2/uzerinde-calisilan/"
    "yemek-menu.aspx?tip={tip}&&value={value}"
)
ITU_MEALS = {"itu-ogle-yemegi-genel": "lunch", "itu-aksam-yemegi-genel": "dinner"}


def parse_itu_day(page):
    names = re.findall(r'id="rpYemekMenu_hpBesinDegerleri_\d+"[^>]*>(.*?)</a>', page, re.S)
    return [clean(n) for n in names if clean(n)]


def fetch_itu_day(day):
    entry = {}
    for tip, key in ITU_MEALS.items():
        page = http_get(ITU_URL.format(tip=tip, value=day.strftime("%d-%m-%Y")))
        time.sleep(POLITE_DELAY)
        items = parse_itu_day(page)
        if items:
            entry[key] = items
    return entry


def fetch_itu(month):
    return fetch_day_by_day("itu", month, fetch_itu_day)


# --------------------------------------------------------------------------
# Marmara: haftalık HTML sayfası (sadece bu hafta, hafta içi öğle yemeği).
# "Normal Menü", "Vejetaryen Menü", "Vegan Menü" başlıklı üç tablo; her satırda
# tarih ve yemek listesi, her yemeğin yanında kalorisi. Ana yemeğin altında
# "(Alternatif)" yemek olabilir. Vegan menü vejetaryenle neredeyse aynı ve
# uygulamada ayrı yeri yok, alınmaz. Sayfa sadece bu haftayı gösterdiği için
# geçmiş günler mevcut dosyadan korunur.
# --------------------------------------------------------------------------
MARMARA_URL = "https://sks.marmara.edu.tr/yemek"
MARMARA_MENUS = {"normal": "lunch", "vejetaryen": "lunchVegetarian"}


def parse_marmara(page):
    days = {}
    for block in re.split(r"<h4[^>]*>", page)[1:]:
        title = clean(block[: block.find("</h4>")]).lower()
        key = next((v for k, v in MARMARA_MENUS.items() if title.startswith(k)), None)
        if key is None:
            continue
        table = block[: block.find("</table>")]
        for row in re.findall(r"<tr[^>]*>(.*?)</tr>", table, re.S):
            date_match = re.search(r"<th[^>]*>\s*(\d{2})\.(\d{2})\.(\d{4})", row)
            if not date_match:
                continue
            day, month, year = date_match.groups()
            items = []
            for li in re.findall(r"<li[^>]*>(.*?)</li>", row, re.S):
                # "Toplam" satırları <b> içinde, yemekler <span class="pull-left">.
                name = re.search(r'<span[^>]*class="[^"]*pull-left[^"]*"[^>]*>(.*?)</span>', li, re.S)
                if not name or not clean(name.group(1)):
                    continue
                kcal = re.search(r'<span[^>]*class="[^"]*pull-right[^"]*"[^>]*>\s*(\d+)', li)
                items.append(clean(name.group(1)) + (f" ({kcal.group(1)} kcal)" if kcal else ""))
                # Alternatif yemek kalorisiz eklenir; yoksa günün toplamı şişer.
                alt = re.search(r'<i[^>]*class="[^"]*pull-left[^"]*"[^>]*>(.*?)</i>', li, re.S)
                if alt and clean(alt.group(1)):
                    items.append(clean(alt.group(1)))
            if items:
                days.setdefault(f"{year}-{month}-{day}", {})[key] = items
    return days


@functools.lru_cache(maxsize=1)
def marmara_page_days():
    return parse_marmara(http_get(MARMARA_URL))


def merge_with_existing(uni, month, page_days):
    """Sadece birkaç günü gösteren sayfalar için: sayfadaki günler yazılır,
    sayfadan düşmüş eski günler mevcut dosyadan korunur."""
    prefix = f"{month:%Y-%m}"
    days = load_existing_days(uni, month)
    days.update({d: e for d, e in page_days.items() if d.startswith(prefix)})
    return [{"date": d, **days[d]} for d in sorted(days)]


def fetch_marmara(month):
    return merge_with_existing("marmara", month, marmara_page_days())

# ==========================================================================
# ANKARA
# ==========================================================================

# --------------------------------------------------------------------------
# ODTÜ: gün başına bir HTML sayfası (Drupal, ?date_filter[value][date]=GG/AA/YYYY).
# "Öğle Yemeği" ve "Akşam Yemeği" başlıkları altında <h2><a>YEMEK</a></h2>,
# her öğünün sonunda "Vejetaryen: X" (ana yemeğin etsiz karşılığı).
# Kahvaltı alanında sadece kahvaltı çorbası yazıyor. Sayfanın altındaki
# "Kafeterya Kafe" ve "Faculty Club" bölümleri alınmaz.
# --------------------------------------------------------------------------
ODTU_URL = "https://kafeterya.metu.edu.tr/?date_filter%5Bvalue%5D%5Bdate%5D={d:%d}%2F{d:%m}%2F{d:%Y}"


MEAT_WORDS = ("etli", "et ", "köfte", "tavuk", "piliç", "kıyma", "kebap", "kavurma",
              "dana", "kuzu", "hindi", "balık", "sucuk", "döner", "schnitzel", "şinitzel")


def _tr_lower_basic(text):
    return text.replace("I", "ı").replace("İ", "i").lower()


def _with_vegetarian_main(items, veg):
    """Etli yemeği etsiz karşılığıyla değiştirir:
    [çorba, etli ana, pilav, tatlı] → [çorba, etsiz ana, pilav, tatlı].
    Etli yemek çorbadan sonraki ilk et içeren satırdır; bulunamazsa 2. satır."""
    if not veg:
        return None
    if len(items) < 2:
        return [veg]
    index = next(
        (i for i, item in enumerate(items[1:], 1)
         if any(w in _tr_lower_basic(item) + " " for w in MEAT_WORDS)),
        1,
    )
    return [*items[:index], veg, *items[index + 1:]]


def parse_odtu_day(page):
    start = page.find("attachment attachment-before")
    end = page.find("kafeterya-kafe", start)
    if start < 0 or end < 0:
        return {}
    block = page[start:end]
    entry = {}
    breakfast = [
        clean(x)
        for k in re.findall(r'class="kahvalti">(.*?)</div>', block, re.S)
        for x in re.split(r"<br\s*/?>|\n", k)
        if clean(x)
    ]
    if breakfast:
        entry["breakfast"] = breakfast
    lunch_at = block.find("Öğle Yemeği</h3>")
    dinner_at = block.find("Akşam Yemeği</h3>")
    for key, a, b in (
        ("lunch", lunch_at, dinner_at if dinner_at > lunch_at else len(block)),
        ("dinner", dinner_at, len(block)),
    ):
        if a < 0:
            continue
        part = block[a:b]
        items = [clean(x) for x in re.findall(r"<h2><a[^>]*>(.*?)</a></h2>", part, re.S) if clean(x)]
        if not items:
            continue
        entry[key] = items
        veg = re.search(r'class="vejeteryan">\s*Vejetaryen:\s*(.*?)</div>', part, re.S)
        veg_items = _with_vegetarian_main(items, clean(veg.group(1)) if veg else None)
        if veg_items:
            entry[key + "Vegetarian"] = veg_items
    return entry


def fetch_odtu_day(day):
    page = http_get(ODTU_URL.format(d=day))
    time.sleep(POLITE_DELAY)
    return parse_odtu_day(page)


def fetch_odtu(month):
    return fetch_day_by_day("odtu", month, fetch_odtu_day)


# --------------------------------------------------------------------------
# Hacettepe: Beslenme Bilgi Sistemi, gün başına bir sayfa
# (?date=YYYY-MM-DD&location_id=1). Sayfada id="sabah|ogle|aksam|vegan"
# bölümleri, her birinde günlük/haftalık/aylık görünüm; sadece günlük
# görünüm okunur. Yemekler <div class="menu-card" data-title=".." data-cal="..">,
# kahvaltı <ul class="kahvalti-items"><li>..</li>. Beytepe ve Sıhhiye aynı
# menüyü veriyor (location_id 1 ve 2), Beytepe'ninki alınır.
# --------------------------------------------------------------------------
HACETTEPE_URL = "https://beslenme.hacettepe.edu.tr/?date={d:%Y-%m-%d}&location_id=1"
HACETTEPE_SECTIONS = {
    "sabah": "breakfast",
    "ogle": "lunch",
    "aksam": "dinner",
    "vegan": "lunchVegetarian",
}


def _daily_view(page, section_id):
    start = page.find(f'id="{section_id}"')
    if start < 0:
        return ""
    daily = page.find("daily-view", start)
    weekly = page.find("weekly-view", daily)
    return page[daily:weekly] if daily >= 0 and weekly > daily else ""


def parse_hacettepe_day(page):
    entry = {}
    for section, key in HACETTEPE_SECTIONS.items():
        part = _daily_view(page, section)
        items = []
        for tag in re.findall(r'<div class="menu-card"[^>]*>', part, re.S):
            title = re.search(r'data-title="([^"]*)"', tag)
            cal = re.search(r'data-cal="(\d+)"', tag)
            name = clean(title.group(1)) if title else ""
            if name:
                items.append(f"{name} ({cal.group(1)} kcal)" if cal and cal.group(1) != "0" else name)
        if not items:
            items = [clean(x) for x in re.findall(r"<li[^>]*>(.*?)</li>", part, re.S) if clean(x)]
        if items:
            entry[key] = items
    # Tek vegan menü var; akşam da servis ediliyorsa akşamın alternatifi sayılır.
    if "lunchVegetarian" in entry and "dinner" in entry:
        entry["dinnerVegetarian"] = entry["lunchVegetarian"]
    if "lunchVegetarian" in entry and "lunch" not in entry and "dinner" not in entry:
        del entry["lunchVegetarian"]
    return entry


def fetch_hacettepe_day(day):
    page = http_get(HACETTEPE_URL.format(d=day))
    time.sleep(POLITE_DELAY)
    return parse_hacettepe_day(page)


def fetch_hacettepe(month):
    return fetch_day_by_day("hacettepe", month, fetch_hacettepe_day)


# --------------------------------------------------------------------------
# Gazi: tek sayfada birkaç haftalık tablo (sadece öğle). Her hafta: tarih
# satırı ("7 Aralık 2026 Pazartesi" × 5), sonra çorba, ana yemek,
# "*Etsiz …" (vejetaryen ana yemek), yardımcı yemek, tatlı ve "Kalori:" satırı.
# --------------------------------------------------------------------------
GAZI_URL = "https://mediko.gazi.edu.tr/view/page/20412/yemek-listesi"
TR_MONTHS = {
    "ocak": 1, "şubat": 2, "mart": 3, "nisan": 4, "mayıs": 5, "haziran": 6,
    "temmuz": 7, "ağustos": 8, "eylül": 9, "ekim": 10, "kasım": 11, "aralık": 12,
}


def _tr_lower(s):
    return s.replace("İ", "i").replace("I", "ı").lower()


def _gazi_date(cell):
    m = re.match(r"(\d{1,2})\s+(\S+)\s+(\d{4})", cell)
    month = TR_MONTHS.get(_tr_lower(m.group(2))) if m else None
    return date(int(m.group(3)), month, int(m.group(1))).isoformat() if month else None


def parse_gazi(page):
    days = {}
    columns = []
    for row in re.findall(r"<tr[^>]*>(.*?)</tr>", page, re.S | re.I):
        cells = [clean(c) for c in re.findall(r"<t[dh][^>]*>(.*?)</t[dh]>", row, re.S | re.I)]
        if not cells:
            continue
        dates = [_gazi_date(c) for c in cells]
        if any(dates):
            columns = dates
            continue
        if not columns or any(c.lower().startswith("kalori") for c in cells if c):
            continue
        for day, cell in zip(columns, cells):
            if not day or not cell or _tr_lower(cell) == "tatil":
                continue
            entry = days.setdefault(day, {"lunch": [], "veg": []})
            if cell.startswith("*"):
                entry["veg"].append(cell.lstrip("* ").strip())
            else:
                entry["lunch"].append(cell)
    result = {}
    for day, entry in days.items():
        if not entry["lunch"]:
            continue
        result[day] = {"lunch": entry["lunch"]}
        veg = _with_vegetarian_main(entry["lunch"], entry["veg"][0] if entry["veg"] else None)
        if veg:
            result[day]["lunchVegetarian"] = veg
    return result


@functools.lru_cache(maxsize=1)
def gazi_page_days():
    return parse_gazi(http_get(GAZI_URL))


def fetch_gazi(month):
    return merge_with_existing("gazi", month, gazi_page_days())


# --------------------------------------------------------------------------
# Bilkent: haftalık sayfa (bugünün haftası + ertesi pazartesi). Her gün
# id="day-YYYY-MM-DD-tab-pane"; içinde "Tabildot Fiks Menü - Öğlen/Akşam"
# kartları. Yemekler <div class="meal-item…">, vegan seçenek
# <div class="meal-item-vegan…"> (ana yemeğin yerine seçilebilir).
# "Seçmeli Menü" alınmaz.
# --------------------------------------------------------------------------
BILKENT_URL = "https://bais.bilkent.edu.tr/menu/"
BILKENT_CARDS = (("öğlen", "lunch"), ("akşam", "dinner"), ("kahvaltı", "breakfast"))


def parse_bilkent(page):
    days = {}
    panes = re.split(r'id="day-(\d{4}-\d{2}-\d{2})-tab-pane"', page)
    for day, pane in zip(panes[1::2], panes[2::2]):
        entry = {}
        for card in re.split(r"<h5", pane)[1:]:
            title = _tr_lower(clean(card[: card.find("</h5>")].split(">", 1)[-1]))
            key = next((k for word, k in BILKENT_CARDS if word in title), None)
            if key is None or "seçmeli" in title:
                continue
            regular, vegan = [], []
            for kind, body in re.findall(
                r'<div class="(meal-item(?:-vegan)?)\b[^"]*">.*?<div class="fw-bold text-dark[^"]*">(.*?)</div>',
                card,
                re.S,
            ):
                name = clean(re.sub(r'<span class="badge[^"]*">.*?</span>', "", body, flags=re.S))
                if not name:
                    continue
                (vegan if kind.endswith("vegan") else regular).append(name)
            if not regular:
                continue
            entry[key] = regular
            veg = _with_vegetarian_main(regular, vegan[0] if vegan else None)
            if veg and key != "breakfast":
                entry[key + "Vegetarian"] = veg
        if entry:
            days[day] = entry
    return days


@functools.lru_cache(maxsize=1)
def bilkent_page_days():
    return parse_bilkent(http_get(BILKENT_URL))


def fetch_bilkent(month):
    return merge_with_existing("bilkent", month, bilkent_page_days())


# ==========================================================================
# ESKİŞEHİR
# ==========================================================================

# --------------------------------------------------------------------------
# Eskişehir Osmangazi: /Menu/1 standart (öğle ve akşam aynı), /Menu/2
# vejetaryen (öğle). Haftalar <div class="row yemek-menu-satir"
# id="YYYYMMDD-YYYYMMDD">, günler "yemek-menu-col" panelleri; yemek adının
# yanında "Karbonhidrat: 15 gr" notu ve ayrı "164 kcal" etiketi var.
# --------------------------------------------------------------------------
ESOGU_URL = "https://yemekhane.ogu.edu.tr/Menu/{}"


def parse_esogu(page):
    days = {}
    weeks = re.split(r'class="row\s+yemek-menu-satir"\s+id="(\d{8})-\d{8}"', page)
    for start, week in zip(weeks[1::2], weeks[2::2]):
        monday = datetime.strptime(start, "%Y%m%d").date()
        week_days = [monday + timedelta(days=i) for i in range(7)]
        for col in re.split(r'class="col-md-\d[^"]*\byemek-menu-col"', week)[1:]:
            num = re.search(r'yemek-menu-tarih">\s*(\d{1,2})', col)
            if not num:
                continue
            day = next((d for d in week_days if d.day == int(num.group(1))), None)
            if day is None:
                continue
            items = []
            for li in re.findall(r"<li[^>]*>(.*?)</li>", col, re.S):
                name = re.search(r'yemek-menu-yemek">(.*?)</span>', li, re.S)
                if not name:
                    continue
                text = re.sub(r"\s*Karbonhidrat\s*:.*$", "", clean(name.group(1)), flags=re.I).strip()
                kcal = re.search(r'yemek-menu-kalori">\s*(\d+)', li)
                if text:
                    items.append(f"{text} ({kcal.group(1)} kcal)" if kcal else text)
            if items:
                days[day.isoformat()] = items
    return days


@functools.lru_cache(maxsize=1)
def esogu_page_days():
    standard = parse_esogu(http_get(ESOGU_URL.format(1)))
    time.sleep(POLITE_DELAY)
    vegetarian = parse_esogu(http_get(ESOGU_URL.format(2)))
    days = {}
    for day, items in standard.items():
        days[day] = {"lunch": items, "dinner": items}
        if day in vegetarian:
            # Vejetaryen menü de öğle ve akşam aynı.
            days[day]["lunchVegetarian"] = vegetarian[day]
            days[day]["dinnerVegetarian"] = vegetarian[day]
    return days


def fetch_esogu(month):
    return merge_with_existing("esogu", month, esogu_page_days())


# ==========================================================================
# İZMİR
# ==========================================================================

# --------------------------------------------------------------------------
# Ege: aylık Word (.docx) dosyaları. Sayfadaki bağlantılar "Aralık Ayı Öğle
# Yemeği Menüsü" gibi; dosya adları düzensiz olduğundan bağlantı metninden
# bulunur. Belgede tek tablo var: her hücre "01\nÇORBA\nYEMEK...\nCAL: 1500 kcal".
# Kahvaltı eski .doc biçiminde, okunmuyor.
# --------------------------------------------------------------------------
EGE_URL = "https://sksdb.ege.edu.tr/tr-8417/aylik_yemek_menuleri.html"
EGE_MENUS = (
    ("vejeteryan öğle", "lunchVegetarian"),
    ("vejeteryan akşam", "dinnerVegetarian"),
    ("öğle yemeği", "lunch"),
    ("akşam yemeği", "dinner"),
)
TR_MONTH_NAMES = ("ocak", "şubat", "mart", "nisan", "mayıs", "haziran",
                  "temmuz", "ağustos", "eylül", "ekim", "kasım", "aralık")


def http_get_bytes(url, attempts=3):
    return http_fetch(url, attempts)[0]


def ege_links(page, month):
    """{"lunch": url, ...}: o ayın bağlantıları (vegan ve glutensiz alınmaz)."""
    name = TR_MONTH_NAMES[month.month - 1]
    links = {}
    for href, text in re.findall(r'<a[^>]+href="([^"]+\.docx)"[^>]*>(.*?)</a>', page, re.S):
        title = _tr_lower(clean(text))
        if not title.startswith(f"{name} ay") or "vegan" in title or "glutensiz" in title:
            continue
        for key, meal in EGE_MENUS:
            if key in title and meal not in links:
                links[meal] = urllib.parse.urljoin(EGE_URL, html.unescape(href))
                break
    return links


def parse_ege_docx(data, month):
    """Word tablosundaki günler: {"2026-12-01": [...]}. Belgenin başlığındaki yıl
    istenen aya uymuyorsa (geçen yılın dosyası) boş döner."""
    import io
    import zipfile

    xml = zipfile.ZipFile(io.BytesIO(data)).read("word/document.xml").decode("utf-8")
    text_of = lambda frag: html.unescape("".join(re.findall(r"<w:t[^>]*>([^<]*)</w:t>", frag)))
    title = " ".join(text_of(p) for p in re.findall(r"<w:p[ >].*?</w:p>", xml.split("<w:tbl>")[0], re.S))
    year = re.search(r"(20\d\d)", title)
    if year and int(year.group(1)) != month.year:
        return {}
    days = {}
    for cell in re.findall(r"<w:tc>.*?</w:tc>", xml, re.S):
        lines = [text_of(p).strip() for p in re.findall(r"<w:p[ >].*?</w:p>", cell, re.S)]
        lines = [l for l in lines if l]
        if not lines or not re.fullmatch(r"\d{1,2}", lines[0]):
            continue
        items = [re.sub(r"\s+", " ", l) for l in lines[1:] if not re.match(r"CAL\s*:", l, re.I)]
        try:
            day = date(month.year, month.month, int(lines[0]))
        except ValueError:
            continue
        if items:
            days[day.isoformat()] = items
    return days


def fetch_ege(month):
    links = ege_links(http_get(EGE_URL), month)
    if "lunch" not in links:
        return None
    days = {}
    for meal, url in links.items():
        time.sleep(POLITE_DELAY)
        for day, items in parse_ege_docx(http_get_bytes(url), month).items():
            days.setdefault(day, {})[meal] = items
    return [{"date": d, **days[d]} for d in sorted(days)]


# ==========================================================================
# BURSA
# ==========================================================================

# --------------------------------------------------------------------------
# Bursa Uludağ: tek sayfada günlük/haftalık/aylık sekmeler. Aylık sekmede
# Öğrenci (öğle + akşam), Vejetaryen (öğle + akşam), Personel ve Kahvaltı
# bölümleri; her gün bir kart: <small>1.12.2026</small> ... <p>Yemek (1,4)</p>.
# Parantezdeki sayılar alerjen kodları, atılır.
# --------------------------------------------------------------------------
ULUDAG_URL = "https://uludag.edu.tr/yemek"


def _uludag_cards(section):
    days = {}
    for card in re.split(r'<div class="card h-100">', section)[1:]:
        when = re.search(r"<small>\s*(\d{1,2})\.(\d{1,2})\.(\d{4})\s*</small>", card)
        if not when:
            continue
        d, mo, y = (int(x) for x in when.groups())
        items = []
        for p in re.findall(r"<p>(.*?)</p>", card, re.S):
            text = re.sub(r"\(\s*[\d,\s]+\)\s*$", "", clean(p)).strip()
            if text:
                items.append(text)
        if items:
            days[date(y, mo, d).isoformat()] = items
    return days


def _uludag_region(page, name):
    match = re.search(rf"#region[^>]*{name} aylık(.*?)#endregion", page, re.S | re.I)
    return match.group(1) if match else ""


def parse_uludag(page):
    days = {}

    def put(meal, found):
        for day, items in found.items():
            days.setdefault(day, {})[meal] = items

    for region, (lunch, dinner) in (("ÖĞRENCİ", ("lunch", "dinner")),
                                    ("VEJETARYEN", ("lunchVegetarian", "dinnerVegetarian"))):
        body = _uludag_region(page, region)
        lunch_part, _, dinner_part = body.partition(">Akşam Yemeği<")
        put(lunch, _uludag_cards(lunch_part))
        put(dinner, _uludag_cards(dinner_part))
    put("breakfast", _uludag_cards(_uludag_region(page, "Kahvaltı Menüsü")))
    return days


@functools.lru_cache(maxsize=1)
def uludag_page_days():
    return parse_uludag(http_get(ULUDAG_URL))


def fetch_uludag(month):
    return merge_with_existing("uludag", month, uludag_page_days())


# ==========================================================================
# SAKARYA
# ==========================================================================

# --------------------------------------------------------------------------
# Sakarya: gün başına POST /Home/GetirGunlukMenu (year, month, day). Dönen
# HTML'de "normalmenu" (genel) ve "diyetmenu" bölümleri; yemekler
# "Gar. Tavuk Döner - 172 kcal" biçiminde. Tek öğün (öğle) yayınlanıyor.
# Genel menüde "ETSİZ ... (MERKEZ YEMEKHANEDE)" satırı, etli yemeğin etsiz
# karşılığı; vejetaryen menü onunla kurulur.
# --------------------------------------------------------------------------
SAKARYA_URL = "https://menu.sabis.sakarya.edu.tr/Home/GetirGunlukMenu"


def _sakarya_items(block):
    items = []
    for li in re.findall(r'class="menuYemekListesi_\d+[^"]*"[^>]*>(.*?)</', block, re.S):
        text = clean(li)
        kcal = re.search(r"-\s*(\d+)\s*kcal", text)
        name = re.sub(r"\s*-\s*\d+\s*kcal\s*$", "", text).strip()
        if name:
            items.append(f"{name} ({kcal.group(1)} kcal)" if kcal and kcal.group(1) != "0" else name)
    return items


def parse_sakarya_day(page):
    normal = page.split("normalmenu", 1)[-1].split("diyetmenu", 1)[0] if "normalmenu" in page else ""
    items = _sakarya_items(normal)
    if not items:
        return {}
    etsiz = [i for i in items if "ETSİZ" in i.upper() or "MERKEZ YEMEKHANE" in i.upper()]
    lunch = [i for i in items if i not in etsiz]
    entry = {"lunch": lunch}
    if etsiz:
        veg = re.sub(r"\s*\(MERKEZ YEMEKHANEDE\)", "", etsiz[0], flags=re.I).strip()
        # Etsiz satır hangi etli yemeğin karşılığıysa (ortak kelime) onun yerine geçer.
        words = {w for w in _tr_lower_basic(veg).split() if len(w) > 3} - {"etsiz", "yemeği", "yemegi"}
        match = next((i for i, item in enumerate(lunch)
                      if words & set(_tr_lower_basic(item).split())), None)
        if match is None:
            entry["lunchVegetarian"] = _with_vegetarian_main(lunch, veg)
        else:
            entry["lunchVegetarian"] = [*lunch[:match], veg, *lunch[match + 1:]]
    return entry


def fetch_sakarya_day(day):
    body = urllib.parse.urlencode({"year": day.year, "month": day.month, "day": day.day}).encode()
    request = urllib.request.Request(SAKARYA_URL, data=body, headers={"User-Agent": USER_AGENT})
    for attempt in range(1, 4):
        try:
            with urllib.request.urlopen(request, timeout=30) as response:
                page = response.read().decode("utf-8")
            break
        except (urllib.error.URLError, ConnectionError, TimeoutError):
            if attempt == 3:
                raise
            time.sleep(2 * attempt)
    time.sleep(POLITE_DELAY)
    return parse_sakarya_day(page)


def fetch_sakarya(month):
    return fetch_day_by_day("sakarya", month, fetch_sakarya_day)


# Okul siteleri GitHub sunucularından arada hiç açılmıyor (zaman aşımı,
# bağlantı reddi, 5xx). Bu bir "ağ hatası"dır: o ayın dosyası zaten varsa iş
# kırmızı olmaz, sadece uyarı düşülür; bir sonraki çalışma günceller.
# Ayrıştırma hatası (site tasarımı değişti, JSON yerine HTML döndü vb.) ise
# gerçek bozulmadır ve işi kırmızı yapar. İkisinde de hangi okul olduğu
# Actions özetinde (annotation) görünür, log açmaya gerek kalmaz.
def is_network_error(error):
    return isinstance(error, (urllib.error.URLError, ConnectionError, TimeoutError))


def annotate(level, uni, message):
    """GitHub Actions özetinde okul adıyla görünen not (::error / ::warning)."""
    if os.environ.get("GITHUB_ACTIONS") == "true":
        text = str(message).replace("%", "%25").replace("\r", "%0D").replace("\n", "%0A")
        print(f"::{level} title={uni}::{text}", flush=True)


SOURCES = {
    "ytu": (fetch_ytu, "sks.yildiz.edu.tr"),
    "iu": (fetch_iu, "sks.istanbul.edu.tr"),
    "boun": (fetch_boun, "yemekhane.bogazici.edu.tr"),
    "gsu": (fetch_gsu, "sks.gsu.edu.tr"),
    "itu": (fetch_itu, "bidb.itu.edu.tr"),
    "marmara": (fetch_marmara, "sks.marmara.edu.tr"),
    "odtu": (fetch_odtu, "kafeterya.metu.edu.tr"),
    "hacettepe": (fetch_hacettepe, "beslenme.hacettepe.edu.tr"),
    "gazi": (fetch_gazi, "mediko.gazi.edu.tr"),
    "bilkent": (fetch_bilkent, "bais.bilkent.edu.tr"),
    "esogu": (fetch_esogu, "yemekhane.ogu.edu.tr"),
    "ege": (fetch_ege, "sksdb.ege.edu.tr"),
    "uludag": (fetch_uludag, "uludag.edu.tr"),
    "sakarya": (fetch_sakarya, "menu.sabis.sakarya.edu.tr"),
}


def months_to_sync(now):
    this_month = now.date().replace(day=1)
    next_month = (this_month + timedelta(days=32)).replace(day=1)
    return [this_month, next_month]


def write_if_changed(path, payload):
    text = json.dumps(payload, ensure_ascii=False, indent=1) + "\n"
    if path.exists() and path.read_text(encoding="utf-8") == text:
        return False
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text, encoding="utf-8")
    return True


def sync(uni, month):
    fetcher, host = SOURCES[uni]
    data = fetcher(month)
    if not data:
        return "henüz yayınlanmamış, atlandı"
    payload = data if uni == "ytu" else {"source": host, "days": data}
    path = ROOT / uni / f"{uni}-{month:%Y-%m}.json"
    changed = write_if_changed(path, payload)
    return f"{'güncellendi' if changed else 'değişiklik yok'} ({len(data)} gün)"


def main(argv):
    unis = argv or list(SOURCES)
    unknown = [u for u in unis if u not in SOURCES]
    if unknown:
        print(f"Bilinmeyen üniversite: {', '.join(unknown)}. Seçenekler: {', '.join(SOURCES)}")
        return 2

    failed = False
    months = months_to_sync(datetime.now(ISTANBUL))
    for uni in unis:
        for month in months:
            label = f"{uni} {month:%Y-%m}"
            try:
                print(f"{label}: {sync(uni, month)}", flush=True)
            except Exception as error:  # bir kaynak bozulsa da diğerleri devam etsin
                if is_network_error(error):
                    # Bu çalışmada ulaşılamadı. Bu ayın dosyası hiç yoksa kırmızı;
                    # varsa (ya da sadece gelecek ay ise) uyarı yeter. Site
                    # kapalıyken diğer ayı denemek sadece süreyi uzatır.
                    has_file = (ROOT / uni / f"{uni}-{month:%Y-%m}.json").exists()
                    missing = month == months[0] and not has_file
                    print(f"{label}: ulaşılamadı ({error})", flush=True)
                    annotate("error" if missing else "warning", uni, f"{label}: ulaşılamadı ({error})")
                    failed = failed or missing
                    break
                print(f"{label}: HATA {type(error).__name__}: {error}", flush=True)
                annotate("error", uni, f"{label}: {type(error).__name__}: {error}")
                failed = True
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
