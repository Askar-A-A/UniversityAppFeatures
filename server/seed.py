"""Тестовые данные.

ВСЕ ЦИФРЫ, ТРЕБОВАНИЯ И ИМЕНА ВЫДУМАНЫ. Только для разработки, пользователям не показывать.
"""

from app.database import SessionLocal
from app.models import (
    AdmissionRequirement,
    Campus,
    Country,
    FieldOfStudy,
    Photo,
    Program,
    University,
)

COUNTRIES = {
    "BE": "Belgium",
    "GB": "United Kingdom",
    "NL": "Netherlands",
    "IT": "Italy",
    "CH": "Switzerland",
    "CA": "Canada",
}

FIELDS = {
    "economics": "Economics",
    "physics": "Physics",
    "computer_science": "Computer Science",
    "urban_studies": "Urban Studies",
}

# ключ: (вуз, город, страна)
CAMPUSES = {
    "leuven": ("KU Leuven", "Leuven", "BE"),
    "warwick": ("University of Warwick", "Coventry", "GB"),
    "delft": ("TU Delft", "Delft", "NL"),
    "amsterdam": ("University of Amsterdam", "Amsterdam", "NL"),
    "bocconi": ("Bocconi University", "Milan", "IT"),
    "eth": ("ETH Zurich", "Zurich", "CH"),
    "toronto": ("University of Toronto", "Toronto", "CA"),
}

# кампус, программа, направление, QS (min, max), цены (обучение, еда, жильё), валюта,
# mode, IELTS, SAT. None = "нет данных" (так задумано, чтобы проверить интерфейс)
PROGRAMS = [
    ("leuven", "Economics", "economics", (51, 100), (3000, 4800, 6000), "EUR", "balanced", 6.5, None),
    ("leuven", "Physics", "physics", None, (None, None, None), None, None, None, None),
    ("warwick", "Economics", "economics", (25, 25), (28000, 4500, 7500), "GBP", "focused", 6.5, 1400),
    ("warwick", "Computer Science", "computer_science", (80, 80), (31000, 4500, 7500), "GBP", "focused", 6.5, 1450),
    ("delft", "Computer Science and Engineering", "computer_science", (40, 40), (16000, 4200, 8400), "EUR", "focused", 7.0, None),
    ("amsterdam", "Economics and Business", "economics", (60, 60), (12000, 4800, 9600), "EUR", "balanced", 6.5, 1250),
    ("amsterdam", "Urban Studies", "urban_studies", (1, 50), (12000, 4800, None), "EUR", "smooth", 6.0, None),
    ("bocconi", "Economics and Management", "economics", (16, 16), (16000, 5000, 9000), "EUR", "balanced", 6.0, 1300),
    ("eth", "Physics", "physics", (7, 7), (1500, 7000, 11000), "CHF", "focused", 7.0, None),
    ("toronto", "Computer Science", "computer_science", (12, 12), (60000, 6000, 14000), "CAD", "balanced", 6.5, 1350),
]

SEASONS = [
    {"name": "winter", "months": 3, "avg_temp_c": 3},
    {"name": "spring", "months": 3, "avg_temp_c": 10},
    {"name": "summer", "months": 3, "avg_temp_c": 18},
    {"name": "autumn", "months": 3, "avg_temp_c": 11},
]


def build_requirements(ielts, sat):
    rows = []
    if ielts is not None:
        rows.append(("ielts", "IELTS", str(ielts), ielts))
    if sat is not None:
        rows.append(("sat", "SAT", str(sat), sat))
    rows.append(("essay", "Essay", "Required", None))
    rows.append(("interview", "Interview", None, None))
    return [
        AdmissionRequirement(
            code=code, label=label, value=value, numeric_value=number, position=i
        )
        for i, (code, label, value, number) in enumerate(rows)
    ]


def seed(db):
    countries = {code: Country(code=code, name=name) for code, name in COUNTRIES.items()}
    fields = {id_: FieldOfStudy(id=id_, name=name) for id_, name in FIELDS.items()}
    campuses = {
        key: Campus(
            university=University(name=university, website="https://example.com"),
            city=city,
            country=countries[country],
            seasons=SEASONS,
            nature=["parks", "river"],
            city_type="University town",
            description="Green campus",
        )
        for key, (university, city, country) in CAMPUSES.items()
    }

    for number, row in enumerate(PROGRAMS, start=1):
        campus, name, field, qs, costs, currency, mode, ielts, sat = row
        full = mode is not None  # у "пустой" программы не заполняем ничего
        tuition, food, housing_cost = costs
        db.add(
            Program(
                program_name=name,
                campus=campuses[campus],
                field=fields[field],
                degree="BSc" if full else None,
                apply_url="https://example.com/apply" if full else None,
                qs_subject=fields[field].name if qs else None,
                qs_year=2026 if qs else None,
                qs_rank_min=qs[0] if qs else None,
                qs_rank_max=qs[1] if qs else None,
                cost_tuition=tuition,
                cost_food_transport=food,
                cost_housing=housing_cost,
                cost_currency=currency,
                mode=mode,
                study_hours_per_week=25 if full else None,
                holidays_weeks_per_year=14 if full else None,
                duration_years=3 if full else None,
                housing="not_guaranteed" if full else None,
                vibe_title="In Bruges" if campus == "leuven" and full else None,
                vibe_imdb_url="https://www.imdb.com/title/tt0780536/" if campus == "leuven" and full else None,
                alumni=["Alumni Name 1", "Alumni Name 2"] if full else [],
                future=["Analyst", "Researcher"] if full else [],
                admission=build_requirements(ielts, sat) if full else [],
                photo_rows=[
                    Photo(url=f"https://picsum.photos/seed/p{number}-{i}/800/600", position=i)
                    for i in range(2)
                ] if full else [],
            )
        )

    db.add_all([*countries.values(), *fields.values()])
    db.commit()


if __name__ == "__main__":
    with SessionLocal() as db:
        if db.query(University).count() == 0:
            seed(db)
            print("Seeded")
        else:
            print("Already seeded")
