#!/bin/bash

#Здесь задаётся путь в игре

gm="${1:-${GAME:-$HOME/.local/share/anime-game-launcher/Genshin Impact}}"
# Если передан каталог с играми, находим внутри него каталог игры
if [ ! -d "$gm/GenshinImpact_Data" ]; then
    for sub in "$gm"/*/; do
        [ -d "${sub}GenshinImpact_Data" ] && { gm="${sub%/}"; break; }
    done
fi

###

ar="${API_REGION:-auto}"
o() { echo -e "\e[32m$1\e[0m"; }
e() { echo -e "\e[31m$1\e[0m"; }
i() { echo -e "\e[36m$1\e[0m"; }
ck() { command -v "$1" >/dev/null 2>&1 || { e "Error: $1 not found"; exit 1; }; }
cl() { rm -f "$tf"; }
trap cl EXIT
ck curl; ck strings; ck stat
cb=""
command -v wl-copy >/dev/null && cb="wl" || command -v xclip >/dev/null && cb="xclip" || i "No clipboard tool; will open browser."
[ -z "$gm" ] && { e "GAME not set"; exit 1; }
[[ "$gm" != /* ]] && { e "GAME must be absolute path"; exit 1; }
dd="$gm/GenshinImpact_Data"
[ -d "$dd" ] || { e "Data dir not found: $dd"; exit 1; }
wd="$dd/webCaches"
[ -d "$wd" ] || { e "webCaches not found"; exit 1; }
lcd=""; lt=0
for d in "$wd"/*/; do
    [ -d "$d" ] || continue
    mt=$(stat -c %Y "$d" 2>/dev/null) || continue
    (( mt > lt )) && { lt=$mt; lcd="$d"; }
done
[ -z "$lcd" ] && { e "No cache subdir found"; exit 1; }
i "Cache dir: $lcd"
ca="$lcd/Cache/Cache_Data"
shopt -s nullglob
df=( "$ca"/data_* )
[ ${#df[@]} -eq 0 ] && { e "No data_* files in $ca"; exit 1; }
tf=$(mktemp /tmp/ch_cache_XXXXXX)
cat "${df[@]}" > "$tf"
[ -s "$tf" ] || { e "Failed to read cache"; exit 1; }
lw=$(awk 'BEGIN{RS="1/0/"}/webview_gacha/{print}' "$tf" 2>/dev/null | grep -oE 'https?://[^"[:space:]]+game_biz=[^"[:space:]]+' | tac)
if [ -n "$lw" ]; then
    ln="$lw"
    i "Links via webview_gacha"
else
    ln=$(strings "$tf" | grep -oE 'https://gs\.hoyoverse\.com/[^?"]+\?[^"]+game_biz=[^"]+' | tac)
    [ -n "$ln" ] && i "Links via strings"
fi
[ -z "$ln" ] && { e "No links found. Open wish history first."; exit 1; }
declare -A ah=(
    [asia]="public-operation-hk4e-sg.hoyoverse.com"
    [eu]="public-operation-hk4e-eu.hoyoverse.com"
    [usa]="public-operation-hk4e-usa.hoyoverse.com"
    [china]="public-operation-hk4e.mihoyo.com"
)
if [ "$ar" = "auto" ]; then
    ht=( "${ah[@]}" )
else
    ht=( "${ah[$ar]}" )
    [ -z "${ht[0]}" ] && { e "Unknown region: $ar"; exit 1; }
fi
t() {
    [[ "$1" == *"?"* ]] || return 1
    local q="${1#*?}"
    local a="https://${2}/gacha_info/api/getGachaLog?${q}&lang=en&gacha_type=301&size=5"
    local r=$(curl -s --max-time 5 "$a")
    [[ "$r" == *'"retcode":0'* ]]
}
lf=""
i "Testing links..."
while IFS= read -r l; do
    l=$(echo "$l" | tr -cd '[:print:]')
    [ -z "$l" ] && continue
    printf "Checking... "
    for h in "${ht[@]}"; do
        if t "$l" "$h"; then
            o "OK (host: $h)"
            lf="$l"
            break 2
        fi
    done
    e "FAIL"
done <<< "$ln"
echo "--------------------------------------------------"
if [ -n "$lf" ]; then
    fl="${lf}#/log"
    o "Success! Link: $fl"
    if [ "$cb" = "wl" ]; then
        echo -n "$fl" | wl-copy && o "Copied (Wayland)"
    elif [ "$cb" = "xclip" ]; then
        echo -n "$fl" | xclip -selection clipboard && o "Copied (X11)"
    else
        xdg-open "$fl" 2>/dev/null || e "Cannot open browser."
        i "Opened in browser"
    fi
else
    e "No live link. Open wish history and retry."
    i "Tip: try API_REGION=eu ./wish.sh"
fi
