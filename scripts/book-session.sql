-- Попробуем забронировать сессию
-- Придется разобраться с транзакциями и прокидываниями переменных внутрь, и, честно говоря, я не уверен, что у меня всё полностью получилось

BEGIN;

-- 1. Проверяем существование сессии и блокируем строку
-- Если строки нет — ON_ERROR_STOP прервёт транзакцию
SELECT
    available_spots
FROM Sessions
WHERE id = :session_id
FOR UPDATE;

-- 2. Сохраняем текущее значение available_spots в переменную psql
-- Используем подзапрос, чтобы гарантировать одну строку
SELECT
    (SELECT available_spots FROM Sessions WHERE id = :session_id)
\gset initial_

-- 3. Пытаемся забронировать место
UPDATE Sessions
SET available_spots = available_spots - 1
WHERE id = :session_id
  AND available_spots > 0;

-- 4. Проверяем результат
WITH current_state AS (
    SELECT available_spots
    FROM Sessions
    WHERE id = :session_id
)
SELECT
    CASE
        WHEN (SELECT available_spots FROM current_state) = :initial - 1
        THEN 'Успешно забронировано! Осталось мест: ' || (SELECT available_spots FROM current_state)
        ELSE 'Нет свободных мест или сессия не существует'
    END AS result;


-- 5. Принудительный откат при ошибке
-- Если бронь не прошла, запрос вернёт NULL ON_ERROR_STOP вызовет ROLLBACK
SELECT
    CASE
        WHEN NOT EXISTS (
            SELECT 1 FROM Sessions
            WHERE id = :session_id
              AND available_spots = :initial - 1
        )
        THEN NULL
    END;

COMMIT;