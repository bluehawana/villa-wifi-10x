#!/usr/bin/env bash
# Home mesh health check. Read-only: it changes nothing on the router or on
# this computer. Run it from a computer on the home network, in the room you
# want to judge. It measures, then prints findings in plain words.
#
# Usage:  scripts/healthcheck.sh [options]
#   --quick            skip the speed test
#   --expect N         number of mesh units you own (main unit included)
#   --plan MBPS        speed you pay for, to compare against (for example 1000)
#   --conf FILE        file with UNITS="name=address name=address ..."
#                      (default: local/units.conf next to this repo, if any;
#                      use --conf none to ignore it)
#   --show-addresses   print full addresses (default: last number only, so the
#                      output is safe to share)
#
# Without a UNITS list the script guesses which devices are mesh units: those
# whose hardware address has the same maker prefix as the router. Units of one
# brand can carry different prefixes; add more with MESH_OUI="aa:bb:cc dd:ee:ff".
#
# Works on macOS. The Linux paths are written but have not been run on a
# Wi-Fi machine yet. Assumes a home network of the usual /24 size.
#
# Exit code: 0 all fine, 1 warnings, 2 problems.

set -u
QUICK=0; EXPECT=0; PLAN=0; SHOW=0
HERE="$(cd "$(dirname "$0")/.." && pwd)"
CONF="$HERE/local/units.conf"
while [ $# -gt 0 ]; do
  case "$1" in
    --quick) QUICK=1 ;;
    --expect) EXPECT="${2:-0}"; shift ;;
    --plan) PLAN="${2:-0}"; shift ;;
    --conf) CONF="${2:-}"; shift ;;
    --show-addresses) SHOW=1 ;;
    -h|--help) sed -n '2,24p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "Unknown option: $1 (try --help)"; exit 2 ;;
  esac
  shift
done

OS=$(uname -s)
FINDINGS=""
add() { FINDINGS="$FINDINGS$1|$2
"; }
ip_out() { if [ "$SHOW" -eq 1 ]; then echo "$1"; else echo ".${1##*.}"; fi; }
num() { awk -v x="${1:-0}" 'BEGIN{printf "%d", x+0}'; }
is_private() { echo "$1" | grep -qE '^(10\.|192\.168\.|172\.(1[6-9]|2[0-9]|3[01])\.|100\.(6[4-9]|[7-9][0-9]|1[01][0-9]|12[0-7])\.)'; }

# pstat HOST COUNT -> P_LOSS P_AVG P_MAX P_SD (empty when nothing answered)
pstat() {
  local out st
  if [ "$OS" = Darwin ]; then out=$(ping -c "$2" -i 0.2 -t $(( $2 / 3 + 5 )) -q "$1" 2>/dev/null)
  else out=$(ping -c "$2" -i 0.2 -w $(( $2 / 3 + 5 )) -q "$1" 2>/dev/null); fi
  P_LOSS=$(echo "$out" | sed -n 's/.* \([0-9.]*\)% packet loss.*/\1/p')
  st=$(echo "$out" | sed -n 's/.*= \([0-9.\/]*\) ms.*/\1/p')
  P_AVG=$(echo "$st" | cut -d/ -f2); P_MAX=$(echo "$st" | cut -d/ -f3); P_SD=$(echo "$st" | cut -d/ -f4)
  [ -z "$P_LOSS" ] && P_LOSS=100
}

# ---------- 1. route, interface, VPN ----------
VPN=0
if [ "$OS" = Darwin ]; then
  IF=$(route -n get default 2>/dev/null | awk '/interface:/{print $2}')
  GW=$(route -n get default 2>/dev/null | awk '/gateway:/{print $2}')
  WIFI_IF=$(networksetup -listallhardwareports 2>/dev/null | awk '/Wi-Fi|AirPort/{getline; print $2; exit}')
  case "$IF" in utun*|ipsec*|ppp*|tun*)
    VPN=1; IF="${HEALTH_IF:-$WIFI_IF}"; GW=$(ipconfig getoption "$IF" router 2>/dev/null) ;;
  esac
