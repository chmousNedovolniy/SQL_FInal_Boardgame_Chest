-- Файл: create_rpg_club_db.sql
-- Описание: физическая схема БД для клуба настольных ролевых игр


-- 1. Создание схемы (опционально, можно опустить)
CREATE SCHEMA IF NOT EXISTS rpg_club;
SET search_path TO rpg_club;

-- -----------------------------------------------------
-- 2. Таблицы
-- -----------------------------------------------------

-- Таблица участников клуба (игроки и мастера)
CREATE TABLE IF NOT EXISTS Members (
    name VARCHAR(100) PRIMARY KEY,          -- ФИО участника (уникальный идентификатор)
    telegram_handle VARCHAR(80) UNIQUE,  -- Телеграм‑хэндл (может отсутствовать)
    category VARCHAR(20) NOT NULL CHECK (category IN ('player', 'master')),  -- Роль: игрок или мастер
    info VARCHAR(160)                      -- Краткая информация о участнике
);

-- Таблица систем правил (D&D, Pathfinder и т. д.)
CREATE TABLE IF NOT EXISTS Systems (
    name VARCHAR(100) PRIMARY KEY,          -- Название системы (уникальное)
    category VARCHAR(20) NOT NULL CHECK (category IN ('ttrpg', 'rpg')),  -- Тип системы, НРИ или кабинетка
    complexity SMALLINT NOT NULL CHECK (complexity BETWEEN 1 AND 5),  -- Сложность (1–5)
    max_players SMALLINT NOT NULL CHECK (max_players BETWEEN 1 AND 30),  -- Макс. число игроков (1-30)
    costume_required BOOLEAN DEFAULT FALSE,  -- Требуется костюм
    dice_required BOOLEAN DEFAULT FALSE,     -- Требуются кубики
    figurines_required BOOLEAN DEFAULT FALSE, -- Требуются фигурки
    info VARCHAR(160)                       -- Описание системы
);

-- Таблица локаций (места проведения сессий)
CREATE TABLE IF NOT EXISTS Locations (
    code VARCHAR(20) PRIMARY KEY,           -- Код локации (уникальный)
    name VARCHAR(100),            -- Название места
    capacity SMALLINT NOT NULL CHECK (capacity BETWEEN 1 AND 30),  -- Вместимость (1-30)
    info VARCHAR(160)                       -- Особенности локации
);

-- Таблица игровых сессий
CREATE TABLE IF NOT EXISTS Sessions (
    id SERIAL PRIMARY KEY,  -- Уникальный ID сессии
    title VARCHAR(100) NOT NULL,           -- Название сессии
    system_name VARCHAR(100) NOT NULL,    -- Система правил (ссылка на Systems)
    master_name VARCHAR(100) NOT NULL,     -- Мастер сессии (ссылка на Members)
    location_code VARCHAR(20) NOT NULL,    -- Локация (ссылка на Locations)
    start_time TIMESTAMP NOT NULL,           -- Начало сессии
    duration SMALLINT NOT NULL CHECK (duration > 0),  -- Длительность (часы)
    max_players SMALLINT NOT NULL CHECK (max_players BETWEEN 1 AND 30),  -- Макс. игроков (1-30)
    available_spots SMALLINT NOT NULL CHECK (available_spots >= 0),  -- Свободные места
    min_level SMALLINT CHECK (min_level BETWEEN 1 AND 20),  -- Мин. уровень персонажа (1-20)
    info VARCHAR(160),                       -- Описание сессии

    -- Внешние ключи
    CONSTRAINT fk_system FOREIGN KEY (system_name) REFERENCES Systems(name),
    CONSTRAINT fk_master FOREIGN KEY (master_name) REFERENCES Members(name),
    CONSTRAINT fk_location FOREIGN KEY (location_code) REFERENCES Locations(code),
    -- Проверка: начало сессии в будущем
    CONSTRAINT chk_future_start CHECK (start_time > CURRENT_TIMESTAMP),
    -- Проверка: available_spots <= max_players
    CONSTRAINT chk_spots CHECK (available_spots <= max_players)
);

