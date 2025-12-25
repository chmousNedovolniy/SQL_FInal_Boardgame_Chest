--
-- PostgreSQL database dump
--

-- Dumped from database version 17beta3
-- Dumped by pg_dump version 17beta3

SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET transaction_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;

--
-- Name: rpg_club; Type: SCHEMA; Schema: -; Owner: postgres
--

CREATE SCHEMA rpg_club;


ALTER SCHEMA rpg_club OWNER TO postgres;

--
-- Name: adjust_available_spots_by_delta(); Type: FUNCTION; Schema: rpg_club; Owner: postgres
--

CREATE FUNCTION rpg_club.adjust_available_spots_by_delta() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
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
$$;


ALTER FUNCTION rpg_club.adjust_available_spots_by_delta() OWNER TO postgres;

--
-- Name: check_location_capacity(); Type: FUNCTION; Schema: rpg_club; Owner: postgres
--

CREATE FUNCTION rpg_club.check_location_capacity() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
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
$$;


ALTER FUNCTION rpg_club.check_location_capacity() OWNER TO postgres;

--
-- Name: check_session_max_players(); Type: FUNCTION; Schema: rpg_club; Owner: postgres
--

CREATE FUNCTION rpg_club.check_session_max_players() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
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
$$;


ALTER FUNCTION rpg_club.check_session_max_players() OWNER TO postgres;

--
-- Name: prevent_system_delete(); Type: FUNCTION; Schema: rpg_club; Owner: postgres
--

CREATE FUNCTION rpg_club.prevent_system_delete() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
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
$$;


ALTER FUNCTION rpg_club.prevent_system_delete() OWNER TO postgres;

SET default_tablespace = '';

SET default_table_access_method = heap;

--
-- Name: components; Type: TABLE; Schema: rpg_club; Owner: postgres
--

CREATE TABLE rpg_club.components (
    component_id integer NOT NULL,
    name character varying(100) NOT NULL,
    category character varying(20) NOT NULL,
    quantity smallint NOT NULL,
    vendor_name character varying(100),
    price numeric(10,2),
    info character varying(160),
    CONSTRAINT components_category_check CHECK (((category)::text = ANY ((ARRAY['costume'::character varying, 'dice'::character varying, 'figurine'::character varying, 'other'::character varying])::text[]))),
    CONSTRAINT components_price_check CHECK ((price >= (0)::numeric)),
    CONSTRAINT components_quantity_check CHECK ((quantity >= 0))
);


ALTER TABLE rpg_club.components OWNER TO postgres;

--
-- Name: components_component_id_seq; Type: SEQUENCE; Schema: rpg_club; Owner: postgres
--

CREATE SEQUENCE rpg_club.components_component_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE rpg_club.components_component_id_seq OWNER TO postgres;

--
-- Name: components_component_id_seq; Type: SEQUENCE OWNED BY; Schema: rpg_club; Owner: postgres
--

ALTER SEQUENCE rpg_club.components_component_id_seq OWNED BY rpg_club.components.component_id;


--
-- Name: impressions; Type: TABLE; Schema: rpg_club; Owner: postgres
--

CREATE TABLE rpg_club.impressions (
    id integer NOT NULL,
    author_name character varying(100) NOT NULL,
    master_name character varying(100) NOT NULL,
    rating smallint NOT NULL,
    info character varying(160),
    CONSTRAINT impressions_rating_check CHECK (((rating >= 1) AND (rating <= 5)))
);


ALTER TABLE rpg_club.impressions OWNER TO postgres;

--
-- Name: impressions_id_seq; Type: SEQUENCE; Schema: rpg_club; Owner: postgres
--

CREATE SEQUENCE rpg_club.impressions_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE rpg_club.impressions_id_seq OWNER TO postgres;

--
-- Name: impressions_id_seq; Type: SEQUENCE OWNED BY; Schema: rpg_club; Owner: postgres
--

ALTER SEQUENCE rpg_club.impressions_id_seq OWNED BY rpg_club.impressions.id;


--
-- Name: locations; Type: TABLE; Schema: rpg_club; Owner: postgres
--

CREATE TABLE rpg_club.locations (
    code character varying(20) NOT NULL,
    name character varying(100),
    capacity smallint NOT NULL,
    info character varying(160),
    CONSTRAINT locations_capacity_check CHECK (((capacity >= 1) AND (capacity <= 30)))
);


ALTER TABLE rpg_club.locations OWNER TO postgres;

--
-- Name: members; Type: TABLE; Schema: rpg_club; Owner: postgres
--

CREATE TABLE rpg_club.members (
    name character varying(100) NOT NULL,
    telegram_handle character varying(80),
    category character varying(20) NOT NULL,
    info character varying(160),
    CONSTRAINT members_category_check CHECK (((category)::text = ANY ((ARRAY['player'::character varying, 'master'::character varying])::text[])))
);


