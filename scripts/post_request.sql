-- Начинаем транзакцию для атомарности и обработки ошибок
BEGIN;

-- Вставляем данные (переменные передаются через psql -v)
INSERT INTO Requests (
    player_name,
    system_name,
    min_level,
    info
) VALUES (
    :'player_name',
    :'system_name',
    :min_level,
    :'info'
);

-- Если вставка прошла успешно, выводим сообщение
\echo Request успешно размещён!

-- Завершаем транзакцию
COMMIT;