else
  IF=$(ip -4 route show default 2>/dev/null | awk '{for(i=1;i<=NF;i++) if($i=="dev"){print $(i+1); exit}}')
  GW=$(ip -4 route show default 2>/dev/null | awk '{for(i=1;i<=NF;i++) if($i=="via"){print $(i+1); exit}}')
  WIFI_IF=$(iw dev 2>/dev/null | awk '/Interface/{print $2; exit}')
  case "$IF" in tun*|wg*|ppp*|tailscale*)
    VPN=1; IF="${HEALTH_IF:-$WIFI_IF}"
    GW=$(ip -4 route show dev "$IF" 2>/dev/null | awk '/via/{print $3; exit}') ;;
  esac
fi
if [ -z "${GW:-}" ] || [ -z "${IF:-}" ]; then
  echo "Could not find the router. Is this computer connected to the home network?"; exit 2
fi
NET="${GW%.*}"

echo "Home mesh health check, $(date '+%Y-%m-%d %H:%M')"
echo
echo "== Connection of this computer =="
echo "Router: $(ip_out "$GW")   interface: $IF"
if [ "$VPN" -eq 1 ]; then
  echo "VPN: active. Tests below go through $IF directly."
  add WARN "A VPN is active on this computer. It slows everything that goes through it; switch it off before judging the Wi-Fi."
fi

# ---------- 2. Wi-Fi link ----------
BAND=""; WIDTH=""; SIG=""; RATE=""; PHY=""
if [ "$IF" = "${WIFI_IF:-}" ]; then
  if [ "$OS" = Darwin ]; then
    W=$(system_profiler SPAirPortDataType 2>/dev/null | sed -n '/Current Network Information/,/Other Local Wi-Fi Networks/p')
    PHY=$(echo "$W" | awk -F': ' '/PHY Mode/{print $2; exit}')
    CH=$(echo "$W" | awk -F': ' '/Channel/{print $2; exit}')
    BAND=$(echo "$CH" | sed -n 's/.*(\([0-9.]*\)GHz.*/\1/p')
    WIDTH=$(echo "$CH" | sed -n 's/.*, \([0-9]*\)MHz.*/\1/p')
    SIG=$(echo "$W" | awk -F': ' '/Signal/{print $2; exit}' | awk '{print $1}')
    RATE=$(echo "$W" | awk -F': ' '/Transmit Rate/{print $2; exit}')
  else
    L=$(iw dev "$IF" link 2>/dev/null)
    SIG=$(echo "$L" | awk '/signal:/{print $2}')
    RATE=$(echo "$L" | awk '/tx bitrate:/{print $3}')
    FREQ=$(echo "$L" | awk '/freq:/{print $2}')
    WIDTH=$(iw dev "$IF" info 2>/dev/null | sed -n 's/.*width: \([0-9]*\) MHz.*/\1/p')
    F=$(num "$FREQ")
    if [ "$F" -ge 5925 ]; then BAND=6; elif [ "$F" -ge 4900 ]; then BAND=5; elif [ "$F" -gt 0 ]; then BAND=2.4; fi
  fi
  echo "Wi-Fi: ${BAND:-?} GHz, ${WIDTH:-?} MHz wide, signal ${SIG:-?} dBm, link rate ${RATE:-?} Mbps${PHY:+, $PHY}"
  S=$(num "$SIG")
  if [ -n "$SIG" ]; then
    if [ "$S" -lt -72 ]; then add FAIL "Weak Wi-Fi signal here ($SIG dBm). This spot is too far from the nearest unit: move a unit closer, or get this device to join a nearer one (switch its Wi-Fi off and on)."
    elif [ "$S" -lt -65 ]; then add WARN "Wi-Fi signal here is only fair ($SIG dBm). Fine for browsing, limiting for speed."
    else add OK "Wi-Fi signal here is good ($SIG dBm)."; fi
  fi
  case "$BAND" in
    2.4|2) add WARN "This computer is on the 2.4 GHz band, the slowest one. If it supports 5 or 6 GHz, it is either too far from a unit or the faster bands are switched off." ;;
    5) if [ -n "$WIDTH" ] && [ "$(num "$WIDTH")" -le 20 ]; then
         add FAIL "The 5 GHz band is only 20 MHz wide, which caps speed at roughly 100 to 200 Mbps. Set the router's 5 GHz channel bandwidth to 20/40/80 MHz."
       elif [ -n "$WIDTH" ] && [ "$(num "$WIDTH")" -le 40 ]; then
         add WARN "The 5 GHz band is 40 MHz wide. 80 MHz roughly doubles the speed if the router allows it."
       fi ;;
    6) if [ -n "$WIDTH" ] && [ "$(num "$WIDTH")" -lt 160 ]; then
         add WARN "The 6 GHz band is ${WIDTH} MHz wide. 160 MHz or more gives the speed this band is bought for."
       fi ;;
  esac