ALTER TABLE rpg_club.members OWNER TO postgres;

--
-- Name: requests; Type: TABLE; Schema: rpg_club; Owner: postgres
--

CREATE TABLE rpg_club.requests (
    id integer NOT NULL,
    player_name character varying(100) NOT NULL,
    system_name character varying(100),
    min_level smallint,
    info character varying(160),
    CONSTRAINT requests_min_level_check CHECK (((min_level >= 1) AND (min_level <= 20)))
);


ALTER TABLE rpg_club.requests OWNER TO postgres;

--
-- Name: requests_id_seq; Type: SEQUENCE; Schema: rpg_club; Owner: postgres
--

CREATE SEQUENCE rpg_club.requests_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE rpg_club.requests_id_seq OWNER TO postgres;

--
-- Name: requests_id_seq; Type: SEQUENCE OWNED BY; Schema: rpg_club; Owner: postgres
--

ALTER SEQUENCE rpg_club.requests_id_seq OWNED BY rpg_club.requests.id;


--
-- Name: resources; Type: TABLE; Schema: rpg_club; Owner: postgres
--

CREATE TABLE rpg_club.resources (
    system_name character varying(100) NOT NULL,
    player_book text,
    master_book text,
    bestiary text,
    character_sheet text
);


ALTER TABLE rpg_club.resources OWNER TO postgres;

--
-- Name: reviews; Type: TABLE; Schema: rpg_club; Owner: postgres
--

CREATE TABLE rpg_club.reviews (
    id integer NOT NULL,
    author_name character varying(100) NOT NULL,
    system_name character varying(100) NOT NULL,
    rating smallint NOT NULL,
    info character varying(160),
    CONSTRAINT reviews_rating_check CHECK (((rating >= 1) AND (rating <= 5)))
);


ALTER TABLE rpg_club.reviews OWNER TO postgres;

--
-- Name: reviews_id_seq; Type: SEQUENCE; Schema: rpg_club; Owner: postgres
--

CREATE SEQUENCE rpg_club.reviews_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE rpg_club.reviews_id_seq OWNER TO postgres;

--
-- Name: reviews_id_seq; Type: SEQUENCE OWNED BY; Schema: rpg_club; Owner: postgres
--

ALTER SEQUENCE rpg_club.reviews_id_seq OWNED BY rpg_club.reviews.id;


--
-- Name: sessions; Type: TABLE; Schema: rpg_club; Owner: postgres
--

CREATE TABLE rpg_club.sessions (
    id integer NOT NULL,
    title character varying(100) NOT NULL,
    system_name character varying(100) NOT NULL,
    master_name character varying(100) NOT NULL,
    location_code character varying(20) NOT NULL,
    start_time timestamp without time zone NOT NULL,
    duration smallint NOT NULL,
    max_players smallint NOT NULL,
    available_spots smallint NOT NULL,
    min_level smallint,
    info character varying(160),
    CONSTRAINT chk_future_start CHECK ((start_time > CURRENT_TIMESTAMP)),
    CONSTRAINT chk_spots CHECK ((available_spots <= max_players)),
    CONSTRAINT sessions_available_spots_check CHECK ((available_spots >= 0)),
    CONSTRAINT sessions_duration_check CHECK ((duration > 0)),
    CONSTRAINT sessions_max_players_check CHECK (((max_players >= 1) AND (max_players <= 30))),
    CONSTRAINT sessions_min_level_check CHECK (((min_level >= 1) AND (min_level <= 20)))
);


ALTER TABLE rpg_club.sessions OWNER TO postgres;

--
-- Name: sessions_id_seq; Type: SEQUENCE; Schema: rpg_club; Owner: postgres
--

CREATE SEQUENCE rpg_club.sessions_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE rpg_club.sessions_id_seq OWNER TO postgres;

--
-- Name: sessions_id_seq; Type: SEQUENCE OWNED BY; Schema: rpg_club; Owner: postgres
--

ALTER SEQUENCE rpg_club.sessions_id_seq OWNED BY rpg_club.sessions.id;


--
-- Name: systems; Type: TABLE; Schema: rpg_club; Owner: postgres
--

CREATE TABLE rpg_club.systems (
    name character varying(100) NOT NULL,
    category character varying(20) NOT NULL,
    complexity smallint NOT NULL,
    max_players smallint NOT NULL,
    costume_required boolean DEFAULT false,
    dice_required boolean DEFAULT false,
    figurines_required boolean DEFAULT false,
    info character varying(160),
    CONSTRAINT systems_category_check CHECK (((category)::text = ANY ((ARRAY['ttrpg'::character varying, 'rpg'::character varying])::text[]))),
    CONSTRAINT systems_complexity_check CHECK (((complexity >= 1) AND (complexity <= 5))),
    CONSTRAINT systems_max_players_check CHECK (((max_players >= 1) AND (max_players <= 30)))
);


