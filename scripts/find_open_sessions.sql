-- Параметры (переопределяются при запуске):
-- :max_complexity — макс. сложность системы (1–5)
-- :max_duration — макс. длительность сессии (в часах)
-- :min_available — мин. число свободных мест
-- Хотим попробовать выдать подходящие сессии по критериям сложности, продолжительности и числа свободных мест
-- Ориентир на новичков - им хочется полегче, покороче и друзей с собой побольше


SELECT
    s.title AS "Сессия",
    s.start_time AS "Начало",
    s.duration AS "Длительность (ч)",
    (s.max_players - s.available_spots) AS "Занято мест",
    s.available_spots AS "Свободных мест",
    sys.name AS "Система",
    sys.complexity AS "Сложность системы",
    m.name AS "Мастер",
    m.telegram_handle AS "Контакт мастера"
FROM Sessions s
JOIN Systems sys ON s.system_name = sys.name
JOIN Members m ON s.master_name = m.name
WHERE
    s.available_spots >= :min_available          -- Минимум свободных мест
    AND s.duration <= :max_duration             -- Максимальная длительность
    AND sys.complexity <= :max_complexity       -- Максимальная сложность системы
    AND s.start_time > CURRENT_TIMESTAMP        -- Только будущие сессии
ORDER BY
    s.start_time ASC;                            -- Сортировка по времени начала
