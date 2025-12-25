#!/bin/bash
SYSTEM_NAME="D&D 5e"

psql "dbname=rpg_club options=--search_path=public,rpg_club" \
    -f rpg_club/get_system_info.sql  \
    -v system_name=$SYSTEM_NAME