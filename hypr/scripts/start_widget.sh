#!/bin/bash
sleep 2
pkill -f music_widget.py
python ~/.config/hypr/scripts/music_widget.py >/dev/null 2>&1 &
