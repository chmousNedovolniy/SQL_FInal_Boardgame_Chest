#!/bin/bash
MAX_COMPLEXITY=5
MAX_DURATION=8
MIN_AVAILABLE=1


psql "dbname=rpg_club options=--search_path=public,rpg_club" \
    -f rpg_club/find_open_sessions.sql \
    -v max_complexity=$MAX_COMPLEXITY \
    -v max_duration=$MAX_DURATION \
    -v min_available=$MIN_AVAILABLE