ALTER TABLE rpg_club.systems OWNER TO postgres;

--
-- Name: components component_id; Type: DEFAULT; Schema: rpg_club; Owner: postgres
--

ALTER TABLE ONLY rpg_club.components ALTER COLUMN component_id SET DEFAULT nextval('rpg_club.components_component_id_seq'::regclass);


--
-- Name: impressions id; Type: DEFAULT; Schema: rpg_club; Owner: postgres
--

ALTER TABLE ONLY rpg_club.impressions ALTER COLUMN id SET DEFAULT nextval('rpg_club.impressions_id_seq'::regclass);


--
-- Name: requests id; Type: DEFAULT; Schema: rpg_club; Owner: postgres
--

ALTER TABLE ONLY rpg_club.requests ALTER COLUMN id SET DEFAULT nextval('rpg_club.requests_id_seq'::regclass);


--
-- Name: reviews id; Type: DEFAULT; Schema: rpg_club; Owner: postgres
--

ALTER TABLE ONLY rpg_club.reviews ALTER COLUMN id SET DEFAULT nextval('rpg_club.reviews_id_seq'::regclass);


--
-- Name: sessions id; Type: DEFAULT; Schema: rpg_club; Owner: postgres
--

ALTER TABLE ONLY rpg_club.sessions ALTER COLUMN id SET DEFAULT nextval('rpg_club.sessions_id_seq'::regclass);


--
-- Data for Name: components; Type: TABLE DATA; Schema: rpg_club; Owner: postgres
--

COPY rpg_club.components (component_id, name, category, quantity, vendor_name, price, info) FROM stdin;
1	Кубик d20	dice	15	Анна Иванова	500.00	\N
2	Плащ тёмного мага	costume	3	Иван Петров	2500.00	\N
3	Фигурка дракона	figurine	8	Мария Сидорова	1200.50	\N
4	Набор карточек Fate Core	other	12	\N	300.75	\N
5	Кубик d10	dice	20	Алексей Кузнецов	350.00	\N
6	Маска оборотня	costume	5	Ольга Волкова	800.00	\N
7	Кубик d4	dice	50	Елена Морозова	50.00	Прозрачный, цифры рельефные
8	Кубик d6	dice	100	Дмитрий Волков	60.00	Матовый, чёрный с белыми цифрами
9	Кубик d8	dice	40	Софья Иванова	70.00	Цветной акрил, цифры гравированные
10	Кубик d10	dice	30	Артём Никитин	80.00	Светится в темноте
11	Кубик d12	dice	25	Алина Кузнецова	90.00	Металлический, тяжёлый
12	Кубик d20	dice	20	Анастасия Смирнова	100.00	Двусторонний (1–10 и 11–20)
13	Фигурка эльфа-лучника	figurine	5	Юлия Фёдорова	350.00	Нераскрашенная модель, масштаб 1:32
14	Фигурка орка-воина	figurine	4	Виктория Лескова	400.00	С деталями брони, смола
15	Фигурка дракона	figurine	3	Михаил Петров	1200.50	Масштаб 1:24, детализированная
16	Маска оборотня	costume	2	Роман Зайцев	800.00	Латекс, съёмные клыки
17	Плащ мага	costume	4	Игорь Соколов	2500.00	Чёрный бархат, ручная вышивка
18	Набор карточек Fate Core	other	10	Дмитрий Волков	300.75	100 карточек, ламинированные
19	Книга правил D&D 5e	other	3	Елена Морозова	1500.00	Официальное издание, твёрдый переплёт
20	Бестиарий Pathfinder 2e	other	2	Михаил Петров	2000.00	Цветные иллюстрации, 400+ существ
21	Лист персонажа GURPS	other	50	Роман Зайцев	20.00	Многоразовый, с ламинацией
\.


--
-- Data for Name: impressions; Type: TABLE DATA; Schema: rpg_club; Owner: postgres
--

