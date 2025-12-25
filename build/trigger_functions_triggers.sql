-- Триггерная функция для непротиворечивости max_players в системе и сессии
CREATE OR REPLACE FUNCTION rpg_club.check_session_max_players()
RETURNS TRIGGER AS $$
DECLARE
    system_max SMALLINT;
BEGIN
    -- Получаем max_players из Systems для указанной системы
    SELECT max_players INTO system_max
    FROM rpg_club.Systems
    WHERE name = NEW.system_name;

    -- Если система не найдена — ошибка
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Система "%" не существует', NEW.system_name;
    END IF;

    -- Проверяем ограничение
    IF NEW.max_players > system_max THEN
        RAISE EXCEPTION 
            'Для системы "%" max_players сессии (%) не может превышать %',
            NEW.system_name, NEW.max_players, system_max;
    END IF;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Триггер на INSERT/UPDATE
CREATE TRIGGER tr_check_session_max_players
    BEFORE INSERT OR UPDATE ON rpg_club.Sessions
    FOR EACH ROW
    EXECUTE FUNCTION rpg_club.check_session_max_players();


-- Триггерная функция для изменения числа свободных мест при изменении максимального числа игроков
CREATE OR REPLACE FUNCTION rpg_club.adjust_available_spots_by_delta()
RETURNS TRIGGER AS $$
DECLARE
    delta SMALLINT;  -- Разница между новым и старым max_players
BEGIN
    -- Вычисляем дельту изменения max_players
    delta = NEW.max_players - OLD.max_players;

    -- Если delta = 0, ничего не делаем
    IF delta = 0 THEN
        RETURN NEW;
    END IF;

    -- Проверяем, не уйдёт ли available_spots в минус
    IF (OLD.available_spots + delta) < 0 THEN
        RAISE EXCEPTION 'Изменение max_players на % приведёт к отрицательным available_spots (% + % = %). Договоритесь с игроками!',
            delta, OLD.available_spots, delta, (OLD.available_spots + delta);
    END IF;

    -- Применяем дельту к available_spots
    NEW.available_spots = OLD.available_spots + delta;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Триггер (срабатывает при UPDATE поля max_players)
CREATE TRIGGER tr_adjust_available_spots
    BEFORE UPDATE OF max_players ON rpg_club.Sessions
    FOR EACH ROW
    EXECUTE FUNCTION rpg_club.adjust_available_spots_by_delta();


-- Триггерная функция проверки переполнения вместимости локации при регистрации новой сессии
CREATE OR REPLACE FUNCTION rpg_club.check_location_capacity()
RETURNS TRIGGER AS $$
DECLARE
    total_players INT;
    loc_capacity INT;
    new_end_time TIMESTAMP;  -- Время окончания новой сессии
BEGIN
    -- Получаем вместимость локации
    SELECT capacity INTO loc_capacity
    FROM rpg_club.Locations
    WHERE code = NEW.location_code;


    -- Вычисляем время окончания новой сессии
    new_end_time = NEW.start_time + (NEW.duration * INTERVAL '1 hour');


    -- Считаем суммарное число игроков в перекрывающихся сессиях
    SELECT COALESCE(SUM(max_players), 0) INTO total_players
    FROM rpg_club.Sessions
    WHERE location_code = NEW.location_code
      AND id != NEW.id  -- Исключаем текущую запись (при UPDATE)
      -- Условие перекрытия интервалов:
      AND OLD.start_time < new_end_time          -- существующая сессия начинается до окончания новой
      AND (OLD.start_time + (OLD.duration * INTERVAL '1 hour')) > NEW.start_time;  -- существующая сессия заканчивается после начала новой


    -- Добавляем игроков из новой сессии
    total_players := total_players + NEW.max_players;


    -- Проверяем на превышение вместимости
    IF total_players > loc_capacity THEN
        RAISE EXCEPTION 
            'Локация % переполнена: вместимость % чел., а занято % (включая новую сессию)',
            NEW.location_code, loc_capacity, total_players;
    END IF;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;


-- Триггер на таблицу Sessions
CREATE TRIGGER tr_check_location_capacity
    BEFORE INSERT OR UPDATE ON rpg_club.Sessions
    FOR EACH ROW
    EXECUTE FUNCTION rpg_club.check_location_capacity();

-- Триггерная функция предостарвщения удаления системы если по ней всё ещё играют сессии
CREATE OR REPLACE FUNCTION rpg_club.prevent_system_delete()
RETURNS TRIGGER AS $$
DECLARE
    session_count INT;
BEGIN
    SELECT COUNT(*) INTO session_count
    FROM rpg_club.Sessions
    WHERE system_name = OLD.name;

    IF session_count > 0 THEN
        RAISE EXCEPTION 'Нельзя удалить систему "%": есть % активных сессий', OLD.name, session_count;
    END IF;

    RETURN OLD;
END;
$$ LANGUAGE plpgsql;

-- Триггер на DELETE FROM Systems
CREATE TRIGGER tr_prevent_system_delete
    BEFORE DELETE ON rpg_club.Systems
    FOR EACH ROW
    EXECUTE FUNCTION rpg_club.prevent_system_delete();