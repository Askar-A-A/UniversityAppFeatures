from app.database import SessionLocal
from app.models import Program, University

db = SessionLocal()

if db.query(University).count() == 0:
    leuven = University(name="KU Leuven")
    warwick = University(name="University of Warwick")
    db.add_all([
        leuven,
        warwick,
        Program(program_name="Economics", university=leuven),
        Program(program_name="Physics", university=leuven),
        Program(program_name="Economics", university=warwick),
    ])
    db.commit()
    print("Seeded")
else:
    print("Already seeded")

db.close()