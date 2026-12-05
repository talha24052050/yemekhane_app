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
data/msgsu/ ve data/kyk/ klasörlerine konuyor.
"""

import calendar
import functools
import html
import json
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


def http_get(url, attempts=3):
    """GET; geçici ağ hatalarında (bağlantı sıfırlandı vb.) artan beklemeyle tekrar dener."""
    request = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
    for attempt in range(1, attempts + 1):
        try:
            with urllib.request.urlopen(request, timeout=30) as response:
                return response.read().decode("utf-8")
        except (urllib.error.URLError, ConnectionError, TimeoutError):
            if attempt == attempts:
                raise
            time.sleep(2 * attempt)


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
        body = json.loads(http_get(url))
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

SOURCES = {
    "ytu": (fetch_ytu, "sks.yildiz.edu.tr"),
    "iu": (fetch_iu, "sks.istanbul.edu.tr"),
    "boun": (fetch_boun, "yemekhane.bogazici.edu.tr"),
    "gsu": (fetch_gsu, "sks.gsu.edu.tr"),
    "itu": (fetch_itu, "bidb.itu.edu.tr"),
    "marmara": (fetch_marmara, "sks.marmara.edu.tr"),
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
    for uni in unis:
        for month in months_to_sync(datetime.now(ISTANBUL)):
            label = f"{uni} {month:%Y-%m}"
            try:
                print(f"{label}: {sync(uni, month)}", flush=True)
            except Exception as error:  # bir kaynak bozulsa da diğerleri devam etsin
                print(f"{label}: HATA {error}", flush=True)
                failed = True
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
