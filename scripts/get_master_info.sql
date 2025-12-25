-- Если наш мастер подозрительный тип, хотели бы по нему сводку получить и последний отзыв

SELECT
    m.name,
    m.telegram_handle,
    m.info,
    AVG(i.rating) AS avg_rating,
    latest_impression.rating AS last_rating,
    latest_impression.info AS last_review_text
FROM Members m
LEFT JOIN Impressions i ON m.name = i.master_name
LEFT JOIN (
    SELECT
        master_name,
        rating,
        info
    FROM Impressions
    WHERE master_name = :'master_name'  -- переменная
    ORDER BY id DESC
    LIMIT 1
) AS latest_impression ON m.name = latest_impression.master_name
WHERE m.name = :'master_name'  -- переменная
  AND m.category = 'master'
GROUP BY
    m.name,
    m.telegram_handle,
    m.info,
    latest_impression.rating,
    latest_impression.info;
