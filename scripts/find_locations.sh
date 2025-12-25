#!/bin/bash
CAPACITY=3


psql "dbname=rpg_club options=--search_path=public,rpg_club" \
    -f rpg_club/find_locations.sql \
    -v capacity=$CAPACITY