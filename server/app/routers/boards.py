"""Доски, закладки (Saved), заметки и приглашения.

Права: состав и название доски меняет только владелец; приглашённый смотрит
доску и пишет заметки. Saved есть у каждого, создаётся при первом обращении.
"""

from datetime import datetime, timezone

from fastapi import APIRouter, Depends, HTTPException, Query, Response
from sqlalchemy import delete, func, or_, select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session, selectinload

from app.database import get_db
from app.models import Board, BoardItem, BoardMember, BoardNote, Photo, Program, User
from app.routers.auth import get_current_user
from app.routers.catalog import LOAD
from app.schemas import (
    BoardDetailOut,
    BoardItemIn,
    BoardNameIn,
    BoardRefOut,
    BoardsOut,
    BoardSummaryOut,
    CompareOut,
    MemberIn,
    MemberOut,
    NoteIn,
    NoteOut,
)

router = APIRouter(tags=["boards"])


def _now() -> datetime:
    return datetime.now(timezone.utc)


# ---------- доступ к данным ----------


def _insert_once(db: Session, row) -> None:
    """Вставка, которую не ломает двойное нажатие: дубль отклоняет база."""
    try:
        with db.begin_nested():
            db.add(row)
    except IntegrityError:
        pass


def _saved(db: Session, user_id: int) -> Board:
    stmt = select(Board).where(Board.owner_id == user_id, Board.is_system)
    board = db.scalar(stmt)
    if board is None:
        _insert_once(db, Board(owner_id=user_id, name="Saved", is_system=True))
        db.commit()
        board = db.scalars(stmt).one()
    return board


def _get_board(db: Session, board_id: int, user: User) -> Board:
    """Доска, которую пользователь может видеть: своя или куда пригласили."""
    board = db.get(Board, board_id)
    if board is None or (
        board.owner_id != user.id
        and db.get(BoardMember, (board_id, user.id)) is None
    ):
        # чужая доска выглядит как несуществующая
        raise HTTPException(404, "Board not found")
    return board


def _own_board(db: Session, board_id: int, user: User) -> Board:
    board = _get_board(db, board_id, user)
    if board.owner_id != user.id:
        raise HTTPException(403, "Only the owner can do this")
    return board


def _check_program(db: Session, program_id: int) -> None:
    if db.get(Program, program_id) is None:
        raise HTTPException(404, "Program not found")


def _add_item(db: Session, board_id: int, program_id: int) -> None:
    if db.get(BoardItem, (board_id, program_id)) is None:
        _insert_once(
            db, BoardItem(board_id=board_id, program_id=program_id, added_at=_now())
        )


def _program_ids(db: Session, board_id: int) -> list[int]:
    stmt = (
        select(BoardItem.program_id)
        .where(BoardItem.board_id == board_id)
        .order_by(BoardItem.added_at, BoardItem.program_id)
    )
    return list(db.scalars(stmt))


# ---------- сборка ответов ----------


def _summary(db: Session, board: Board, user: User) -> dict:
    ids = _program_ids(db, board.id)
    first_photo: dict[int, str] = {}
    if ids:
        rows = db.execute(
            select(Photo.program_id, Photo.url)
            .where(Photo.program_id.in_(ids[:4]))
            .order_by(Photo.position)
        )
        for program_id, url in rows:
            first_photo.setdefault(program_id, url)
    return {
        "id": board.id,
        "name": board.name,
        "is_system": board.is_system,
        "item_count": len(ids),
        "covers": [first_photo[i] for i in ids[:4] if i in first_photo],
        "role": "owner" if board.owner_id == user.id else "member",
    }


def _detail(db: Session, board: Board, user: User) -> dict:
    items = db.scalars(
        select(BoardItem)
        .where(BoardItem.board_id == board.id)
        .order_by(BoardItem.added_at, BoardItem.program_id)
    ).all()
    programs = {}
    if items:
        stmt = (
            select(Program)
            .where(Program.id.in_([i.program_id for i in items]))
            .options(*LOAD)
        )
        programs = {p.id: p for p in db.scalars(stmt)}

    notes = db.scalars(
        select(BoardNote)
        .where(BoardNote.board_id == board.id)
        .order_by(BoardNote.created_at, BoardNote.id)
    ).all()
    member_ids = list(
        db.scalars(
            select(BoardMember.user_id)
            .where(BoardMember.board_id == board.id)
            .order_by(BoardMember.user_id)
        )
    )
    people_ids = {board.owner_id, *member_ids, *(n.author_id for n in notes)}
    names = dict(
        db.execute(select(User.id, User.username).where(User.id.in_(people_ids))).all()
    )

    def person(user_id: int) -> dict:
        return {"id": user_id, "username": names[user_id]}

    return {
        **_summary(db, board, user),
        "owner": person(board.owner_id),
        "members": [person(i) for i in member_ids],
        "items": [
            {
                "program": programs[item.program_id],
                "added_at": item.added_at,
                "notes": [
                    {
                        "id": n.id,
                        "author": person(n.author_id),
                        "text": n.text,
                        "created_at": n.created_at,
                    }
                    for n in notes
                    if n.program_id == item.program_id
                ],
            }
            for item in items
        ],
    }


