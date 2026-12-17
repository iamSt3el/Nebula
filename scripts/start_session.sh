#!/bin/sh
printf '\033[2J\033[3J\033[H\033[?25l'
exec start-hyprland >/dev/null 2>&1
