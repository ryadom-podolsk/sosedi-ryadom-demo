# Соседи рядом — аудит Supabase

Дата проверки: 2026-12-29
Проект: `ncojmpqreannxvyvntnk` (`sosedi-ryadom`), регион `eu-central-1`.
Ветка документации: `feature/supabase-backend`.

## Что проверено

- Проект имеет статус `ACTIVE_HEALTHY`.
- В `public` существуют 6 таблиц: `profiles`, `homes`, `home_memberships`, `announcements`, `announcement_comments`, `home_messages`.
- На момент проверки каждая из 6 таблиц содержит 0 строк.
- RLS включён на всех шести таблицах. Владелец таблиц — `postgres`; FORCE ROW LEVEL SECURITY выключен.
- Security Advisor: проверка завершена, замечаний не возвращено.
- Realtime publication включает `home_messages`, `announcements`, `announcement_comments`, `home_memberships`.
- SECURITY DEFINER-функции в `private`: `add_home_creator_as_manager()`, `is_active_home_member(uuid)`, `is_home_manager(uuid)`. Владелец — `postgres`; `search_path` пустой. Функции проверки доступны authenticated; триггерная функция создания менеджера доступна только postgres.
- `prevent_home_membership_identity_change()` не SECURITY DEFINER, владелец postgres, пустой search_path; триггер запрещает менять id, home_id, user_id, role, created_at существующей записи membership.
- Политики RLS и определения функций были прочитаны из каталога PostgreSQL; подробности зафиксированы в паспорте проекта и в истории аудита.

## Найденные пункты

### 1. Разрешения на изменение столбцов

Роль `authenticated` имеет табличные права UPDATE на таблицы, а не узкие права только на безопасные столбцы. RLS-политики ограничивают строки, но не гарантируют неизменность отдельных полей.

- Для `home_memberships` неизменность идентификаторов, роли и времени создания дополнительно обеспечена BEFORE UPDATE trigger.
- Для `announcements` и `announcement_comments` нужно запретить изменение идентификаторов, автора и времени создания.
- Для `homes` нужно проверить и ограничить изменение id, created_by и created_at.
- Для `profiles` нужно запретить изменение user_id и created_at; updated_at должен обновляться контролируемо.

Рекомендуемое решение: минимальные column-level grants для UPDATE либо серверные триггеры неизменяемых полей. Выбрать и протестировать до подключения frontend. Никаких изменений в этой проверке не применялось.

### 2. Переходы статусов членства

CHECK constraint допускает значения pending, active, rejected, но не задаёт допустимые переходы между ними. Нужна отдельная логика переходов, чтобы отклонённую заявку нельзя было самовольно вернуть в active или менять статус произвольно. Проверить вместе с полномочиями менеджера дома.

### 3. Открытое чтение домов

Политика `authenticated users can discover homes` разрешает SELECT всех строк `homes` любому авторизованному пользователю. Поиск дома до вступления может требовать публичных сведений, но надо минимизировать выдаваемые поля и решить, допустимо ли показывать полный адрес.

### 4. Default privileges служебной роли

Для объектов, создаваемых ролью `postgres` в `public`, default privileges ограничены: anon/authenticated не получают автоматические права. Однако default ACL роли `supabase_admin` в `public` всё ещё включает anon и authenticated для будущих таблиц, функций и последовательностей. Изменить их текущими правами подключения не удалось. Не обходить ограничения роли; выяснить у Supabase поддерживаемый механизм и определить, создаёт ли эта служебная роль объекты приложения.

### 5. Индексы внешних ключей

Supabase Advisor сообщает 4 внешних ключа без покрывающего индекса:
- `announcement_comments(author_id)`
- `announcements(author_id)`
- `home_messages(author_id)`
- `homes(created_by)`

Это замечания уровня INFO по производительности, не уязвимости. Индексы не добавлялись.

### 6. Индексы, пока не использовавшиеся

Advisor пометил 5 индексов как неиспользованные. База практически пустая, поэтому удалять их по этому признаку сейчас нельзя.

## Статус изменений

Это read-only аудит. DDL, grants, policies, функции и данные не изменялись.
Ветка `main` не затрагивалась.
