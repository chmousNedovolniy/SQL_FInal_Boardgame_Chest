-- Подберите мне таких игроков, что они согласятся играть в мой высокоуровневый кампейн
-- Загвоздка - у некоторых предпочтений нет, а значит мы считаем их согласными на всё

SELECT
    r.id,
    m.name AS player_name,
    m.telegram_handle,
    r.min_level,
    r.info
FROM Requests r
JOIN Members m ON r.player_name = m.name
WHERE 
    -- Условие по системе: если :system_name = NULL, берём все записи
    (r.system_name = :'system_name' OR :'system_name' IS NULL)
    -- Условие по уровню: если :min_level = NULL, берём все записи;
    -- иначе — только где min_level <= заданному значению
    AND (
        :'min_level' IS NULL
        OR r.min_level <= :min_level
        OR r.min_level IS NULL  -- учитываем NULL в таблице
);