else
  echo "Wired connection (no Wi-Fi measurements)."
fi

# ---------- 3. mesh units ----------
echo
echo "== Mesh units =="
for i in $(seq 1 254); do
  if [ "$OS" = Darwin ]; then (ping -c 1 -t 1 "$NET.$i" >/dev/null 2>&1 &)
  else (ping -c 1 -W 1 "$NET.$i" >/dev/null 2>&1 &); fi
done
sleep 3
if [ "$OS" = Darwin ]; then
  NEIGH=$(arp -an -i "$IF" 2>/dev/null | grep -v incomplete | sed -n 's/.*(\([0-9.]*\)) at \([0-9a-fA-F:]*\) .*/\1 \2/p')
else
  NEIGH=$(ip neigh show dev "$IF" 2>/dev/null | awk '$2=="lladdr"{print $1, $3}')
fi
# pad hardware addresses (macOS drops leading zeros), keep "address prefix"
NEIGH=$(echo "$NEIGH" | awk '{n=split($2,m,":"); if(n!=6) next; o=""; for(i=1;i<=3;i++){ if(length(m[i])==1) m[i]="0" m[i]; o=o (i>1?":":"") tolower(m[i]) } print $1, o}' | grep -E "^$NET\.[0-9]+ " | grep -v "\.255 ")
DEVICES=$(echo "$NEIGH" | grep -c .)

UNITS=""
if [ -n "$CONF" ] && [ "$CONF" != none ] && [ -f "$CONF" ]; then
  UNITS=$(sed -n 's/^UNITS="\(.*\)"/\1/p' "$CONF")
fi
if [ -n "$UNITS" ]; then
  SOURCE="listed in $(basename "$CONF")"
else
  GW_OUI=$(echo "$NEIGH" | awk -v g="$GW" '$1==g{print $2}')
  OUIS=$(echo "$GW_OUI ${MESH_OUI:-}" | tr 'A-Z' 'a-z')
  UNITS="main=$GW"
  for o in $OUIS; do
    for a in $(echo "$NEIGH" | awk -v o="$o" -v g="$GW" '$2==o && $1!=g{print $1}'); do
      case " $UNITS " in *"=$a "*) ;; *) UNITS="$UNITS unit-${a##*.}=$a" ;; esac
    done
  done
  SOURCE="guessed from the maker prefix of the hardware address"
fi
FOUND=0; LISTED=0
for u in $UNITS; do
  name="${u%%=*}"; host="${u#*=}"; LISTED=$((LISTED+1))
  pstat "$host" 15
  if [ "$(num "$P_LOSS")" -ge 100 ]; then
    echo "  $name ($(ip_out "$host")): NOT ANSWERING"
    add FAIL "Mesh unit \"$name\" does not answer. Check that it has power and what its light shows. A flashing light usually means it is still looking for the main unit."
  else
    FOUND=$((FOUND+1))
    echo "  $name ($(ip_out "$host")): answers, ${P_AVG} ms average, ${P_MAX} ms worst, ${P_LOSS}% lost"
    if [ "$(num "$P_LOSS")" -ge 10 ]; then
      add WARN "Mesh unit \"$name\" loses ${P_LOSS}% of test packets. Its link to the rest of the mesh is weak: move it closer to the unit it connects through, or out into the open."
    fi
  fi
done
echo "  $FOUND unit(s) answering, $SOURCE. $DEVICES devices seen on the network."
if [ "$(num "$EXPECT")" -gt 0 ] && [ "$FOUND" -lt "$(num "$EXPECT")" ]; then
  add FAIL "Only $FOUND of your $EXPECT mesh units are on the network. The missing ones are switched off, not paired, or (if found by guessing) carry a different maker prefix."