COPY rpg_club.impressions (id, author_name, master_name, rating, info) FROM stdin;
1	Анна Иванова	Иван Петров	5	Отличный мастер, держит интригу
2	Мария Сидорова	Алексей Кузнецов	4	Атмосфера хоррора на высоте
3	Ольга Волкова	Иван Петров	5	Креативные сюжеты и баланс
4	Анна Иванова	Алексей Кузнецов	5	Мастерски ведёт расследование
5	Мария Сидорова	Ольга Волкова	4	Добрая и терпеливая, хорошо объясняет правила
6	Софья Иванова	Игорь Соколов	5	Отлично держит внимание группы, объясняет сложные моменты просто и с юмором
7	Алина Кузнецова	Артём Никитин	4	Мастерски создаёт атмосферу, но иногда слишком углубляется в детали
8	Анастасия Смирнова	Михаил Петров	5	Внимательный к каждому игроку, всегда находит время на вопросы
9	Юлия Фёдорова	Роман Зайцев	5	Блестящий рассказчик — сюжет развивается динамично и непредсказуемо
10	Елена Морозова	Дмитрий Волков	4	Энергичный ведущий, но порой торопит с решениями
11	Игорь Соколов	Михаил Петров	5	Терпеливый наставник, помогает новичкам влиться в игру
12	Виктория Лескова	Елена Морозова	4	Доброжелательная, но иногда не хватает жёсткости в управлении сюжетом
13	Михаил Петров	Артём Никитин	5	Импровизация на высшем уровне — каждая сессия уникальна
14	Роман Зайцев	Игорь Соколов	5	Идеальное чувство темпа: баланс между действием и диалогами
15	Дмитрий Волков	Роман Зайцев	4	Фантастические описания локаций, но иногда запутывает хронологию событий
\.


--
-- Data for Name: locations; Type: TABLE DATA; Schema: rpg_club; Owner: postgres
--

COPY rpg_club.locations (code, name, capacity, info) FROM stdin;
atrium	Атриум	10	Просторное помещение со столами и стульями
library2	Библиотека 2го этажа	4	Уютное помещение для малых групп
pear_cafe	Кафе Груша	10	Тёмное помещение для хоррор-сессий
d_404	Аудитория D404	12	Современное пространство с проектором
n_503	Аудитория N503	6	Помещение с большим столом и полками для книг
mir_cafe	Кафе Мир	4	Тёмная комната с приглушённым светом для хоррора
hall_2	Холл 2го этажа	12	Просторное помещение с несколькими столами
r_508	Аудитория R508	8	Современное пространство с проектором и экраном
coworking3	Переговорка на троих	3	Уютное место для малых групп и камерных историй
outdoor	Терраса	10	Открытая площадка (работает в тёплое время года)
\.


--
-- Data for Name: members; Type: TABLE DATA; Schema: rpg_club; Owner: postgres
--

COPY rpg_club.members (name, telegram_handle, category, info) FROM stdin;
Анна Иванова	@anna_ivanova	player	Любит фэнтези и сложные сюжеты
Иван Петров	@ivan_petrov	master	Опыт 5 лет, предпочитает D&D 5e
Мария Сидорова	@maria_sidorova	player	Начинающая, ищет лёгкие системы
Алексей Кузнецов	@aleksey_kuznetsov	master	Специализируется на хоррорах
Ольга Волкова	@olga_volkova	player	Предпочитает короткие сессии
Елена Морозова	@elena_morozova	player	Любит детективные сюжеты и сложные головоломки
Дмитрий Волков	@dmitry_volkov	master	Специализируется на исторических НРИ
Софья Иванова	@sofia_ivanova	player	Начинающая, ищет лёгкие системы для старта
Артём Никитин	@artem_nikitin	master	Фанат киберпанка и постапокалипсиса
Виктория Лескова	@victoria_leskova	player	Предпочитает фэнтези с магией
Роман Зайцев	@roman_zaitsev	master	Проводит сессии раз в месяц, любит импровизацию
Алина Кузнецова	@alina_kuznetsova	player	Интересуется хоррорами, но боится сильно пугаться
Михаил Петров	@mikhail_petrov	master	Опыт 7 лет, предпочитает Pathfinder
Анастасия Смирнова	@anastasia_smirnova	player	Ищет долгосрочные кампании
Игорь Соколов	@igor_sokolov	master	Создаёт авторские миры
Юлия Фёдорова	@julia_fedorova	player	Любит ролевые игры с элементами квеста
Алексей Орлов	@alexey_orlov	master	Проводит обучающие сессии для новичков
\.


--
-- Data for Name: requests; Type: TABLE DATA; Schema: rpg_club; Owner: postgres
--

