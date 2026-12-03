from app.database import SessionLocal
from app.models import Campus, Country, FieldOfStudy, Program, University, Photo

db = SessionLocal()

if db.query(University).count() == 0:
    be = Country(code="BE", name="Belgium")
    gb = Country(code="GB", name="United Kingdom")
    economics = FieldOfStudy(id="economics", name="Economics")
    physics = FieldOfStudy(id="physics", name="Physics")
    leuven = Campus(city="Leuven", country=be, university=University(name="KU Leuven"))
    coventry = Campus(city="Coventry", country=gb, university=University(name="University of Warwick"))
    db.add_all([
        Program(
            program_name="Economics", campus=leuven, field=economics,
            qs_subject="Economics & Econometrics", qs_year=2026,
            qs_rank_min=51, qs_rank_max=100,
            cost_amount=15000, cost_currency="EUR",
            photo_rows=[
                Photo(url="https://picsum.photos/seed/leuven1/800/600", position=0),
                Photo(url="https://picsum.photos/seed/leuven2/800/600", position=1),
            ],
        ),
        Program(program_name="Physics", campus=leuven, field=physics),  # всё пустое
        Program(
            program_name="Economics", campus=coventry, field=economics,
            qs_subject="Economics & Econometrics", qs_year=2026,
            qs_rank_min=25, qs_rank_max=25,
            cost_amount=28000, cost_currency="GBP",
        ),
    ])
    db.commit()
    print("Seeded")
else:
    print("Already seeded")

db.close()