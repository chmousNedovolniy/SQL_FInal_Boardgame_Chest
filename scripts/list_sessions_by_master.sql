# Мастер понравился - хочу к нему ходить, вопрос когда? Решения, решения..

SELECT
id,
title,
system_name,
location_code,
start_time,
duration,
available_spots,
min_level,
info
FROM Sessions
WHERE master_name = :master_name
AND start_time >= NOW()
ORDER BY start_time;