COPY rpg_club.requests (id, player_name, system_name, min_level, info) FROM stdin;
1	Мария Сидорова	Fate Core	1	Хочу попробовать что-то лёгкое
2	Ольга Волкова	D&D 5e	3	Ищу сессию с фокусом на ролевую игру
3	Анна Иванова	Call of Cthulhu 7e	5	Готова к хоррору, есть опыт
4	Мария Сидорова	\N	1	Открыта к предложениям
5	Софья Иванова	D&D 5e	1	Хочу попробовать первую сессию
6	Алина Кузнецова	Call of Cthulhu 7e	3	Готова к хоррору, но без чрезмерной жестокости
7	Анастасия Смирнова	Pathfinder 2e	5	Ищу долгосрочную кампанию
8	Юлия Фёдорова	Monster of the Week	2	Люблю детективы с мистикой
9	Елена Морозова	Blades in the Dark	4	Хочу участвовать в ограблениях и интригах
10	Игорь Соколов	GURPS	5	Интересуюсь реалистичными системами с глубокой механикой
11	Виктория Лескова	Dungeon World	1	Новичка, хочу понять основы НРИ
12	Михаил Петров	Savage Worlds	4	Ищу динамичные и быстрые сессии
13	Роман Зайцев	Cyberpunk 2020	3	Фанат киберпанка, хочу погрузиться в атмосферу
14	Дмитрий Волков	Traveller	5	Мечтаю о космической одиссее с исследованием миров
15	Иван Петров	D&D 5e	10	Ищу игру в D&D, готов к сложным квестам.
16	Иван Петров	D&D 5e	10	Ищу игру в D&D, готов к сложным квестам.
\.


--
-- Data for Name: resources; Type: TABLE DATA; Schema: rpg_club; Owner: postgres
--

COPY rpg_club.resources (system_name, player_book, master_book, bestiary, character_sheet) FROM stdin;
D&D 5e	https://dnd.wizards.com/players-handbook	https://dnd.wizards.com/dungeon-masters-guide	https://dnd.wizards.com/monsters	https://dnd.wizards.com/character-sheets
Pathfinder 2e	https://pathfinder.paizo.com/core-rulebook	https://pathfinder.paizo.com/game-master-guide	https://pathfinder.paizo.com/bestiary	https://pathfinder.paizo.com/character-sheet
Call of Cthulhu 7e	https://chaosium.com/call-of-cthulhu-7e-player-guide	https://chaosium.com/call-of-cthulhu-7e-keeper-guide	\N	https://chaosium.com/cthulhu-character-sheet
Fate Core	https://fate-srd.com/fate-core	\N	\N	https://fate-srd.com/fate-core/character-sheet-template
Cyberpunk RED	https://cyberpunk.net/red-rulebook	https://cyberpunk.net/game-master-book	\N	https://cyberpunk.net/character-sheet
GURPS	gurps_core_4e.pdf	gurps_gm_screen.pdf	\N	gurps_char_sheet.pdf
Blades in the Dark	blades_core.pdf	blades_gm.pdf	\N	blades_char_sheet.pdf
Monster of the Week	motw_core.pdf	motw_gm.pdf	\N	motw_char_sheet.pdf
Cyberpunk 2020	cyberpunk2020_core.pdf	cyberpunk2020_gm.pdf	\N	cyberpunk2020_sheet.pdf
Savage Worlds	savage_worlds_core.pdf	savage_worlds_gm.pdf	savage_bestiary.pdf	savage_char_sheet.pdf
Call of Cthulhu 6e	coc6e_core.pdf	coc6e_keeper.pdf	coc6e_bestiary.pdf	coc6e_sheet.pdf
Dungeon World	dw_core.pdf	dw_gm.pdf	\N	dw_char_sheet.pdf
Traveller	traveller_core.pdf	traveller_referee.pdf	\N	traveller_sheet.pdf
\.


--
-- Data for Name: reviews; Type: TABLE DATA; Schema: rpg_club; Owner: postgres
--

COPY rpg_club.reviews (id, author_name, system_name, rating, info) FROM stdin;
1	Анна Иванова	D&D 5e	5	Обожаю эту систему за гибкость и атмосферу
2	Иван Петров	Pathfinder 2e	4	Очень детально, но требует времени на изучение
3	Мария Сидорова	Fate Core	5	Идеально для новичков!
4	Алексей Кузнецов	Call of Cthulhu 7e	5	Лучший хоррор, который я пробовал
5	Ольга Волкова	Cyberpunk RED	4	Жёстко, но захватывающе
6	Софья Иванова	D&D 5e	5	Правила понятны, много готовых приключений, отлично для новичков
7	Алина Кузнецова	Call of Cthulhu 7e	4	Механика ужаса работает, но броски на безумие пугают
8	Анастасия Смирнова	Pathfinder 2e	5	Глубокая система с кучей опций, люблю детализацию
9	Юлия Фёдорова	Monster of the Week	4	Легко освоить, идеально для сюжетных игр, но мало тактического боя
10	Елена Морозова	Blades in the Dark	4	Оригинальные механики ограблений, но требует привыкания
11	Игорь Соколов	GURPS	5	Максимально реалистично, но нужно время на освоение
12	Виктория Лескова	Dungeon World	5	Простые правила, быстрый старт, отлично для первой игры
13	Михаил Петров	Savage Worlds	5	Динамично, мало математики, подходит для быстрых сессий
14	Роман Зайцев	Cyberpunk 2020	4	Атмосферно, но некоторые правила устарели
15	Дмитрий Волков	Traveller	5	Отличная космическая система, свобода действий впечатляет
16	Алина Кузнецова	Call of Cthulhu 6e	3	Слишком мрачная для меня, но механика отличная
17	Анастасия Смирнова	GURPS	5	Сложная, но невероятно гибкая, можно настроить под любой жанр
\.


