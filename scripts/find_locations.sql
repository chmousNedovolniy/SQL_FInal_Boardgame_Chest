-- Простой запрос - дайте мастеру места, где есть места

SELECT
    code,
    name,
    capacity,
    info
FROM Locations
WHERE capacity >= :capacity
ORDER BY capacity ASC;