# ---------- список и создание ----------


@router.get("/boards", response_model=BoardsOut)
def list_boards(user: User = Depends(get_current_user), db: Session = Depends(get_db)):
    """Saved отдельно, дальше свои доски и те, куда пригласили."""
    saved = _saved(db, user.id)
    invited = select(BoardMember.board_id).where(BoardMember.user_id == user.id)
    others = db.scalars(
        select(Board)
        .where(~Board.is_system, or_(Board.owner_id == user.id, Board.id.in_(invited)))
        .order_by(Board.id)
    ).all()
    return {
        "saved": _summary(db, saved, user),
        "boards": [_summary(db, b, user) for b in others],
    }


@router.post("/boards", response_model=BoardSummaryOut, status_code=201)
def create_board(
    data: BoardNameIn,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    board = Board(owner_id=user.id, name=data.name)
    db.add(board)
    db.commit()
    return _summary(db, board, user)


# ---------- закладки (Saved) ----------


@router.get("/saved/ids", response_model=list[int])
def saved_ids(user: User = Depends(get_current_user), db: Session = Depends(get_db)):
    """Все сохранённые программы одним запросом: какие закладки закрасить."""
    return _program_ids(db, _saved(db, user.id).id)


@router.put("/saved/{program_id}", response_model=BoardSummaryOut)
def save_program(
    program_id: int,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    _check_program(db, program_id)
    saved = _saved(db, user.id)
    _add_item(db, saved.id, program_id)
    db.commit()
    return _summary(db, saved, user)


@router.delete("/saved/{program_id}", response_model=BoardSummaryOut)
def unsave_program(
    program_id: int,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """Снимает закладку и убирает программу со ВСЕХ досок пользователя.
    Заметки к ней удаляет сама база (cascade)."""
    own = select(Board.id).where(Board.owner_id == user.id)
    db.execute(
        delete(BoardItem).where(
            BoardItem.board_id.in_(own), BoardItem.program_id == program_id
        )
    )
    db.commit()
    return _summary(db, _saved(db, user.id), user)


@router.get("/programs/{program_id}/boards", response_model=list[BoardRefOut])
def boards_with_program(
    program_id: int,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """В каких СВОИХ досках лежит программа (Saved идёт первой)."""
    boards = db.scalars(
        select(Board)
        .join(BoardItem, BoardItem.board_id == Board.id)
        .where(Board.owner_id == user.id, BoardItem.program_id == program_id)
        .order_by(Board.is_system.desc(), Board.id)
    ).all()
    return [{"id": b.id, "name": b.name, "is_system": b.is_system} for b in boards]


# ---------- одна доска ----------


@router.get("/boards/{board_id}", response_model=BoardDetailOut)
def get_board(
    board_id: int,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    return _detail(db, _get_board(db, board_id, user), user)


@router.patch("/boards/{board_id}", response_model=BoardSummaryOut)
def rename_board(
    board_id: int,
    data: BoardNameIn,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    board = _own_board(db, board_id, user)
    if board.is_system:
        raise HTTPException(403, "Saved cannot be renamed")
    board.name = data.name
    db.commit()
    return _summary(db, board, user)


@router.delete("/boards/{board_id}", status_code=204)
def delete_board(
    board_id: int,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """Программы остаются в Saved: там свои отдельные записи."""
    board = _own_board(db, board_id, user)
    if board.is_system:
        raise HTTPException(403, "Saved cannot be deleted")
    db.execute(delete(Board).where(Board.id == board.id))
    db.commit()
    return Response(status_code=204)


# ---------- состав доски ----------


@router.post("/boards/{board_id}/items", response_model=BoardDetailOut)
def add_item(
    board_id: int,
    data: BoardItemIn,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """Добавляет на доску, а заодно и в Saved (так в ТЗ)."""
    board = _own_board(db, board_id, user)
    _check_program(db, data.program_id)
    saved = _saved(db, user.id)
    _add_item(db, board.id, data.program_id)
    _add_item(db, saved.id, data.program_id)
    db.commit()
    return _detail(db, board, user)


@router.delete("/boards/{board_id}/items/{program_id}", response_model=BoardDetailOut)
def remove_item(
    board_id: int,
    program_id: int,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """Убирает с ОДНОЙ доски. Для Saved есть DELETE /saved/{program_id}."""
    board = _own_board(db, board_id, user)
    if board.is_system:
        raise HTTPException(403, "Use DELETE /saved/{program_id} for Saved")
    db.execute(
        delete(BoardItem).where(
            BoardItem.board_id == board.id, BoardItem.program_id == program_id
        )
    )
    db.commit()
    return _detail(db, board, user)


@router.delete("/boards/{board_id}/items", response_model=BoardDetailOut)
def clear_board(
    board_id: int,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    board = _own_board(db, board_id, user)
    if board.is_system:
        raise HTTPException(403, "Saved cannot be cleared")
    db.execute(delete(BoardItem).where(BoardItem.board_id == board.id))
    db.commit()
    return _detail(db, board, user)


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
    db: Session = Depends(get_db),
):
    board = _get_board(db, board_id, user)
    if db.get(BoardItem, (board.id, program_id)) is None:
        raise HTTPException(404, "Program is not on this board")
    note = BoardNote(
        board_id=board.id,
        program_id=program_id,
        author_id=user.id,
        text=data.text,
        created_at=_now(),
    )
    db.add(note)
    db.commit()
    return {
        "id": note.id,
        "author": {"id": user.id, "username": user.username},
        "text": note.text,
        "created_at": note.created_at,
    }


@router.delete(
    "/boards/{board_id}/items/{program_id}/notes/{note_id}", status_code=204
)
def delete_note(
    board_id: int,
    program_id: int,
    note_id: int,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """Удалить может автор заметки или владелец доски."""
    board = _get_board(db, board_id, user)
    note = db.get(BoardNote, note_id)
    if note is None or (note.board_id, note.program_id) != (board.id, program_id):
        raise HTTPException(404, "Note not found")
    if note.author_id != user.id and board.owner_id != user.id:
        raise HTTPException(403, "Not your note")
    db.delete(note)
    db.commit()
    return Response(status_code=204)


# ---------- участники ----------


@router.get("/users/search", response_model=list[MemberOut])
def search_users(
    q: str,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """По началу username, от 2 символов, максимум 10, без себя."""
    prefix = q.strip().lower()
    if len(prefix) < 2:
        return []
    stmt = (
        select(User)
        # autoescape: "_" и "%" ищутся как обычные символы
        .where(
            func.lower(User.username).startswith(prefix, autoescape=True),
            User.id != user.id,
        )
        .order_by(User.username)
        .limit(10)
    )
    return [{"id": u.id, "username": u.username} for u in db.scalars(stmt)]


@router.post("/boards/{board_id}/members", response_model=BoardDetailOut)
def invite_member(
    board_id: int,
    data: MemberIn,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    board = _own_board(db, board_id, user)
    if board.is_system:
        raise HTTPException(403, "Saved cannot be shared")
    invited = db.scalar(
        select(User).where(User.username == data.username.strip().lower())
    )
    if invited is None:
        raise HTTPException(404, "User not found")
    if invited.id == user.id:
        raise HTTPException(400, "You are already the owner")
    if db.get(BoardMember, (board.id, invited.id)) is None:
        _insert_once(db, BoardMember(board_id=board.id, user_id=invited.id))
        db.commit()
    return _detail(db, board, user)


@router.delete("/boards/{board_id}/members/{member_id}", status_code=204)
def remove_member(
    board_id: int,
    member_id: int,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """Владелец убирает участника, участник может выйти сам."""
    board = _get_board(db, board_id, user)
    if board.owner_id != user.id and member_id != user.id:
        raise HTTPException(403, "Only the owner can remove other members")
    db.execute(
        delete(BoardMember).where(
            BoardMember.board_id == board.id, BoardMember.user_id == member_id
        )
    )
    db.commit()
    return Response(status_code=204)


# ---------- сравнение ----------


@router.get("/boards/{board_id}/compare", response_model=CompareOut)
def compare_programs(
    board_id: int,
    program_ids: list[int] = Query(min_length=2, max_length=3),
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """Полные карточки 2-3 программ с ЭТОЙ доски, в порядке запроса.
    Сравнивать может и владелец, и приглашённый."""
    board = _get_board(db, board_id, user)
    if len(set(program_ids)) != len(program_ids):
        raise HTTPException(400, "Choose different programs")

    on_board = set(
        db.scalars(
            select(BoardItem.program_id).where(
                BoardItem.board_id == board.id,
                BoardItem.program_id.in_(program_ids),
            )
        )
    )
    if on_board != set(program_ids):
        raise HTTPException(404, "Program is not on this board")

    stmt = (
        select(Program)
        .where(Program.id.in_(program_ids))
        .options(*LOAD, selectinload(Program.admission))
    )
    programs = {p.id: p for p in db.scalars(stmt)}
    return {"board_id": board.id, "programs": [programs[i] for i in program_ids]}


# ---------- PDF ----------


@router.get("/boards/{board_id}/pdf")
def board_pdf(
    board_id: int,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    _get_board(db, board_id, user)
    raise HTTPException(501, "PDF export is not implemented yet")