--
-- Data for Name: sessions; Type: TABLE DATA; Schema: rpg_club; Owner: postgres
--

COPY rpg_club.sessions (id, title, system_name, master_name, location_code, start_time, duration, max_players, available_spots, min_level, info) FROM stdin;
2	Тайна древнего храма	D&D 5e	Иван Петров	atrium	2025-12-27 18:00:00	3	6	6	1	Исследуем заброшенный храм
3	Расследование в Аркхеме	Call of Cthulhu 7e	Алексей Кузнецов	library2	2025-12-28 20:00:00	4	4	2	\N	Найти источник зла
4	Киберпанк: Улицы Найт-Сити	Cyberpunk RED	Иван Петров	pear_cafe	2025-12-30 19:00:00	5	5	3	\N	Выживание в мегаполисе
5	Приключения в Фейрун	D&D 5e	Алексей Кузнецов	d_404	2025-12-29 17:00:00	2	4	1	\N	Короткая сессия для новичков
6	Судьба героев	Fate Core	Иван Петров	atrium	2026-01-02 16:00:00	3	8	8	\N	Свободная история
41	Тайна заброшенной лаборатории	Cyberpunk 2020	Артём Никитин	mir_cafe	2026-01-10 19:00:00	4	4	3	3	Расследование утечки биоматериала
42	Охота на оборотня	Call of Cthulhu 6e	Алексей Орлов	n_503	2026-01-12 20:00:00	3	4	2	2	Ночной кошмар в деревне
43	Дипломатия на краю света	GURPS	Дмитрий Волков	hall_2	2026-01-15 18:00:00	5	8	6	4	Политические интриги в фантастическом мире
44	Ограбление банка	Blades in the Dark	Роман Зайцев	r_508	2026-01-17 19:30:00	4	6	5	3	План и исполнение
45	Спасение принцессы	Dungeon World	Игорь Соколов	coworking3	2026-01-20 17:00:00	2	3	3	1	Классический квест
46	Космический патруль	Traveller	Михаил Петров	hall_2	2026-01-22 20:00:00	6	6	3	5	Миссия в глубоком космосе
47	Турнир магов	D&D 5e	Виктория Лескова	atrium	2026-01-25 18:00:00	3	6	6	2	Соревнование заклинателей
48	Выживание в пустоши	Savage Worlds	Артём Никитин	outdoor	2026-01-28 16:00:00	5	10	7	4	Постапокалипсис
49	Проклятие древнего храма	Pathfinder 2e	Михаил Петров	pear_cafe	2026-02-01 19:00:00	4	5	2	5	Археологическая экспедиция
50	Детектив в тумане	Monster of the Week	Роман Зайцев	n_503	2026-02-03 20:00:00	3	5	4	2	Загадочное исчезновение
51	Битва за город	Cyberpunk RED	Артём Никитин	r_508	2026-02-05 19:30:00	5	5	1	4	Война корпораций
52	Дипломатический скандал	GURPS	Дмитрий Волков	hall_2	2026-02-08 18:00:00	4	8	5	4	Переговоры между королевствами
53	Побег из тюрьмы	Blades in the Dark	Игорь Соколов	mir_cafe	2026-02-10 20:00:00	4	4	3	3	План побега
54	Поиски артефакта	D&D 5e	Елена Морозова	n_503	2026-02-12 17:00:00	3	4	4	2	Древняя реликвия
55	Контакт с инопланетянами	Traveller	Михаил Петров	r_508	2026-02-15 20:00:00	6	6	2	5	Первый контакт
\.


--
-- Data for Name: systems; Type: TABLE DATA; Schema: rpg_club; Owner: postgres
--

COPY rpg_club.systems (name, category, complexity, max_players, costume_required, dice_required, figurines_required, info) FROM stdin;
D&D 5e	ttrpg	3	7	f	t	t	Классическая фэнтези-система
Pathfinder 2e	ttrpg	3	7	f	t	t	Сложная система с глубокой механикой
Call of Cthulhu 7e	ttrpg	4	8	f	t	f	Хоррор-система про расследование
Fate Core	rpg	2	8	t	f	f	Лёгкая универсальная система
Cyberpunk RED	ttrpg	3	5	f	t	f	Киберпанк с жёсткими правилами
GURPS	ttrpg	5	8	f	t	f	Универсальная система с детализированными правилами
Blades in the Dark	ttrpg	4	6	f	t	f	Система про преступные гильдии и ограбления
Monster of the Week	ttrpg	2	5	f	t	f	Лёгкая система про охоту на монстров
Cyberpunk 2020	ttrpg	4	5	f	t	f	Классическая киберпанк‑система 90‑х
Savage Worlds	ttrpg	3	10	f	t	t	Динамичная система с картами и кубиками
Call of Cthulhu 6e	ttrpg	3	4	f	t	f	Шестое издание хоррор‑системы
Dungeon World	ttrpg	2	6	f	t	f	Облегчённая система в духе D&D
Traveller	ttrpg	5	6	f	t	f	Космическая НРИ с акцентом на путешествия
\.


