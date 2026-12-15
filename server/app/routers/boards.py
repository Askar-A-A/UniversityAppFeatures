"""Доски: STUB для фронтенда.

Контракт финальный, логики нет: каждый эндпоинт возвращает фиксированный пример.
Ничего не сохраняется, база не используется. Нужен только токен.
Когда будем делать настоящую логику, меняется только этот файл.
"""

from datetime import datetime, timezone

from fastapi import APIRouter, Depends, HTTPException, Response

from app.models import User
from app.routers.auth import get_current_user
from app.schemas import (
    BoardDetailOut,
    BoardItemIn,
    BoardNameIn,
    BoardRefOut,
    BoardsOut,
    BoardSummaryOut,
    MemberIn,
    MemberOut,
    NoteIn,
    NoteOut,
)

router = APIRouter(tags=["boards (stub)"])

NOW = datetime(2026, 12, 15, 10, 0, tzinfo=timezone.utc)


def _program(pid: int, university: str, program: str, city: str) -> dict:
    return {
        "id": pid,
        "program_name": program,
        "degree": "bachelor",
        "country": {"code": "GB", "name": "United Kingdom"},
        "city": city,
        "field": {"id": "economics", "name": "Economics"},
        "photos": [
            f"https://picsum.photos/seed/plgrm{pid}a/800/600",
            f"https://picsum.photos/seed/plgrm{pid}b/800/600",
        ],
        "qs": {"subject": "Economics", "year": 2026, "rank": {"min": 10 * pid, "max": 10 * pid + 9}},
        "university": {"id": pid, "name": university},
        "vibe": {"title": "Good Will Hunting", "imdb_url": "https://www.imdb.com/title/tt0119217/"},
        "mode": "balanced",
        "cost_per_year": {"amount": 20000 + pid * 1000, "currency": "GBP"},
    }


PROGRAMS = [
    _program(1, "University of Warwick", "Economics", "Coventry"),
    _program(2, "KU Leuven", "Business Economics", "Leuven"),
    _program(3, "University of Bristol", "Economics and Finance", "Bristol"),
]

ALICE = {"id": 2, "username": "alice"}
COVERS = [p["photos"][0] for p in PROGRAMS]

# id -> (name, is_system, role, индексы PROGRAMS)
BOARDS = {
    1: ("Saved", True, "owner", [0, 1, 2]),
    2: ("Budget picks", False, "owner", [0, 1]),
    3: ("For parents", False, "owner", [2]),
    4: ("Empty board", False, "owner", []),
    5: ("Shared with me", False, "member", [1]),
}


def _summary(board_id: int, name: str | None = None) -> dict:
    if board_id not in BOARDS:
        raise HTTPException(404, "Board not found")
    stored_name, is_system, role, idx = BOARDS[board_id]
    return {
        "id": board_id,
        "name": name or stored_name,
        "is_system": is_system,
        "item_count": len(idx),
        "covers": [COVERS[i] for i in idx][:4],
        "role": role,
    }


def _detail(board_id: int, user: User) -> dict:
    summary = _summary(board_id)
    note = {
        "id": 1,
        "author": ALICE,
        "text": "Check the entry requirements",
        "created_at": NOW,
    }
    items = [
        {
            "program": PROGRAMS[i],
            "added_at": NOW,
            "notes": [note] if board_id == 2 and i == 0 else [],
        }
        for i in BOARDS[board_id][3]
    ]
    owner = {"id": user.id, "username": user.username}
    return {
        **summary,
        "owner": owner if summary["role"] == "owner" else ALICE,
        "members": [ALICE] if board_id in (2, 5) else [],
        "items": items,
    }


# ---------- список и создание ----------


@router.get("/boards", response_model=BoardsOut)
def list_boards(user: User = Depends(get_current_user)):
    return {
        "saved": _summary(1),
        "boards": [_summary(i) for i in (2, 3, 4, 5)],
    }


@router.post("/boards", response_model=BoardSummaryOut, status_code=201)
def create_board(data: BoardNameIn, user: User = Depends(get_current_user)):
    return {
        "id": 99,
        "name": data.name,
        "is_system": False,
        "item_count": 0,
        "covers": [],
        "role": "owner",
    }


# ---------- закладки (Saved) ----------


@router.put("/saved/{program_id}", response_model=BoardSummaryOut)
def save_program(program_id: int, user: User = Depends(get_current_user)):
    return _summary(1)


@router.delete("/saved/{program_id}", response_model=BoardSummaryOut)
def unsave_program(program_id: int, user: User = Depends(get_current_user)):
    return _summary(1)


@router.get("/programs/{program_id}/boards", response_model=list[BoardRefOut])
def boards_with_program(program_id: int, user: User = Depends(get_current_user)):
    return [
        {"id": 1, "name": "Saved", "is_system": True},
        {"id": 2, "name": "Budget picks", "is_system": False},
    ]


# ---------- одна доска ----------


@router.get("/boards/{board_id}", response_model=BoardDetailOut)
def get_board(board_id: int, user: User = Depends(get_current_user)):
    return _detail(board_id, user)


@router.patch("/boards/{board_id}", response_model=BoardSummaryOut)
def rename_board(
    board_id: int, data: BoardNameIn, user: User = Depends(get_current_user)
):
    return _summary(board_id, name=data.name)


@router.delete("/boards/{board_id}", status_code=204)
def delete_board(board_id: int, user: User = Depends(get_current_user)):
    return Response(status_code=204)


# ---------- состав доски ----------


@router.post("/boards/{board_id}/items", response_model=BoardDetailOut)
def add_item(
    board_id: int, data: BoardItemIn, user: User = Depends(get_current_user)
):
    return _detail(board_id, user)


@router.delete("/boards/{board_id}/items/{program_id}", response_model=BoardDetailOut)
def remove_item(
    board_id: int, program_id: int, user: User = Depends(get_current_user)
):
    return _detail(board_id, user)


@router.delete("/boards/{board_id}/items", response_model=BoardDetailOut)
def clear_board(board_id: int, user: User = Depends(get_current_user)):
    return {**_detail(board_id, user), "item_count": 0, "covers": [], "items": []}


# ---------- заметки ----------


@router.post(
    "/boards/{board_id}/items/{program_id}/notes",
    response_model=NoteOut,
    status_code=201,
)
def add_note(
    board_id: int,
    program_id: int,
    data: NoteIn,
    user: User = Depends(get_current_user),
):
    return {
        "id": 100,
        "author": {"id": user.id, "username": user.username},
        "text": data.text,
        "created_at": NOW,
    }


@router.delete(
    "/boards/{board_id}/items/{program_id}/notes/{note_id}", status_code=204
)
def delete_note(
    board_id: int,
    program_id: int,
    note_id: int,
    user: User = Depends(get_current_user),
):
    return Response(status_code=204)


# ---------- участники ----------


@router.get("/users/search", response_model=list[MemberOut])
def search_users(q: str, user: User = Depends(get_current_user)):
    return [ALICE, {"id": 3, "username": "alex"}]


@router.post("/boards/{board_id}/members", response_model=BoardDetailOut)
def invite_member(
    board_id: int, data: MemberIn, user: User = Depends(get_current_user)
):
    return _detail(board_id, user)


@router.delete("/boards/{board_id}/members/{member_id}", status_code=204)
def remove_member(
    board_id: int, member_id: int, user: User = Depends(get_current_user)
):
    return Response(status_code=204)


# ---------- PDF ----------


@router.get("/boards/{board_id}/pdf")
def board_pdf(board_id: int, user: User = Depends(get_current_user)):
    raise HTTPException(501, "PDF export is not implemented yet")
