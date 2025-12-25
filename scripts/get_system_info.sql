# Если от системы корёжит - может дело не в тебе? Посмотри отзыв, полистай отчёт, может, с другой системой повезёт

SELECT
    s.name,
    s.category,
    s.complexity,
    s.max_players,
    s.costume_required,
    s.dice_required,
    s.figurines_required,
    s.info,
    r.player_book,
    r.master_book,
    r.bestiary,
    r.character_sheet,
    -- Данные последнего отзыва
    last_review.rating AS last_review_rating,
    last_review.info AS last_review_text,
    last_review.author_name AS last_review_author
FROM Systems s
LEFT JOIN Resources r ON s.name = r.system_name
LEFT JOIN (
    SELECT
        system_name,
        rating,
        info,
        author_name
    FROM Reviews
    WHERE system_name = :'system_name'  -- фильтр по системе в подзапросе
    ORDER BY id DESC
    LIMIT 1
) AS last_review ON s.name = last_review.system_name
WHERE s.name = :'system_name'  -- основной фильтр
;
