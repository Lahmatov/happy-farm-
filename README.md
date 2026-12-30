# Ферма 2007

«Ферма 2007» — ферма для iPhone в духе браузерных ферм из соцсетей конца 2000-х.

- `server/` — сервер (Node 22, без зависимостей, SQLite). Запуск: `cd server && npm start`, тесты: `npm test`.
- `app/` — клиент на Flutter + Flame (iOS): вход, ферма, посадка, сбор, покупка грядок. Запуск на симуляторе: `cd app && flutter run --dart-define=API_URL=http://localhost:3000` (сервер должен быть запущен). Есть соседи, воровство урожая и животные (курица, овца, корова).

![Сцена фермы](docs/scene.png)

*Скриншот собран тестом `app/test/scene_test.dart`. Вся графика оригинальная: это 3D-модели, написанные кодом, см. `tools/sprites/README.md`.*



## Команда ИИ-агентов

Проект ведёт «студия» ИИ-агентов по модели [paperclip](https://github.com/paperclipai/paperclip): у агентов есть роли и подчинённость, задачи живут на доске Trello (Backlog → Todo → In Progress → In Review → Done), у каждой задачи два этапа контроля (ревью и одобрение), а решения о деньгах, названии, релизах и юристах принимает владелец. Подробно: [company/COMPANY.md](company/COMPANY.md), правила: [company/GOVERNANCE.md](company/GOVERNANCE.md).

## API

`POST /register {name}` → `{token, farm}`; дальше заголовок `Authorization: Bearer <token>`.

| Метод | Путь | Описание |
|---|---|---|
| GET | `/catalog` | Список культур |
| GET | `/farm` | Моя ферма |
| POST | `/plant {plot, cropId}` | Посадить |
| POST | `/harvest {plot}` | Собрать урожай |
| POST | `/unlock-plot` | Купить новую грядку |
| GET | `/animal-catalog` | Список животных |
| POST | `/animals/buy {slot, kind}` | Купить животное в загон |
| POST | `/animals/collect {slot}` | Собрать продукт |
| GET | `/friends` | Друзья |
| POST | `/friends {name}` | Отправить заявку в друзья → `{status: "sent" или "friends", friends}` |
| GET | `/friend-requests` | Входящие заявки |
| POST | `/friend-requests/:id/accept` | Принять заявку → список друзей |
| POST | `/friend-requests/:id/decline` | Отклонить заявку → оставшиеся заявки |
| POST | `/friends/:id/remove` | Удалить из друзей (у обоих) → список друзей |
| GET | `/friends/:id/farm` | Ферма друга |
| POST | `/friends/:id/steal {plot}` | Украсть у друга (по 10%, максимум 50% с грядки, один раз на вора) |

Время роста считается на сервере, клиенту доверять нельзя.

Настройки сервера: `PORT`, `DB_PATH`, `TRUST_PROXY` (сколько своих обратных прокси стоит перед сервером, обычно 1; по умолчанию 0, и заголовок `X-Forwarded-For` не учитывается). Пределы запросов: [docs/design/social-update.md](docs/design/social-update.md).