elif [ "$FOUND" -ge 2 ]; then
  add OK "$FOUND mesh units are online."
elif [ "$(num "$EXPECT")" -eq 0 ] && [ "$FOUND" -le 1 ]; then
  add WARN "Only the main unit was found. If you own more units, they are not part of the network right now (or pass --expect N so this is checked properly)."
fi

# ---------- 4. steadiness ----------
echo
echo "== Steadiness =="
pstat "$GW" 40
echo "To the router:   ${P_AVG:-?} ms average, ${P_MAX:-?} ms worst, ${P_LOSS}% lost"
R_MAX=$(num "${P_MAX:-0}"); R_LOSS=$(num "$P_LOSS")
if [ "$R_LOSS" -ge 3 ]; then add FAIL "${P_LOSS}% of test packets to the router are lost. Calls and games will stutter. The Wi-Fi link from this spot is unreliable."
elif [ "$R_MAX" -ge 80 ]; then add WARN "The connection to the router is uneven: usually fast, with pauses up to ${P_MAX} ms. Typical for a busy or weak Wi-Fi link; noticeable in video calls and games."
else add OK "The connection to the router is steady."; fi
pstat 1.1.1.1 30
echo "To the internet: ${P_AVG:-?} ms average, ${P_MAX:-?} ms worst, ${P_LOSS}% lost"
if [ "$(num "$P_LOSS")" -ge 100 ]; then add FAIL "No answer from the internet. The line, the fibre or cable box, or the main unit's internet port is the place to look."
elif [ "$(num "$P_LOSS")" -ge 3 ] && [ "$R_LOSS" -lt 3 ]; then add WARN "Packets are lost on the way to the internet but not to the router, which points at the line or the provider, not the Wi-Fi."
fi

if command -v dig >/dev/null 2>&1; then
  DMAX=0; DFAIL=0
  for d in example.com wikipedia.org apple.com; do
    q=$(dig +tries=1 +time=2 "$d" @"$GW" 2>/dev/null | sed -n 's/.*Query time: \([0-9]*\) msec.*/\1/p')
    if [ -z "$q" ]; then DFAIL=$((DFAIL+1)); elif [ "$q" -gt "$DMAX" ]; then DMAX=$q; fi
  done
  echo "Name lookups through the router: slowest ${DMAX} ms, $DFAIL of 3 failed"
  if [ "$DFAIL" -gt 0 ]; then add WARN "Some name lookups through the router failed. Pages will hang before loading. Check the DNS servers set on the router."
  elif [ "$DMAX" -gt 150 ]; then add WARN "Name lookups are slow (${DMAX} ms). Every new page starts with that delay."; fi
fi

# ---------- 5. setup traps ----------
echo
echo "== Setup =="
if command -v traceroute >/dev/null 2>&1; then
  HOP2=$(traceroute -n -m 2 -q 1 -w 1 1.1.1.1 2>/dev/null | awk '$1==2{print $2}')
  if [ -n "$HOP2" ] && [ "$HOP2" != "*" ] && echo "$HOP2" | grep -qE '^(10\.|192\.168\.|172\.(1[6-9]|2[0-9]|3[01])\.)'; then
    echo "Second hop is a private address: two routers in a row."
    add WARN "Two routers are doing the same job one after the other (double NAT): the provider's box and your mesh. It works, but breaks some games, port forwarding and remote access. Put the provider's box in bridge mode, or the mesh in access point mode."
  else
    echo "One router between this network and the internet."
  fi
fi
if [ "$OS" = Darwin ]; then V6=$(ifconfig "$IF" 2>/dev/null | awk '/inet6 [23]/{print $2; exit}')
else V6=$(ip -6 addr show dev "$IF" scope global 2>/dev/null | awk '/inet6/{print $2; exit}'); fi
if [ -z "$V6" ]; then
  echo "IPv6: not in use."
else
  case "$V6" in
    2001:470:*)
      echo "IPv6: in use, through a Hurricane Electric tunnel."
      add WARN "IPv6 here runs through a tunnel (Hurricane Electric). Streaming services tend to treat tunnel addresses as a VPN or a foreign country and may refuse to play. If streaming fails, switch IPv6 off or get it from your provider." ;;
    *) echo "IPv6: in use." ;;
  esac
  if ! curl -6 -s -m 8 -o /dev/null https://www.cloudflare.com/ 2>/dev/null; then
    add WARN "This computer has an IPv6 address, but IPv6 does not reach the internet. Apps then wait for a timeout before falling back. Fix IPv6 on the router or switch it off."
  fi
