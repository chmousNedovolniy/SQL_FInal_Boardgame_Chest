#!/bin/bash
SESSION_ID=1


psql "dbname=rpg_club options=--search_path=public,rpg_club" \
    -f rpg_club/book_session.sql \
    -v session_id=$SESSION_ID