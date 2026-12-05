"""İl il KYK yemek listesi CSV'lerini uygulamanın biçimine çevirir.

    python3 tool/kyk_csv_import.py ~/Downloads/*_kyk_*.csv

Girdi (ör. ankara_kyk_aralik_2026_yemek_listesi.csv):
    Sehir,Tarih,Tarih_Metin,Gun,Ogun,Yemek_1..Yemek_5,Standart_Ekler,Tum_Menu

Çıktı: data/kyk<il>/kyk<il>-YYYY-MM.csv (tarih,ogun,yemek,kcal), il adı Türkçe
harfsiz ("Eskişehir" → kykeskisehir). İstanbul atlanır: data/kyk/ resmi
listeden elle giriliyor.

- "Mercimek Çorbası/Kremalı Mantar Çorba" gibi seçenekler " / " ile ayrılır;
  "Siyah/Yeşil Zeytin" gibi tek yemek olanlara dokunulmaz.
- Uygulamanın ayrıştırıcısı tırnak bilmediği için tırnaklar atılır (yemek
  adındaki virgül sorun değil, son sütun kalori olarak okunur).
- Çeyrek ekmek ve 500 ml su her gün var, yazılmaz.
"""

import csv
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent / "data"
MEALS = {"Kahvaltı": "kahvalti", "Akşam Yemeği": "aksam"}
TR_ASCII = str.maketrans("çÇğĞıIİiöÖşŞüÜ", "ccggiiiioossuu")


def slug(city):
    return re.sub(r"[^a-z]", "", city.translate(TR_ASCII).lower())


def split_options(text):
    """"A Çorba/B Çorba" → "A Çorba / B Çorba"; "Siyah/Yeşil Zeytin" aynı kalır."""
    text = re.sub(r"(\S)\(", r"\1 (", text.strip())
    parts = [p.strip() for p in text.split("/")]
    out = parts[0]
    for part in parts[1:]:
        left = out.split(" / ")[-1].split("/")[-1]
        same_dish = (
            len(left.split()) == 1
            and (re.search(r"l[ıiuü]$", left) or left in ("Siyah", "Yeşil", "Beyaz", "Fırın"))
            and left != "Brokoli"
            and len(part.split()) >= 2
        )
        out += ("/" if same_dish else " / ") + part
    return out.replace('"', "")


def convert(path):
    rows = list(csv.DictReader(open(path, encoding="utf-8-sig")))
    if not rows:
        return None
    city = rows[0]["Sehir"].strip()
    if slug(city) == "istanbul":
        return f"{path.name}: İstanbul atlandı (data/kyk/ elle giriliyor)"
    by_month = {}
    for r in rows:
        meal = MEALS.get(r["Ogun"].strip())
        if not meal:
            continue
        for i in range(1, 6):
            dish = (r.get(f"Yemek_{i}") or "").strip()
            if dish:
                by_month.setdefault(r["Tarih"][:7], []).append(
                    f"{r['Tarih']},{meal},{split_options(dish)},")
    written = []
    for month, lines in sorted(by_month.items()):
        sid = "kyk" + slug(city)
        out = ROOT / sid / f"{sid}-{month}.csv"
        out.parent.mkdir(parents=True, exist_ok=True)
        out.write_text(
            f"# KYK {city} {month} kahvaltı ve akşam menüsü.\n"
            "# Kalori yok. Seçenekli öğünler ' / ' ile tek satırda. "
            "Çeyrek ekmek ve 500 ml su her gün var, yazılmadı.\n"
            "tarih,ogun,yemek,kcal\n" + "\n".join(lines) + "\n",
            encoding="utf-8",
        )
        written.append(f"{out.relative_to(ROOT.parent)} ({len({l[:10] for l in lines})} gün)")
    return f"{path.name}: " + ", ".join(written)


def main(argv):
    if not argv:
        print(__doc__)
        return 2
    for name in argv:
        print(convert(pathlib.Path(name)))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