--
-- Name: components_component_id_seq; Type: SEQUENCE SET; Schema: rpg_club; Owner: postgres
--

SELECT pg_catalog.setval('rpg_club.components_component_id_seq', 21, true);


--
-- Name: impressions_id_seq; Type: SEQUENCE SET; Schema: rpg_club; Owner: postgres
--

SELECT pg_catalog.setval('rpg_club.impressions_id_seq', 15, true);


--
-- Name: requests_id_seq; Type: SEQUENCE SET; Schema: rpg_club; Owner: postgres
--

SELECT pg_catalog.setval('rpg_club.requests_id_seq', 16, true);


--
-- Name: reviews_id_seq; Type: SEQUENCE SET; Schema: rpg_club; Owner: postgres
--

SELECT pg_catalog.setval('rpg_club.reviews_id_seq', 17, true);


--
-- Name: sessions_id_seq; Type: SEQUENCE SET; Schema: rpg_club; Owner: postgres
--

SELECT pg_catalog.setval('rpg_club.sessions_id_seq', 55, true);


--
-- Name: components components_pkey; Type: CONSTRAINT; Schema: rpg_club; Owner: postgres
--

ALTER TABLE ONLY rpg_club.components
    ADD CONSTRAINT components_pkey PRIMARY KEY (component_id);


--
-- Name: impressions impressions_pkey; Type: CONSTRAINT; Schema: rpg_club; Owner: postgres
--

ALTER TABLE ONLY rpg_club.impressions
    ADD CONSTRAINT impressions_pkey PRIMARY KEY (id);


--
-- Name: locations locations_pkey; Type: CONSTRAINT; Schema: rpg_club; Owner: postgres
--

ALTER TABLE ONLY rpg_club.locations
    ADD CONSTRAINT locations_pkey PRIMARY KEY (code);


--
-- Name: members members_pkey; Type: CONSTRAINT; Schema: rpg_club; Owner: postgres
--

ALTER TABLE ONLY rpg_club.members
    ADD CONSTRAINT members_pkey PRIMARY KEY (name);


--
-- Name: members members_telegram_handle_key; Type: CONSTRAINT; Schema: rpg_club; Owner: postgres
--

ALTER TABLE ONLY rpg_club.members
    ADD CONSTRAINT members_telegram_handle_key UNIQUE (telegram_handle);


--
-- Name: requests requests_pkey; Type: CONSTRAINT; Schema: rpg_club; Owner: postgres
--

ALTER TABLE ONLY rpg_club.requests
    ADD CONSTRAINT requests_pkey PRIMARY KEY (id);


--
-- Name: resources resources_pkey; Type: CONSTRAINT; Schema: rpg_club; Owner: postgres
--

ALTER TABLE ONLY rpg_club.resources
    ADD CONSTRAINT resources_pkey PRIMARY KEY (system_name);


--
-- Name: reviews reviews_pkey; Type: CONSTRAINT; Schema: rpg_club; Owner: postgres
--

ALTER TABLE ONLY rpg_club.reviews
    ADD CONSTRAINT reviews_pkey PRIMARY KEY (id);


--
-- Name: sessions sessions_pkey; Type: CONSTRAINT; Schema: rpg_club; Owner: postgres
--

ALTER TABLE ONLY rpg_club.sessions
    ADD CONSTRAINT sessions_pkey PRIMARY KEY (id);


--
-- Name: systems systems_pkey; Type: CONSTRAINT; Schema: rpg_club; Owner: postgres
--

ALTER TABLE ONLY rpg_club.systems
    ADD CONSTRAINT systems_pkey PRIMARY KEY (name);


--
-- Name: impressions unq_impression; Type: CONSTRAINT; Schema: rpg_club; Owner: postgres
--

ALTER TABLE ONLY rpg_club.impressions
    ADD CONSTRAINT unq_impression UNIQUE (author_name, master_name);


--
-- Name: reviews unq_review; Type: CONSTRAINT; Schema: rpg_club; Owner: postgres
--

ALTER TABLE ONLY rpg_club.reviews
    ADD CONSTRAINT unq_review UNIQUE (author_name, system_name);


