#!/bin/bash
SYSTEM_NAME="D&D 5e" \
MIN_LEVEL=5

psql "dbname=rpg_club options=--search_path=public,rpg_club" \
    -f rpg_club/get_interested_players.sql \
    -v system_name=$SYSTEM_NAME \
    -v min_level=$MIN_LEVEL
