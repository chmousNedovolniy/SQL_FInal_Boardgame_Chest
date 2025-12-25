#!/bin/bash
PLAYER_NAME="Иван Петров" \
SYSTEM_NAME="D&D 5e" \
MIN_LEVEL=10 \
INFO="Ищу игру в D&D, готов к сложным квестам."

psql "dbname=rpg_club options=--search_path=public,rpg_club" \
    -f rpg_club/post_request.sql \
    -v player_name=$PLAYER_NAME \
    -v system_name=$SYSTEM_NAME \
    -v min_level=$MIN_LEVEL \
    -v info=$INFO \