-- Таблица запросов игроков (поиск мастера/сессии)
CREATE TABLE IF NOT EXISTS Requests (
    id SERIAL PRIMARY KEY,
    player_name VARCHAR(100) NOT NULL,     -- Игрок (ссылка на Members)
    system_name VARCHAR(100),               -- Желаемая система (ссылка на Systems)
    min_level SMALLINT CHECK (min_level BETWEEN 1 AND 20),  -- Желаемый уровень
    info VARCHAR(160),                       -- Комментарий к запросу
    -- Внешние ключи
    CONSTRAINT fk_player FOREIGN KEY (player_name) REFERENCES Members(name),
    CONSTRAINT fk_req_system FOREIGN KEY (system_name) REFERENCES Systems(name)
);

-- Таблица отзывов о системах правил
CREATE TABLE IF NOT EXISTS Reviews (
    id SERIAL PRIMARY KEY,
    author_name VARCHAR(100) NOT NULL,     -- Автор отзыва (ссылка на Members)
    system_name VARCHAR(100) NOT NULL,    -- Система (ссылка на Systems)
    rating SMALLINT NOT NULL CHECK (rating BETWEEN 1 AND 5),  -- Оценка (1–5)
    info VARCHAR(160),                     -- Текст отзыва
    -- Внешние ключи
    CONSTRAINT fk_review_author FOREIGN KEY (author_name) REFERENCES Members(name),
    CONSTRAINT fk_review_system FOREIGN KEY (system_name) REFERENCES Systems(name),
    -- Уникальность: один пользователь — один отзыв на систему
    CONSTRAINT unq_review UNIQUE (author_name, system_name)
);

-- Таблица отзывов о мастерах
CREATE TABLE IF NOT EXISTS Impressions (
    id SERIAL PRIMARY KEY,
    author_name VARCHAR(100) NOT NULL,     -- Автор отзыва (ссылка на Members)
    master_name VARCHAR(100) NOT NULL,      -- Мастер (ссылка на Members)
    rating SMALLINT NOT NULL CHECK (rating BETWEEN 1 AND 5),  -- Оценка (1–5)
    info VARCHAR(160),                       -- Текст отзыва
    -- Внешние ключи
    CONSTRAINT fk_impression_author FOREIGN KEY (author_name) REFERENCES Members(name),
    CONSTRAINT fk_impression_master FOREIGN KEY (master_name) REFERENCES Members(name),
    -- Уникальность: один пользователь — один отзыв на мастера
    CONSTRAINT unq_impression UNIQUE (author_name, master_name)
);

-- Таблица ресурсов для систем (ссылки на книги, листы и т. д.)
CREATE TABLE IF NOT EXISTS Resources (
    system_name VARCHAR(100) PRIMARY KEY,   -- Система (ссылка на Systems)
    player_book TEXT,                       -- Ссылка на книгу игрока
    master_book TEXT,                       -- Ссылка на книгу мастера
    bestiary TEXT,                          -- Ссылка на бестиарий
    character_sheet TEXT,                    -- Ссылка на лист персонажа
    -- Внешний ключ
    CONSTRAINT fk_resource_system FOREIGN KEY (system_name) REFERENCES Systems(name)
);

-- Таблица материальных компонентов
CREATE TABLE IF NOT EXISTS COMPONENTS (
    component_id SERIAL PRIMARY KEY,
    name VARCHAR(100) NOT NULL, -- Название компонента
    category VARCHAR(20) NOT NULL CHECK ( -- Категория премета
        category IN ('costume', 'dice', 'figurine', 'other')
    ),
    quantity SMALLINT NOT NULL CHECK (quantity >= 0), -- Количество (≥0)
    vendor_name VARCHAR(100),  -- Продавец (может быть NULL)
    price DECIMAL(10,2) CHECK (price >= 0), -- Цена (≥0, может быть NULL)
    info VARCHAR(160),  

    -- Внешний ключ
    CONSTRAINT fk_vendor FOREIGN KEY (vendor_name)
        REFERENCES Members(name)
        ON DELETE SET NULL
);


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