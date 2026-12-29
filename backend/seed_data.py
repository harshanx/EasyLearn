import os
import sys
sys.path.insert(0, os.path.abspath(os.path.dirname(__file__)))

from app.database import engine, SessionLocal, Base
from app.models import User, UserRole, Student, Screening, Intervention
from app.auth import get_password_hash


def seed_database():
    print("Initializing database tables...")
    Base.metadata.create_all(bind=engine)
    db = SessionLocal()

    # 1. Seed Default Production Users
    users_data = [
        {
            "username": "admin",
            "email": "admin@easylearn.edu",
            "password": "Admin@123",
            "full_name": "System Administrator",
            "role": UserRole.ADMIN,
        },
        {
            "username": "teacher1",
            "email": "teacher@easylearn.edu",
            "password": "Teacher@123",
            "full_name": "Sarah Jenkins, M.Ed",
            "role": UserRole.TEACHER,
        },
        {
            "username": "parent1",
            "email": "parent@easylearn.edu",
            "password": "Parent@123",
            "full_name": "David Morgan",
            "role": UserRole.PARENT,
        },
        {
            "username": "student1",
            "email": "student@easylearn.edu",
            "password": "Student@123",
            "full_name": "Alex Morgan",
            "role": UserRole.STUDENT,
        },
    ]

    print("\nSeeding core user accounts...")
    user_records = {}
    for u in users_data:
        existing = db.query(User).filter((User.username == u["username"]) | (User.email == u["email"])).first()
        if not existing:
            new_user = User(
                username=u["username"],
                email=u["email"],
                hashed_password=get_password_hash(u["password"]),
                full_name=u["full_name"],
                role=u["role"],
            )
            db.add(new_user)
            db.commit()
            db.refresh(new_user)
            user_records[u["role"]] = new_user
            print(f"  + Created user: {u['username']} ({u['role'].value})")
        else:
            user_records[u["role"]] = existing
            print(f"  ✓ User already exists: {u['username']} ({u['role'].value})")

    # 2. Seed Sample Students
    parent_id = user_records.get(UserRole.PARENT).id if UserRole.PARENT in user_records else None
    teacher_id = user_records.get(UserRole.TEACHER).id if UserRole.TEACHER in user_records else None

    students_data = [
        {
            "student_id": "STU001",
            "full_name": "Alex Morgan",
            "age": 9,
            "grade": "4",
            "school": "Oakridge Elementary",
            "parent_id": parent_id,
            "teacher_id": teacher_id,
        },
        {
            "student_id": "STU002",
            "full_name": "Emma Watson",
            "age": 8,
            "grade": "3",
            "school": "Oakridge Elementary",
            "parent_id": None,
            "teacher_id": teacher_id,
        },
        {
            "student_id": "STU003",
            "full_name": "Leo Chen",
            "age": 10,
            "grade": "5",
            "school": "Oakridge Elementary",
            "parent_id": None,
            "teacher_id": teacher_id,
        },
    ]

    print("\nSeeding student profiles...")
    for s in students_data:
        existing_s = db.query(Student).filter(Student.student_id == s["student_id"]).first()
        if not existing_s:
            new_s = Student(**s)
            db.add(new_s)
            db.commit()
            print(f"  + Created student: {s['student_id']} - {s['full_name']}")
        else:
            # Update missing parent or teacher links if needed
            if existing_s.teacher_id is None and teacher_id:
                existing_s.teacher_id = teacher_id
            if existing_s.parent_id is None and parent_id:
                existing_s.parent_id = parent_id
            db.commit()
            print(f"  ✓ Student profile verified: {s['student_id']} - {s['full_name']}")

    # 3. Seed Interventions if empty
    interventions_count = db.query(Intervention).count()
    if interventions_count == 0:
        print("\nSeeding clinical intervention catalog...")
        try:
            import seed_interventions
            seed_interventions.seed_interventions()
        except Exception as e:
            print(f"  ! Error seeding interventions: {e}")
    else:
        print(f"\n✓ Clinical intervention catalog present ({interventions_count} interventions).")

    db.close()
    print("\nDatabase bootstrap completed successfully!")


if __name__ == "__main__":
    seed_database()
