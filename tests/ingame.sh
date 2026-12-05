#!/bin/bash
# In-game feature test. Needs a running game with the mod and its control socket; replies and screenshots go to $OUT.
# Usage: CTL=ctl.sh G=<game folder> bash ingame.sh [world] [steps...]   (no steps: all)
. "${CTL:?set CTL to a script that defines c() as a wrapper for sunrise-ctl}"
G=${G:?set G to the folder of the test game}
OUT=$G/shots
mkdir -p "$OUT" "$G"
W=${1:-HnnTest}
shift
STEPS=" ${*:-all} "
want() { [[ "$STEPS" == *" all "* || "$STEPS" == *" $1 "* ]]; }
shot() { c screenshot "$(cygpath -w "$OUT")\\$1.png" >/dev/null; echo "shot $1"; }
step() { echo "== $*"; }
# Select the hotbar slot holding an item once the client has it: on Dev 7cfdf81 a `give` can still be on its way
# when `select ITEM` looks, which then selects nothing (an empty hand).
sel() { for t in $(seq 1 10); do c inventory | grep -q "\"item\":\"$1\",\"slot\":[0-8]}" && break; c wait 2 > /dev/null; done; c select "$1" > /dev/null; }
has() { if echo "$2" | grep -q -- "$3"; then echo "PASS $1"; else echo "FAIL $1: $(echo "$2" | head -c 600)"; fi; }
hasnt() { if echo "$2" | grep -q -- "$3"; then echo "FAIL $1: $(echo "$2" | head -c 600)"; else echo "PASS $1"; fi; }
put() { c command "item replace block $1 $2 $3 container.$4 with $5 $6" >/dev/null; }
data() { c command "data get block $1 $2 $3"; }
energy() { c command "data merge block $1 $2 $3 {energy:$4}" >/dev/null; }
MODEL='hostilenetworks:data_model[hostilenetworks:data_model="hostilenetworks:zombie",hostilenetworks:data=1254]'
BASIC='hostilenetworks:data_model[hostilenetworks:data_model="hostilenetworks:zombie",hostilenetworks:data=6]'
PRED='hostilenetworks:prediction[hostilenetworks:data_model="hostilenetworks:zombie"]'
# A menu screen's slots relative to its corner, from the screen's first inventory slot at (ix, iy).
slots() { c ui | python -c "
import sys,json
d=json.load(sys.stdin); ix,iy=$1,$2
inv=[x for x in d['widgets'] if x['id'].startswith('slot-')]
first=min(int(x['id'][5:]) for x in inv if int(x['id'][5:])<100000) if any(int(x['id'][5:])<100000 for x in inv) else None
w=[x for x in inv if x['id']=='slot-9'][0]['bounds']; ox,oy=w[0]-ix,w[1]-iy
print(' '.join(f\"{int(x['id'][5:])-100000}@{int(x['bounds'][0]-ox)},{int(x['bounds'][1]-oy)}\" for x in inv if int(x['id'][5:])>=100000))"; }
origin() { c ui | python -c "import sys,json; w=[x for x in json.load(sys.stdin)['widgets'] if x['id']=='slot-9'][0]['bounds']; print(int(w[0]-$1), int(w[1]-$2))" | tr -d "\r"; }

step launch
cd "$G"
# A game left from a run before goes first (its socket must be gone before the next launch).
# Block data models are off by default (HostileConfig): the blocks step turns them on in the game's config.
mkdir -p config
if want blocks && [[ "$STEPS" != *" all "* ]]; then printf 'models {
    B:"Enable Block Data Models"=true
}
' > config/hostilenetworks.cfg; else rm -f config/hostilenetworks.cfg; fi
# The game is already running with its control socket open.
c wait-ready > /dev/null
c options-set tutorialStep none > /dev/null 2>&1
c command "gamerule advance_time false" > /dev/null
c command "gamerule do_mob_spawning false" > /dev/null
c tp 0 100 0 > /dev/null
c fill -12 99 -12 30 99 30 minecraft:stone > /dev/null
c fill -12 100 -12 30 110 30 minecraft:air > /dev/null

if want place; then
step "1 the blocks place, facing the player"
c tp 0.5 100 3.5 > /dev/null; c look 180 0 > /dev/null
c give hostilenetworks:sim_chamber 1 > /dev/null; sel hostilenetworks:sim_chamber
c place 0 100 0 > /dev/null
has "sim chamber faces the player" "$(c block 0 100 0)" "hostilenetworks:sim_chamber\[facing=south"
c setblock 2 100 0 hostilenetworks:loot_fabricator > /dev/null
c setblock 4 100 0 hostilenetworks:data_center_io_port > /dev/null
has "io port energy" "$(c block 4 100 0)" "mode=energy"
c tp 4.5 100 2.5 > /dev/null; c look-at-block 4 100 0 > /dev/null; c select 9 > /dev/null
c interact 4 100 0 > /dev/null; c sleep 1 > /dev/null
has "io port cycles to models" "$(c block 4 100 0)" "mode=models"
has "mode message" "$(c messages)" "Models"
fi

if want sim; then
step "2 the simulation chamber runs a self aware zombie model"
c setblock 0 100 0 hostilenetworks:sim_chamber > /dev/null
put 0 100 0 0 "$MODEL" 1
put 0 100 0 1 hostilenetworks:prediction_matrix 3
energy 0 100 0 2000000
c wait 5 > /dev/null
# Running: under 300 (a cycle), a few ticks either way of 5 (the ctl wait counts client ticks, the chamber server
# ticks; on Dev 7cfdf81 they drift by up to ~6).
has "running" "$(data 0 100 0)" "runtime: 2[2-9][0-9]"
has "matrix used" "$(c container 0 100 0)" '"count":2,"item":"hostilenetworks:prediction_matrix"'
c wait 240 > /dev/null
d=$(c container 0 100 0)
has "base drop" "$d" "hostilenetworks:overworld_prediction"
has "prediction" "$d" '"item":"hostilenetworks:prediction"'
has "iterations" "$(data 0 100 0)" "hostilenetworks:iterations"
has "energy spent (128 a tick)" "$(data 0 100 0)" "energy: 19[67]"
step "2b a faulty model fails"
c setblock 6 100 0 hostilenetworks:sim_chamber > /dev/null
put 6 100 0 0 'hostilenetworks:data_model[hostilenetworks:data_model="hostilenetworks:zombie"]' 1
c wait 3 > /dev/null
has "faulty" "$(data 6 100 0)" "failState: 5"
fi

if want simscreen; then
step "3 the chamber's screen: Java's slots, the model slot gives the model back"
c setblock 0 100 0 hostilenetworks:sim_chamber > /dev/null
put 0 100 0 0 "$MODEL" 1
c tp 0.5 100 2.5 > /dev/null; c look-at-block 0 100 0 > /dev/null; c select 9 > /dev/null
c interact 0 100 0 > /dev/null; c sleep 1 > /dev/null
has "chamber slots" "$(slots 36 153)" "0@-13,1 1@176,7 2@196,7 3@186,27"
shot 03_sim_chamber
read ox oy < <(origin 36 153)
c click-at $((ox - 13 + 8)) $((oy + 1 + 8)) > /dev/null; c sleep 1 > /dev/null
has "click takes the model" "$(c menu)" 'carried.*data_model'
c click-at $((ox - 13 + 8)) $((oy + 1 + 8)) > /dev/null; c sleep 1 > /dev/null
has "click puts it back" "$(c container 0 100 0)" "data_model"
c click-slot 100000 shift > /dev/null; c sleep 1 > /dev/null
hasnt "shift-click moves it out" "$(c container 0 100 0)" "data_model"
has "into the inventory" "$(c inventory)" "data_model"
c close > /dev/null
step "3b automation: a hopper puts a model in; nothing pulls it out"
c setblock 0 100 0 hostilenetworks:sim_chamber > /dev/null
c setblock 0 101 0 minecraft:hopper > /dev/null
put 0 101 0 0 "$MODEL" 1
c setblock 0 99 0 minecraft:hopper > /dev/null
c wait 20 > /dev/null
has "hopper inserts the model" "$(c container 0 100 0)" "data_model"
hasnt "hopper below doesn't take it" "$(c container 0 99 0)" "data_model"
c setblock 0 101 0 minecraft:air > /dev/null; c setblock 0 99 0 minecraft:stone > /dev/null
fi

if want fab; then
step "4 the loot fabricator makes a chosen drop"
c setblock 2 100 0 hostilenetworks:loot_fabricator > /dev/null
put 2 100 0 0 "$PRED" 4
energy 2 100 0 1000000
c tp 2.5 100 2.5 > /dev/null; c look-at-block 2 100 0 > /dev/null; c select 9 > /dev/null
c interact 2 100 0 > /dev/null; c sleep 1 > /dev/null
has "fabricator slots" "$(slots 8 96)" "0@79,62 1@100,7"
read ox oy < <(origin 8 96)
shot 04_fab_before
c click-at $((ox + 18 + 8 + 18)) $((oy + 10 + 8)) > /dev/null; c sleep 1 > /dev/null
shot 04_fab_chosen
c close > /dev/null
has "selection saved" "$(data 2 100 0)" "saved_selections"
c wait 70 > /dev/null
has "iron made" "$(c container 2 100 0)" '"count":8,"item":"minecraft:iron_ingot"'
has "a prediction used" "$(c container 2 100 0)" '"count":3,"item":"hostilenetworks:prediction"'
fi

if want center; then
step "5 the data center in its shell"
X=10; Y=100; Z=10
c fill $X $Y $Z $((X+6)) $((Y+6)) $((Z+6)) minecraft:black_stained_glass > /dev/null
c fill $((X+1)) $((Y+1)) $((Z+1)) $((X+5)) $((Y+5)) $((Z+5)) minecraft:air > /dev/null
c fill $X $Y $Z $((X+6)) $Y $((Z+6)) minecraft:obsidian > /dev/null
c setblock $((X+3)) $((Y+1)) $Z "hostilenetworks:data_center[facing=north]" > /dev/null
c setblock $((X+6)) $((Y+3)) $((Z+3)) "hostilenetworks:data_center_io_port[mode=outputs]" > /dev/null
c wait 25 > /dev/null
has "shell valid" "$(data $((X+3)) $((Y+1)) $Z)" "shellValid: 1"
has "port owned" "$(data $((X+6)) $((Y+3)) $((Z+3)))" "owner"
put $((X+3)) $((Y+1)) $Z 0 "$MODEL" 1
put $((X+3)) $((Y+1)) $Z 25 hostilenetworks:prediction_matrix 8
energy $((X+3)) $((Y+1)) $Z 8000000
c wait 3 > /dev/null
has "no selection" "$(data $((X+3)) $((Y+1)) $Z)" "failStates: \[I; 11"
c command "data merge block $((X+3)) $((Y+1)) $Z {saved_selections:{\"hostilenetworks:zombie\":{mode:\"fixed\",entries:[I;1],cursor:0}}}" > /dev/null
c wait 305 > /dev/null
d=$(c container $((X+3)) $((Y+1)) $Z)
has "outputs" "$d" "minecraft:iron_ingot"
has "base drop" "$d" "overworld_prediction"
step "5b an inputs port in the ceiling takes a hopper's matrices"
c setblock $((X+3)) $((Y+6)) $((Z+3)) "hostilenetworks:data_center_io_port[mode=inputs]" > /dev/null
c setblock $((X+3)) $((Y+7)) $((Z+3)) "minecraft:hopper[facing=down]" > /dev/null
put $((X+3)) $((Y+7)) $((Z+3)) 0 hostilenetworks:prediction_matrix 5
put $((X+3)) $((Y+7)) $((Z+3)) 1 minecraft:dirt 5
c wait 60 > /dev/null
has "matrices went in through the port" "$(c container $((X+3)) $((Y+1)) $Z)" '"count":1[0-9],"item":"hostilenetworks:prediction_matrix"'
has "dirt refused" "$(c container $((X+3)) $((Y+7)) $((Z+3)))" "minecraft:dirt"
step "5b2 an energy port feeds the controller"
c command "data merge block $((X+3)) $((Y+1)) $Z {energy:0}" > /dev/null
step "5c the screen"
c tp $((X+3)).5 $((Y+1)) $((Z-2)).5 > /dev/null; c look-at-block $((X+3)) $((Y+1)) $Z > /dev/null; c select 9 > /dev/null
c interact $((X+3)) $((Y+1)) $Z > /dev/null; c sleep 1 > /dev/null
has "center slots" "$(slots 35 140)" "0@9,21 1@27,21.*25@132,20.*29@132,48"
shot 05_center
c close > /dev/null
step "5d a broken shell"
c setblock $X $((Y+3)) $Z minecraft:air > /dev/null
c wait 25 > /dev/null
has "shell broken" "$(data $((X+3)) $((Y+1)) $Z)" "shellValid: 0"
fi

if want attune; then
step "6 attuning a framework on a zombie"
c command "clear @p" > /dev/null
c tp 0.5 100 6.5 > /dev/null
# The test world is peaceful (no mobs harm the agent); a zombie needs easy for these two steps (NoAI: it never moves).
c command "difficulty easy" > /dev/null
c command "summon minecraft:zombie 0.5 100 8.5 {NoAI:1b,PersistenceRequired:1b}" > /dev/null
c give hostilenetworks:blank_data_model 1 > /dev/null; sel hostilenetworks:blank_data_model
c close > /dev/null 2>&1; c wait 20 > /dev/null
id=$(c entities 8 zombie | python -c "import sys,json; print(json.load(sys.stdin)['entities'][0]['id'])" | tr -cd '0-9')
echo "zombie $id"; c look-at-entity $id > /dev/null; c interact-entity $id; c wait 5 > /dev/null
has "attuned" "$(c inventory)" "hostilenetworks:data_model"
has "message" "$(c messages)" "Zombie"
step "7 a kill with the model in a learner"
c command "clear @p" > /dev/null
c command "give @p hostilenetworks:deep_learner[hostilenetworks:learner_inv=[{slot:0,item:{id:\"hostilenetworks:data_model\",count:1,components:{\"hostilenetworks:data_model\":\"hostilenetworks:zombie\"}}}]]" > /dev/null
c command "give @p minecraft:netherite_sword" > /dev/null
c command "gamemode survival" > /dev/null
sel minecraft:netherite_sword
c look-at-entity $id > /dev/null
for i in 1 2 3 4; do c attack > /dev/null; c wait 12 > /dev/null; done
c command "gamemode creative" > /dev/null
c command "difficulty peaceful" > /dev/null
has "data gained" "$(c command 'data get entity @p Inventory')" 'hostilenetworks:data\\": [1-9]'
shot 07_hud
fi

if want learner; then
step "8 the deep learner's screen"
c command "clear @p" > /dev/null
c command "give @p hostilenetworks:deep_learner" > /dev/null
c command "give @p $MODEL" > /dev/null
sel hostilenetworks:deep_learner
c use-item > /dev/null; c sleep 1 > /dev/null
shot 08_learner_empty
fi

if want tooltips; then
step "9 names: a prediction made by a chamber is named for its mob"
c command "clear @p" > /dev/null
c setblock 0 100 0 hostilenetworks:sim_chamber > /dev/null
put 0 100 0 0 "$MODEL" 1
put 0 100 0 1 hostilenetworks:prediction_matrix 1
energy 0 100 0 2000000
c wait 245 > /dev/null
c command "item replace entity @p hotbar.0 from block 0 100 0 container.3" > /dev/null
c select 1 > /dev/null
has "item name component" "$(c inventory)" "item_name"
c command "say [held]" > /dev/null
c chat "check" > /dev/null
c open-inventory > /dev/null; c sleep 1 > /dev/null
shot 09_inventory
c close > /dev/null
fi

if want jei; then
step "10 JEI: U on a zombie Prediction in a slot lists only its Loot Fabricator cards (survival and creative screens)"
c command "clear @p" > /dev/null
c command "give @p $PRED" > /dev/null
for mode in survival creative; do
  c command "gamemode $mode" > /dev/null; c wait 5 > /dev/null
  c open-inventory > /dev/null; c wait 3 > /dev/null
  [ "$mode" = creative ] && { c click-at 308 205 > /dev/null; c wait 3 > /dev/null; }
  # A drag with an empty pointer from an empty slot to the prediction's leaves the pointer there (a hover), then U.
  b=$(c ui | python -c "import sys,json; d={x['id']:x['bounds'] for x in json.load(sys.stdin)['widgets']}; a,b=d['slot-9'],d['slot-0']; print(int(a[0]+8), int(a[1]+8), int(b[0]+8), int(b[1]+8))" | tr -d "
")
  c drag-at $b > /dev/null; c wait 2 > /dev/null
  c hold u 0.3 > /dev/null; c wait 5 > /dev/null
  shot 10_jei_uses_$mode
  c key esc tap > /dev/null; c wait 2 > /dev/null; c close > /dev/null 2>&1
done
c command "gamemode creative" > /dev/null
fi

if want jade; then
step "11 Jade: the IO port's mode"
c command "clear @p" > /dev/null
c setblock 4 100 0 "hostilenetworks:data_center_io_port[mode=inputs]" > /dev/null
c tp 4.5 100 2.5 > /dev/null; c look-at-block 4 100 0 > /dev/null; c wait 20 > /dev/null
shot 11_jade
fi

if want dcconfig; then
step "12 the Data Center's configuration screen chooses a drop"
X=10; Y=100; Z=10
c fill $X $Y $Z $((X+6)) $((Y+6)) $((Z+6)) minecraft:black_stained_glass > /dev/null
c fill $((X+1)) $((Y+1)) $((Z+1)) $((X+5)) $((Y+5)) $((Z+5)) minecraft:air > /dev/null
c fill $X $Y $Z $((X+6)) $Y $((Z+6)) minecraft:obsidian > /dev/null
c setblock $((X+3)) $((Y+1)) $Z minecraft:air > /dev/null
c setblock $((X+3)) $((Y+1)) $Z "hostilenetworks:data_center[facing=north]" > /dev/null
put $((X+3)) $((Y+1)) $Z 0 "$MODEL" 1
c wait 25 > /dev/null
c tp $((X+3)).5 $((Y+1)) $((Z-2)).5 > /dev/null; c look-at-block $((X+3)) $((Y+1)) $Z > /dev/null; c select 9 > /dev/null
c interact $((X+3)) $((Y+1)) $Z > /dev/null; c sleep 1 > /dev/null
read ox oy < <(origin 35 140)
c click-at $((ox + 9 + 8)) $((oy + 21 + 8)) right > /dev/null; c sleep 1 > /dev/null
shot 12_config
read gw gh < <(c ui | python -c "import sys,json; g=json.load(sys.stdin)['gui_size']; print(int(g[0]), int(g[1]))" | tr -d "\r")
cx=$(( (gw - 176) / 2 )); cy=$(( (gh - 100) / 2 ))
c click-at $((cx + 18 + 18 + 8)) $((cy + 10 + 8)) > /dev/null; c sleep 1 > /dev/null
shot 12_config_chosen
has "config click chose drop 1" "$(data $((X+3)) $((Y+1)) $Z)" 'entries: \[I; 1\]'
c click-at $((cx + 180 + 8)) $((cy + 8)) > /dev/null; c sleep 1 > /dev/null
has "mode button: queue" "$(data $((X+3)) $((Y+1)) $Z)" 'queue'
c click-at $((cx - 22 + 8)) $((cy + 8)) > /dev/null; c sleep 1 > /dev/null
c close > /dev/null
fi

if want directive; then
step "13 the Fabrication Directive copies and applies"
c command "clear @p" > /dev/null
c setblock 2 100 0 hostilenetworks:loot_fabricator > /dev/null
c setblock 6 100 0 hostilenetworks:loot_fabricator > /dev/null
c command "data merge block 2 100 0 {saved_selections:{\"hostilenetworks:zombie\":{mode:\"fixed\",entries:[I;2],cursor:0}},redstoneState:1}" > /dev/null
c give hostilenetworks:fab_directive 1 > /dev/null; sel hostilenetworks:fab_directive
c tp 2.5 100 2.5 > /dev/null; c look-at-block 2 100 0 > /dev/null; c interact 2 100 0 > /dev/null; c wait 5 > /dev/null
has "copied" "$(c command 'data get entity @p SelectedItem')" "fab_selections"
c tp 6.5 100 2.5 > /dev/null; c look-at-block 6 100 0 > /dev/null
c key shift down > /dev/null; c wait 3 > /dev/null
c interact 6 100 0 > /dev/null; c wait 5 > /dev/null
c key shift up > /dev/null
has "applied" "$(data 6 100 0)" "entries: \[I; 2\]"
has "messages" "$(c messages)" "selections"
fi

if [[ "$STEPS" == *" blocks "* ]]; then
step "14 block models (Enable Block Data Models = true)"
c command "clear @p" > /dev/null
c setblock 0 100 4 minecraft:diamond_ore > /dev/null
c give hostilenetworks:blank_data_model 1 > /dev/null; sel hostilenetworks:blank_data_model
c tp 0.5 100 6.5 > /dev/null; c look-at-block 0 100 4 > /dev/null; c interact 0 100 4 > /dev/null; c wait 5 > /dev/null
has "attuned to diamond ore" "$(c command 'data get entity @p Inventory')" "blocks/diamond_ore"
c command "clear @p" > /dev/null
c command "give @p hostilenetworks:deep_learner[hostilenetworks:learner_inv=[{slot:0,item:{id:\"hostilenetworks:data_model\",count:1,components:{\"hostilenetworks:data_model\":\"hostilenetworks:blocks/diamond_ore\"}}}]]" > /dev/null
c command "give @p minecraft:diamond_pickaxe" > /dev/null
c command "gamemode survival" > /dev/null; sel minecraft:diamond_pickaxe
c break 0 100 4 > /dev/null; c wait 10 > /dev/null
c command "gamemode creative" > /dev/null
has "mined data" "$(c command 'data get entity @p Inventory')" 'hostilenetworks:data\\": [1-9]'
fi

c logs | grep -i "panic\|hostilenetworks" | head -20
