"""Большой набор тестовых данных: 120 ВЫДУМАННЫХ вузов и несколько сотен программ.

Все названия, цифры и требования вымышлены. Только для разработки.
Добавляет данные поверх существующих, ничего не удаляет. Повторный запуск ничего не делает.

    docker compose exec api python seed_large.py
"""

import random

from app.database import SessionLocal
from app.models import Campus, Country, FieldOfStudy, Photo, Program, University
from seed import SEASONS, build_requirements

# код: (название, валюта, города)
COUNTRIES = {
    "BE": ("Belgium", "EUR", ["Leuven", "Ghent", "Antwerp"]),
    "GB": ("United Kingdom", "GBP", ["Bristol", "Leeds", "Glasgow", "York"]),
    "NL": ("Netherlands", "EUR", ["Utrecht", "Leiden", "Groningen"]),
    "IT": ("Italy", "EUR", ["Bologna", "Turin", "Padua"]),
    "CH": ("Switzerland", "CHF", ["Basel", "Lausanne", "Bern"]),
    "CA": ("Canada", "CAD", ["Vancouver", "Montreal", "Ottawa"]),
    "DE": ("Germany", "EUR", ["Berlin", "Munich", "Heidelberg", "Aachen"]),
    "FR": ("France", "EUR", ["Lyon", "Grenoble", "Toulouse"]),
    "ES": ("Spain", "EUR", ["Madrid", "Valencia", "Granada"]),
    "US": ("United States", "USD", ["Boston", "Austin", "Seattle", "Chicago"]),
    "SE": ("Sweden", "SEK", ["Lund", "Uppsala", "Gothenburg"]),
    "JP": ("Japan", "JPY", ["Kyoto", "Osaka", "Sendai"]),
}

FIELDS = {
    "economics": "Economics",
    "physics": "Physics",
    "computer_science": "Computer Science",
    "urban_studies": "Urban Studies",
    "medicine": "Medicine",
    "law": "Law",
    "psychology": "Psychology",
    "design": "Design",
}

# примерный масштаб цен в местной валюте (1 = евро)
PRICE_SCALE = {"EUR": 1, "GBP": 1, "CHF": 1, "USD": 1.5, "CAD": 1.5, "SEK": 11, "JPY": 160}

NAME_PATTERNS = ["Mock University of {}", "{} Test Institute", "{} Sample College"]
UNIVERSITY_COUNT = 120


def maybe(value, missing_chance=0.12):
    """Иногда возвращает None, чтобы проверять "No data"."""
    return None if random.random() < missing_chance else value


def make_program(campus, field, currency):
    scale = PRICE_SCALE[currency]
    rank = maybe(random.randint(1, 500))
    # после 50-го места QS часто даёт диапазон
    rank_min, rank_max = rank, rank
    if rank and rank > 50:
        rank_min = (rank - 1) // 50 * 50 + 1
        rank_max = rank_min + 49

    ielts = maybe(random.choice([5.5, 6.0, 6.5, 7.0, 7.5]))
    sat = maybe(random.randrange(1100, 1510, 10), missing_chance=0.4)

    return Program(
        program_name=field.name,
        campus=campus,
        field=field,
        degree=random.choice(["BSc", "BA", "BEng"]),
        apply_url="https://example.com/apply",
        qs_subject=field.name if rank else None,
        qs_year=2026 if rank else None,
        qs_rank_min=rank_min,
        qs_rank_max=rank_max,
        cost_tuition=maybe(round(random.randrange(1000, 35000, 500) * scale)),
        cost_food_transport=maybe(round(random.randrange(3000, 7000, 200) * scale), 0.05),
        cost_housing=maybe(round(random.randrange(4000, 14000, 200) * scale), 0.05),
        cost_currency=currency,
        mode=maybe(random.choice(["smooth", "balanced", "focused"])),
        study_hours_per_week=maybe(random.randint(15, 40)),
        holidays_weeks_per_year=maybe(random.randint(10, 18)),
        duration_years=random.choice([3, 3, 4]),
        housing=maybe(random.choice(["guaranteed", "not_guaranteed"])),
        alumni=["Alumni Name 1", "Alumni Name 2"],
        future=["Analyst", "Researcher"],
        admission=build_requirements(ielts, sat),
        # у части программ нет фото
        photo_rows=[
            Photo(url=f"https://picsum.photos/seed/{random.randint(1, 10**6)}/800/600", position=i)
            for i in range(random.choice([0, 1, 2, 3]))
        ],
    )


def get_or_create(db, model, key, **values):
    row = db.get(model, key)
    if row is None:
        row = model(**values)
        db.add(row)
    return row


def seed_large(db):
    random.seed(42)  # у тебя и у брата получатся одинаковые данные

    countries = {
        code: get_or_create(db, Country, code, code=code, name=name)
        for code, (name, _, _) in COUNTRIES.items()
    }
    fields = [
        get_or_create(db, FieldOfStudy, id_, id=id_, name=name)
        for id_, name in FIELDS.items()
    ]

    places = [(code, city) for code, (_, _, cities) in COUNTRIES.items() for city in cities]
    names = [(pattern, place) for pattern in NAME_PATTERNS for place in places]
    random.shuffle(names)

    for pattern, (code, city) in names[:UNIVERSITY_COUNT]:
        campus = Campus(
            university=University(name=pattern.format(city), website="https://example.com"),
            city=city,
            country=countries[code],
            seasons=SEASONS,
            nature=random.sample(["parks", "river", "lakes", "forest", "sea", "mountains"], 2),
            city_type=random.choice(["University town", "Big city", "Small town"]),
            description=random.choice(["Large green campus", "City-centre campus", "Compact campus"]),
        )
        db.add(campus)
        for field in random.sample(fields, random.randint(1, 5)):
            db.add(make_program(campus, field, COUNTRIES[code][1]))

    db.commit()


if __name__ == "__main__":
    with SessionLocal() as db:
        if db.query(University).filter(University.name.like("Mock University of %")).count():
            print("Large data already seeded")
        else:
            seed_large(db)
            print(f"Done: {db.query(University).count()} universities, {db.query(Program).count()} programs")