--
-- Name: sessions tr_adjust_available_spots; Type: TRIGGER; Schema: rpg_club; Owner: postgres
--

CREATE TRIGGER tr_adjust_available_spots BEFORE UPDATE OF max_players ON rpg_club.sessions FOR EACH ROW EXECUTE FUNCTION rpg_club.adjust_available_spots_by_delta();


--
-- Name: sessions tr_check_location_capacity; Type: TRIGGER; Schema: rpg_club; Owner: postgres
--

CREATE TRIGGER tr_check_location_capacity BEFORE INSERT OR UPDATE ON rpg_club.sessions FOR EACH ROW EXECUTE FUNCTION rpg_club.check_location_capacity();


--
-- Name: sessions tr_check_session_max_players; Type: TRIGGER; Schema: rpg_club; Owner: postgres
--

CREATE TRIGGER tr_check_session_max_players BEFORE INSERT OR UPDATE ON rpg_club.sessions FOR EACH ROW EXECUTE FUNCTION rpg_club.check_session_max_players();


--
-- Name: systems tr_prevent_system_delete; Type: TRIGGER; Schema: rpg_club; Owner: postgres
--

CREATE TRIGGER tr_prevent_system_delete BEFORE DELETE ON rpg_club.systems FOR EACH ROW EXECUTE FUNCTION rpg_club.prevent_system_delete();


--
-- Name: impressions fk_impression_author; Type: FK CONSTRAINT; Schema: rpg_club; Owner: postgres
--

ALTER TABLE ONLY rpg_club.impressions
    ADD CONSTRAINT fk_impression_author FOREIGN KEY (author_name) REFERENCES rpg_club.members(name);


--
-- Name: impressions fk_impression_master; Type: FK CONSTRAINT; Schema: rpg_club; Owner: postgres
--

ALTER TABLE ONLY rpg_club.impressions
    ADD CONSTRAINT fk_impression_master FOREIGN KEY (master_name) REFERENCES rpg_club.members(name);


--
-- Name: sessions fk_location; Type: FK CONSTRAINT; Schema: rpg_club; Owner: postgres
--

ALTER TABLE ONLY rpg_club.sessions
    ADD CONSTRAINT fk_location FOREIGN KEY (location_code) REFERENCES rpg_club.locations(code);


--
-- Name: sessions fk_master; Type: FK CONSTRAINT; Schema: rpg_club; Owner: postgres
--

ALTER TABLE ONLY rpg_club.sessions
    ADD CONSTRAINT fk_master FOREIGN KEY (master_name) REFERENCES rpg_club.members(name);


--
-- Name: requests fk_player; Type: FK CONSTRAINT; Schema: rpg_club; Owner: postgres
--

ALTER TABLE ONLY rpg_club.requests
    ADD CONSTRAINT fk_player FOREIGN KEY (player_name) REFERENCES rpg_club.members(name);


--
-- Name: requests fk_req_system; Type: FK CONSTRAINT; Schema: rpg_club; Owner: postgres
--

ALTER TABLE ONLY rpg_club.requests
    ADD CONSTRAINT fk_req_system FOREIGN KEY (system_name) REFERENCES rpg_club.systems(name);


--
-- Name: resources fk_resource_system; Type: FK CONSTRAINT; Schema: rpg_club; Owner: postgres
--

ALTER TABLE ONLY rpg_club.resources
    ADD CONSTRAINT fk_resource_system FOREIGN KEY (system_name) REFERENCES rpg_club.systems(name);


--
-- Name: reviews fk_review_author; Type: FK CONSTRAINT; Schema: rpg_club; Owner: postgres
--

ALTER TABLE ONLY rpg_club.reviews
    ADD CONSTRAINT fk_review_author FOREIGN KEY (author_name) REFERENCES rpg_club.members(name);


--
-- Name: reviews fk_review_system; Type: FK CONSTRAINT; Schema: rpg_club; Owner: postgres
--

ALTER TABLE ONLY rpg_club.reviews
    ADD CONSTRAINT fk_review_system FOREIGN KEY (system_name) REFERENCES rpg_club.systems(name);


--
-- Name: sessions fk_system; Type: FK CONSTRAINT; Schema: rpg_club; Owner: postgres
--

ALTER TABLE ONLY rpg_club.sessions
    ADD CONSTRAINT fk_system FOREIGN KEY (system_name) REFERENCES rpg_club.systems(name);


--
-- Name: components fk_vendor; Type: FK CONSTRAINT; Schema: rpg_club; Owner: postgres
--

ALTER TABLE ONLY rpg_club.components
    ADD CONSTRAINT fk_vendor FOREIGN KEY (vendor_name) REFERENCES rpg_club.members(name) ON DELETE SET NULL;


--
-- PostgreSQL database dump complete
--

