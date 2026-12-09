# Auth API

Только email + пароль. Токен шлётся заголовком `Authorization: Bearer <token>`.

## POST /auth/register
Тело: `{ "email", "username", "password" }`
- `username`: 3–30 символов, `A-Z a-z 0-9 _`, хранится в нижнем регистре
- `password`: 8–128 символов
- 201 -> `{ access_token, token_type: "bearer", user: { id, email, username } }`
- 409: email или username заняты
- 422: невалидные поля

## POST /auth/login
Тело: `{ "email", "password" }`
- 200 -> тот же ответ, что у register
- 401: неверный email или пароль (текст один и тот же)

## GET /auth/me
Нужен токен.
- 200 -> `{ id, email, username }`
- 401: токена нет, подпись неверна или срок (7 дней) вышел

Токен живёт 7 дней. Refresh-токенов пока нет: после истечения клиент просит войти заново.
