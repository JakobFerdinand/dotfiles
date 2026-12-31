#!/bin/sh
# Waybar-Modul: ohne Argument Status ausgeben, mit "set <stufe>" umschalten
h=/usr/local/bin/gpu-pstate
if [ "$1" = set ]; then
    sudo -n $h "$2" || notify-send "GPU" "Stufe $2 konnte nicht gesetzt werden" 2>/dev/null
    pkill -RTMIN+8 -x waybar
    exit
fi
mem=$(sudo -n $h status 2>/dev/null | sed -n 's/^\(AC\|DC\|--\):.*memory \([0-9]*\) MHz.*/\2/p')
if [ -z "$mem" ]; then
    echo '{"text":"GPU ?","class":"unknown","tooltip":"Takt nicht lesbar"}'
    exit
fi
if   [ "$mem" -lt 1000 ]; then s=07 c=low
elif [ "$mem" -lt 3000 ]; then s=0a c=high
elif [ "$mem" -lt 4500 ]; then s=0e c=max
else s=0f c=max
fi
echo "{\"text\":\"GPU $s\",\"class\":\"$c\",\"tooltip\":\"Stufe $s, Speicher $mem MHz\"}"
