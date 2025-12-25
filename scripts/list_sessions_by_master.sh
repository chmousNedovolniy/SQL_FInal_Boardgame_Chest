#!/bin/bash
MASTER_NAME="Иван Петров"


psql "dbname=rpg_club options=--search_path=public,rpg_club" \
    -f rpg_club/list_sessions_by_master.sql \
    -v master_name=$MASTER_NAME