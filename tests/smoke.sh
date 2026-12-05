#!/bin/bash
# In-game smoke test: the machines placed with power, one simulation cycle, the fabricator's drop, the Deep Learner's
# kill data, and shift-clicks into each machine's screen. Needs a running game with the mod and its control socket.
# Usage: CTL=ctl.sh G=<game folder> bash smoke.sh   (X Y Z pick the test spot)
. "${CTL:?set CTL to a script that defines c() as a wrapper for sunrise-ctl}"
# Dev ba1f24e: a chat line showing an item with a mod component disconnects the client (the hover item's decoder
# refuses mod component types). /give and /item replace show the item, so they run with command feedback off;
# data get and clear (plain text) keep it on, since the checks read them.
eval "$(declare -f c | sed '1s/^c ()/c_raw ()/')"
c() {
  if [ "$1" = command ] && [[ "$2" == give* || "$2" == "item replace"* ]]; then
    c_raw command "gamerule send_command_feedback false" >/dev/null; c_raw "$@"; local rc=$?
    c_raw command "gamerule send_command_feedback true" >/dev/null; return $rc
  fi
  c_raw "$@"
}
G=${G:?set G to the folder of the test game}
OUT=$G/shots; mkdir -p "$OUT"
X=${X:-40}; Y=${Y:-100}; Z=${Z:-40}
pass=0; fail=0
check() { if echo "$2" | grep -q -- "$3"; then pass=$((pass+1)); echo "PASS $1"; else fail=$((fail+1)); echo "FAIL $1: $(echo "$2" | head -c 400)"; fi; }
same() { if [ "$2" = "$3" ]; then pass=$((pass+1)); echo "PASS $1 ($2)"; else fail=$((fail+1)); echo "FAIL $1: got '$2', want '$3'"; fi; }
shot() { c screenshot "$(cygpath -w "$OUT")\\$1.png" >/dev/null; echo "  shot $1"; }
put() { c command "item replace block $1 $2 $3 container.$4 with $5 $6" >/dev/null; }
hot() { c command "item replace entity @p hotbar.$1 with $2 $3" >/dev/null; }
data() { c command "data get block $1 $2 $3"; }
energy() { c command "data merge block $1 $2 $3 {energy:$4}" >/dev/null; }
# How many of an item the player has (`clear` with a count of 0 only counts).
pcount() { c command "clear @p $1 0" | python -c "
import sys,re
t=sys.stdin.read(); m=re.search(r'Found (\d+)', t); print(m.group(1) if m else 0)" | tr -d '\r'; }
# How many of an item a block's container holds, and where: \"<total> <slot>:<count>...\".
ccount() { c container $1 $2 $3 | python -c "
import sys,json
d=json.load(sys.stdin); s=d.get('slots',[]); hits=[(i,x.get('count',1)) for i,x in enumerate(s) if isinstance(x,dict) and x.get('item')=='$4']
print(sum(n for _,n in hits), ' '.join(f'{i}:{n}' for i,n in hits))" | tr -d '\r'; }
total() { ccount $1 $2 $3 $4 | cut -d' ' -f1; }
# A shift-click on a menu widget: the player's slot-N (N: hotbar 0-8, main 9-35), or a machine's slot-100000+k.
shift() { c click-slot $1 shift >/dev/null; c wait 4 >/dev/null; }
open_at() { c tp $1.5 $Y $(($3+2)).5 >/dev/null; c look-at-block $1 $2 $3 >/dev/null; c select 9 >/dev/null; c interact $1 $2 $3 >/dev/null; c wait 6 >/dev/null; }
# Player + machine stays the same for each item while shift-clicks move it.
conserved() { local id=$1 want=$2 pos=$3; local got=$(( $(pcount $id) + $(total $pos $id) )); same "no duplication or loss of $id" "$got" "$want"; }
# The shift-click kit, each in a known hotbar slot (slot-0 to slot-3); the hand (hotbar 9) stays empty. A stack
# shift-clicked out of a machine lands where the menu puts it, so each machine's step lays the kit out again.
kit() { hot 0 "$MODEL" 1; hot 1 hostilenetworks:prediction_matrix 3; hot 2 minecraft:dirt 5; hot 3 "$PRED" 4; }
MODEL='hostilenetworks:data_model[hostilenetworks:data_model="hostilenetworks:zombie",hostilenetworks:data=1254]'
PRED='hostilenetworks:prediction[hostilenetworks:data_model="hostilenetworks:zombie"]'
SIM="$X $Y $Z"; FAB="$((X+3)) $Y $Z"; DC="$((X+6)) $Y $Z"

echo "== setup (day, peaceful, a floor, the spot loaded)"
c wait-ready >/dev/null
for k in "time set day" "gamerule advance_time false" "weather clear" "difficulty peaceful" "gamerule do_mob_spawning false" "effect give @s minecraft:instant_health 1 5"; do c command "$k" >/dev/null; done
c command "forceload add $((X-4)) $((Z-4)) $((X+12)) $((Z+8))" >/dev/null
c command "fill $((X-4)) $Y $((Z-4)) $((X+12)) $((Y+5)) $((Z+8)) air" >/dev/null
c command "fill $((X-4)) $((Y-1)) $((Z-4)) $((X+12)) $((Y-1)) $((Z+8)) stone" >/dev/null
c command "gamemode creative" >/dev/null
c tp $X.5 $Y $((Z+3)).5 >/dev/null

echo "== 1 the machines place and take power"
c setblock $SIM "hostilenetworks:sim_chamber[facing=south]" >/dev/null
c setblock $FAB "hostilenetworks:loot_fabricator[facing=south]" >/dev/null
c setblock $DC "hostilenetworks:data_center[facing=south]" >/dev/null
check "sim chamber placed" "$(c block $SIM)" "hostilenetworks:sim_chamber"
check "loot fabricator placed" "$(c block $FAB)" "hostilenetworks:loot_fabricator"
check "data center placed" "$(c block $DC)" "hostilenetworks:data_center"
energy $SIM 2000000; energy $FAB 1000000
check "the chamber holds its power" "$(data $SIM)" "energy: 2000000"
check "the fabricator holds its power" "$(data $FAB)" "energy: 1000000"

echo "== 2 one simulation cycle: a zombie model and prediction matrices give a prediction"
put $SIM 0 "$MODEL" 1; put $SIM 1 hostilenetworks:prediction_matrix 3
c wait 5 >/dev/null
check "running" "$(data $SIM)" "runtime: 2[0-9][0-9]"
same "one matrix taken for the run" "$(total $SIM hostilenetworks:prediction_matrix)" 2
c wait 300 >/dev/null
check "the base drop came out (slot 2)" "$(ccount $SIM hostilenetworks:overworld_prediction)" " 2:"
check "a prediction came out (slot 3)" "$(ccount $SIM hostilenetworks:prediction)" " 3:"
check "the run was counted (iterations)" "$(data $SIM)" "hostilenetworks:iterations"
shot main_01_sim

echo "== 3 the fabricator turns a prediction into its chosen drop (iron, drop 1)"
put $FAB 0 "$PRED" 4
c command "data merge block $FAB {saved_selections:{\"hostilenetworks:zombie\":{mode:\"fixed\",entries:[I;1],cursor:0}}}" >/dev/null
c wait 80 >/dev/null
same "8 iron made" "$(total $FAB minecraft:iron_ingot)" 8
same "one prediction used" "$(total $FAB hostilenetworks:prediction)" 3

echo "== 4 the Deep Learner gains data from a kill (a cow: peaceful keeps it)"
c command "clear @p" >/dev/null
c command "give @p hostilenetworks:deep_learner[hostilenetworks:learner_inv=[{slot:0,item:{id:\"hostilenetworks:data_model\",count:1,components:{\"hostilenetworks:data_model\":\"hostilenetworks:cow\"}}}]]" >/dev/null
c command "give @p minecraft:netherite_sword" >/dev/null
c tp $((X+9)).5 $Y $((Z+2)).5 >/dev/null
c command "summon minecraft:cow $((X+9)).5 $Y $((Z+4)).5 {NoAI:1b}" >/dev/null
c wait 10 >/dev/null
id=$(c entities 8 cow | python -c "import sys,json; print(json.load(sys.stdin)['entities'][0]['id'])" | tr -cd '0-9')
c command "gamemode survival" >/dev/null; c select minecraft:netherite_sword >/dev/null
c look-at-entity $id >/dev/null; c wait 15 >/dev/null  # a full charge after the select (select resets it)
for i in 1 2 3 4; do c attack "$id" >/dev/null; c wait 12 >/dev/null; done
c command "gamemode creative" >/dev/null
check "the cow died" "$(c entities 8 cow)" '"entities":\[\]'
check "the learner's cow model gained data" "$(c command 'data get entity @p Inventory')" 'hostilenetworks:data[\\"]*: [1-9]'

echo "== 5 shift-clicks into the chamber (SimChamberMenu: models to 0, its input to 1, nothing else)"
c command "clear @p" >/dev/null
c setblock $SIM air >/dev/null; c setblock $SIM "hostilenetworks:sim_chamber[facing=south]" >/dev/null
kit
open_at $SIM
check "the chamber's screen is open (main's slot ids)" "$(c ui)" '"slot-100000"'
shot main_05_sim_open
shift 2
same "dirt stays with the player" "$(pcount minecraft:dirt)" 5
same "no dirt in the chamber" "$(total $SIM minecraft:dirt)" 0
shift 1
same "matrices refused with no model in" "$(total $SIM hostilenetworks:prediction_matrix)" 0
same "the player keeps them" "$(pcount hostilenetworks:prediction_matrix)" 3
shift 0
check "the model went to slot 0" "$(ccount $SIM hostilenetworks:data_model)" "^1 0:1"
same "the player lost it" "$(pcount hostilenetworks:data_model)" 0
shift 1
check "the matrices went to slot 1" "$(ccount $SIM hostilenetworks:prediction_matrix)" "^3 1:3"
same "the player lost exactly 3" "$(pcount hostilenetworks:prediction_matrix)" 0
shift 3
same "a prediction is refused" "$(total $SIM hostilenetworks:prediction)" 0
same "the player keeps the predictions" "$(pcount hostilenetworks:prediction)" 4
shift 100000
same "the model shift-clicks back out" "$(total $SIM hostilenetworks:data_model)" 0
conserved hostilenetworks:data_model 1 "$SIM"
conserved hostilenetworks:prediction_matrix 3 "$SIM"
c close >/dev/null

echo "== 6 shift-clicks into the fabricator (LootFabMenu: predictions to 0 only)"
c setblock $FAB air >/dev/null; c setblock $FAB "hostilenetworks:loot_fabricator[facing=south]" >/dev/null
c command "clear @p" >/dev/null; kit
open_at $FAB
for s in 0 1 2; do shift $s; done
same "no model, matrix or dirt in the fabricator" "$(( $(total $FAB hostilenetworks:data_model) + $(total $FAB hostilenetworks:prediction_matrix) + $(total $FAB minecraft:dirt) ))" 0
shift 3
check "the predictions went to slot 0" "$(ccount $FAB hostilenetworks:prediction)" "^4 0:4"
same "the player lost exactly 4" "$(pcount hostilenetworks:prediction)" 0
shift 100000
same "and come back out" "$(pcount hostilenetworks:prediction)" 4
conserved hostilenetworks:prediction 4 "$FAB"
c close >/dev/null

echo "== 7 shift-clicks into the data center (DataCenterMenu: models to 0-24, an installed model's input to 25-28)"
c setblock $DC air >/dev/null; c setblock $DC "hostilenetworks:data_center[facing=south]" >/dev/null
c command "clear @p" >/dev/null; kit
open_at $DC
shift 1
same "matrices refused with no model installed" "$(total $DC hostilenetworks:prediction_matrix)" 0
shift 0
check "the model went to slot 0" "$(ccount $DC hostilenetworks:data_model)" "^1 0:1"
shift 1
check "the matrices went to slot 25" "$(ccount $DC hostilenetworks:prediction_matrix)" "^3 25:3"
shift 2; shift 3
same "dirt and predictions refused" "$(( $(total $DC minecraft:dirt) + $(total $DC hostilenetworks:prediction) ))" 0
conserved hostilenetworks:data_model 1 "$DC"
conserved hostilenetworks:prediction_matrix 3 "$DC"
conserved minecraft:dirt 5 "$DC"
shot main_07_center
c close >/dev/null

echo "== 8 a hopper only puts what the chamber's handler takes (SimItemHandler.isValid)"
c setblock $SIM air >/dev/null; c setblock $SIM "hostilenetworks:sim_chamber[facing=south]" >/dev/null
c setblock $X $((Y+1)) $Z "minecraft:hopper[facing=down]" >/dev/null
put $X $((Y+1)) $Z 0 minecraft:dirt 2; put $X $((Y+1)) $Z 1 "$MODEL" 1
c wait 30 >/dev/null
check "the hopper put the model in" "$(ccount $SIM hostilenetworks:data_model)" "^1 0:1"
same "the dirt stayed in the hopper" "$(total $X $((Y+1)) $Z minecraft:dirt)" 2
c setblock $X $((Y+1)) $Z air >/dev/null

c logs | grep -i "panic\|hostilenetworks.*error" | head -10
echo "== $pass passed, $fail failed"