fi

# ---------- 6. speed ----------
DOWN=0; UP=0
if [ "$QUICK" -eq 0 ]; then
  echo
  echo "== Speed from this spot =="
  LOW=0
  for i in 1 2 3; do
    d=$(curl -4 --interface "$IF" -s -o /dev/null -m 25 -w '%{speed_download}' 'https://speed.cloudflare.com/__down?bytes=90000000' 2>/dev/null | awk '{printf "%d", $1*8/1e6}')
    d=$(num "$d")
    [ "$d" -gt "$DOWN" ] && DOWN=$d
    if [ "$d" -gt 0 ] && { [ "$LOW" -eq 0 ] || [ "$d" -lt "$LOW" ]; }; then LOW=$d; fi
  done
  UP=$(head -c 40000000 /dev/zero | curl -4 --interface "$IF" -s -o /dev/null -m 25 -w '%{speed_upload}' --data-binary @- 'https://speed.cloudflare.com/__up' 2>/dev/null | awk '{printf "%d", $1*8/1e6}')
  UP=$(num "$UP")
  echo "Download: $DOWN Mbps best of 3 (lowest $LOW)   Upload: $UP Mbps"
  if [ "$DOWN" -eq 0 ]; then
    add WARN "The speed test did not complete, so speed was not judged."
  else
    R=$(num "$RATE"); P=$(num "$PLAN")
    if [ "$LOW" -gt 0 ] && [ "$LOW" -lt $(( DOWN / 2 )) ]; then
      add WARN "Speed swings a lot between tests ($LOW to $DOWN Mbps). Either someone else is using the network heavily right now, or a wireless link between units is shared and busy. Run the check again at a quiet moment."
    fi
    if [ "$P" -gt 0 ]; then
      PCT=$(( DOWN * 100 / P ))
      if [ "$PCT" -lt 25 ]; then add FAIL "Download here is $DOWN Mbps, $PCT% of the $P Mbps you pay for."
      elif [ "$PCT" -lt 50 ]; then add WARN "Download here is $DOWN Mbps, $PCT% of the $P Mbps you pay for. Normal for a spot served by a wireless mesh unit; a cable between the units is what raises it."
      else add OK "Download here is $DOWN Mbps, $PCT% of the $P Mbps you pay for."; fi
    else
      add OK "Download $DOWN Mbps, upload $UP Mbps from this spot (pass --plan MBPS to compare with what you pay for)."
    fi
    if [ "$R" -gt 0 ] && [ "$DOWN" -lt $(( R / 5 )) ] && [ "$R" -ge 500 ]; then
      add WARN "This computer's own Wi-Fi link is fast ($R Mbps) but the download is much lower. The slow part is behind the nearest unit: its wireless link to the main unit, or the line itself. Run this check again next to the main unit to tell which."
    fi
    if [ "$R" -gt 0 ] && [ "$R" -lt 300 ] && [ "$DOWN" -lt 150 ]; then
      add WARN "This computer's Wi-Fi link rate is low ($R Mbps), and that is what limits the speed here, not the line."
    fi
  fi
fi

# ---------- findings ----------
echo
echo "== Findings =="
FAILS=$(echo "$FINDINGS" | grep -c '^FAIL|'); WARNS=$(echo "$FINDINGS" | grep -c '^WARN|')
for lvl in FAIL WARN OK; do
  echo "$FINDINGS" | grep "^$lvl|" | while IFS='|' read -r l t; do
    case "$l" in FAIL) tag="PROBLEM";; WARN) tag="CHECK  ";; *) tag="OK     ";; esac
    echo "$tag  $t"
  done
done
echo
if [ "$FAILS" -gt 0 ]; then echo "$FAILS problem(s), $WARNS thing(s) to check."; exit 2
elif [ "$WARNS" -gt 0 ]; then echo "No problems, $WARNS thing(s) to check."; exit 1
else echo "All checks passed."; exit 0; fi
