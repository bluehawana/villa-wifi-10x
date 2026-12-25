# How a villa's Wi-Fi got 10 times faster in two days

Three floors, three mesh units, and why it did not just work.

A three-floor villa with gigabit fibre and three Wi-Fi 7 mesh units had 79 Mbps
one wall away from the router, and two of the three units were not connected
at all. Two days of measuring and fixing, done step by step with an AI coding
assistant, brought it to 580 to 670 Mbps on the ground floor and 390 to 470
Mbps on the top floor. A phone that measured 65 Mbps the evening before the
work started measured 713 Mbps on the top floor two days later.

This page is a summary of a private project: what was wrong, what fixed it,
and what we would tell someone in the same situation. The house is described
only in general terms.

The units here are ASUS, but most of what went wrong would go wrong the same
way with any brand. If yours is a different make, start with
[the checklist for any mesh](#the-checklist-for-any-mesh-any-brand).

![Before: one unit working, two not connected](docs/before.svg)

![After: one unit per floor, linked in a chain](docs/after.svg)

The rings show where each unit's signal comes from. The moving dots show the
path data takes from the fibre box to the top floor: every hop between units
is a radio link that the next floor up depends on.

## Before and after

Same line (1000/1000 Mbps fibre), same three ASUS ZenWiFi BT8 units, same
house. Measured from a laptop on Wi-Fi, December 2026.

| | Before | After |
|---|---|---|
| Download, ground floor, one wall from the main unit | 79 Mbps | 580 to 670 Mbps |
| Response time to the router | 26 ms average | about 3 ms |
| Mesh units online | 1 of 3 | 3 of 3 |
| Download, top floor | not usable, unit offline | 390 to 470 Mbps |
| Phone at the far corner of the ground floor | 56 Mbps | 165 Mbps |
| Phone, Speedtest app | 65 down, 75 up (evening before the work, spot in the house not noted) | 713 down, 587 up (top floor) |
| Told when a unit drops | never | phone alert within about two minutes |

How each figure was taken is described under
[Equipment and how it was measured](#equipment-and-how-it-was-measured). The
short version: compare laptop with laptop and phone with phone, because the
tools count differently.

Not measured: the second floor with a laptop, and the far-corner phone test
after the second floor unit came online.

## The checklist for any mesh, any brand

Ten checks, in the order that paid off here. None of them needs ASUS
equipment. The words in brackets are what other makers tend to call the same
thing in their apps.

1. **Measure before you touch anything.** Run a speed test in every room that
   matters and write the numbers down. Without them you cannot tell a fix from
   a coincidence.
2. **Count the units that really work.** The app listing a unit is not proof.
   A unit is working when devices near it connect through it and it answers on
   the network. Here two of three were listed and dead.
3. **Check the width of the 5 GHz band** (channel width, bandwidth). At 20 MHz
   every device is capped near 100 Mbps however strong the signal. 80 MHz is
   the normal setting.
4. **Use one network name for all bands** (band steering, Smart Connect).
   With a name per band, phones and laptops stay on whichever they joined
   first, often the slowest.
5. **Keep smart-home gadgets on their own 2.4 GHz network,** and phones and
   laptops off it.
6. **Place one unit per floor, roughly above each other, in the open.** Not in
   a cabinet, not behind a TV, not under a table. A unit hidden for looks costs
   speed; here a closed utility room cost about a quarter.
7. **Look at how the units link to each other** (topology, backhaul). Each
   unit should link to the nearest one, not skip a floor. If the app lets you
   choose a unit's partner, choose it. Do not trust it to stay right after a
   restart.
8. **Use a cable between units wherever you can** (wired backhaul, Ethernet
   backhaul). Every radio hop between units costs roughly half the speed. And
   check where wall outlets really end: they only help if the other end is in
   your own router, not in the provider's box.
9. **When pairing fails for no reason, suspect the newest feature.** Switch off
   the latest additions (here it was MLO, a Wi-Fi 7 feature), pair the units
   side by side, and search the maker's support site for the exact symptom and
   firmware number.
10. **Test what your household actually uses after every change.** A streaming
    app that will not play tells you more than a perfect score on a test page.

Then, once it works: get told when it stops. A script that checks each unit
every minute and sends a phone alert costs nothing and saves the "is it just
me?" conversation.

**What on this page is ASUS-specific**

| Specific to these units | The general point |
|---|---|
| MLO must be off on firmware 3.0.0.6.102_58601 | New features can break the basics; look up your firmware's known issues |
| Light colours: blue, white, yellow, red | Learn what your units' lights mean before you need to |
| Menu names: AiMesh, Smart Connect, Preferred WiFi Uplink AP, Roaming Assistant | Every maker has these under other names |
| The phone app and web page cannot be used together | Use one way of managing the system at a time |

The [health check script](#the-health-check-script) does not care about the
brand. It measures from the computer it runs on, and you can tell it your
units' addresses.

## Equipment and how it was measured

**Equipment**

| Part | What |
|---|---|
| Line | Fibre, 1000/1000 Mbps, through the network operator's fibre box |
| Mesh | Three ASUS ZenWiFi BT8 (Wi-Fi 7, three bands: 2.4, 5 and 6 GHz) |
| Main unit firmware | 3.0.0.6.102_58601 (the two other units: 3.0.0.6.102_58816) |
| Test laptop | MacBook Pro with Wi-Fi 7, on the 6 GHz band at 160 MHz when near a unit |
| Test phone | iPhone 12 with the Speedtest app |

**Measurements**

| What | How |
|---|---|
| Laptop speed, top floor | `curl` download of 90 MB and upload of 40 MB against Cloudflare's speed test server, one connection, best of three |
| Laptop speed, ground floor (79 and 580 to 670 Mbps) | The scan script of day one, which ran Apple's `networkQuality` and a 50 MB download. The notes do not say which of the two each figure came from |
| Phone speed | Speedtest app, several connections at once |
| Response time and loss | `ping`, 20 to 40 packets, to each unit and to 1.1.1.1 |
| Signal and link rate of the laptop | macOS `system_profiler` (band, channel width, dBm, Mbps) |
| Link between the units | The router's own mesh page: band, signal in dBm and its rating |

A one-connection download reads lower than a several-connection test on the
same link. That is why the phone shows 713 Mbps on the top floor where the
laptop shows 390 to 470. Every test was run with any VPN switched off.

## What was wrong

None of it was the line, and none of it was the house. Every fault was a
setting or a connection, and none was visible from the app's green "all good"
screen.

1. **The 5 GHz band was locked to 20 MHz.** Strong signal, but every device
   topped out near 100 Mbps.
2. **Two units were paired but not connected.** Their lights were on, the app
   listed them, and they carried no traffic.
3. **Pairing failed every time.** The wizard climbed to about 20%, fell back to
   0% and gave up.
4. **Phones sat on the slow network.** With a separate name per band, phones
   and laptops rejoin by habit, not by speed.
5. **A unit chose a bad partner.** After a restart the top floor unit linked
   straight to the ground floor, two floors down, and stayed there.
6. **Wall network outlets were plugged into the wrong box,** so a unit cabled
   upstairs could never have joined.

## What fixed it, in order

1. **Measure first.** A scan from a laptop found faults 1 and 2 in minutes.
2. **Widen the 5 GHz band** to 20/40/80 MHz. This alone took 79 Mbps to several
   hundred.
3. **One Wi-Fi name for all bands,** and the smart-home network limited to
   2.4 GHz so phones stay off it.
4. **Pair the units side by side,** from the router's web page only, with the
   phone app closed. The app and the web page cannot be used together.
5. **Turn MLO off on the main unit.** This was the step that made the mesh
   work at all. See [the section below](#the-one-switch-that-saved-the-day-mlo).
6. **Move the units to their floors,** each one standing in the open.
7. **Pin the top floor unit to the second floor unit** as its preferred
   partner. Its link went from "OK" at −77 dBm to "Great" at −68 dBm.
8. **Turn on roaming help** (ASUS calls it WiFi Agile Multiband; Roaming
   Assistant was already on), so the mesh can point a device to a nearer unit.
9. **Add a watchdog.** A small script checks every unit once a minute and a
   server outside the home checks the line. A phone alert goes out when
   something stays down.

## The one switch that saved the day: MLO

Everything else on this page made the network better. This one made it work
at all.

**What MLO is.** Multi-Link Operation is a Wi-Fi 7 feature. A device normally
talks to the router on one band at a time. With MLO it can use two or three
bands at once as a single connection, which can make it faster and steadier.
It is on by default on these units, and the units can also use it for the
radio link between each other.

**What went wrong.** On main-unit firmware 3.0.0.6.102_58601, the other units
cannot hold or build their link to the main unit while MLO is on. ASUS
describes the symptom in its support page: after the system has run for a
while, the main unit shows its normal white light and a node blinks blue. That
matches how this started: the house was left alone for ten weeks, and the upper
units were blinking blue on return.

It also explains why pairing kept failing. Reset, search, found, pairing starts,
the counter climbs to about 20%, falls to 0%, "unable to add". Every attempt,
whether from the phone app or the web page, with the units side by side.

**What we did.** On the main unit: Wireless, MLO tab, switch MLO off. Nothing
else. About two minutes later the unit that had failed all morning joined by
itself, without a new pairing attempt. The third unit was added in one go.

**What it costs.** Devices lose the option of a multi-band connection. They
still connect on 6 GHz, 5 GHz or 2.4 GHz as before, and the speeds on this page
were all measured with MLO off.

**What we do not know.** ASUS's page gives the fix, not the cause. Its second
fix is to update the main unit to 3.0.0.6.102_58816, which neither the router's
update check nor the download page offered when this was written. Once that
update can be installed, MLO goes back on, and we will see whether the units
stay connected.

**The lesson.** The newest feature was the one that broke the basics, and
nothing on screen said so: the app showed the units as paired, and the wizard
only said "unable to add". The answer was on the vendor's support site under
the exact symptom and firmware number. Search for those two things first.

Source: [ASUS FAQ 1057798](https://www.asus.com/support/faq/1057798/).

## Tips

**If you are about to spend more money**

- A cable between units beats a more expensive unit. Each wireless hop costs
  roughly half the speed: here, 650 Mbps at the main unit and 430 two hops up.
- More units is not better. One per floor, stacked roughly above each other,
  is the shape that worked.
- Position is free. In the open, about a metre off the floor, not in a cabinet,
  not under a table.
- The box will not set itself up well. Plan an hour of checking after the
  wizard says it is done.

**If you enjoy doing it yourself**

- Measure before you change anything, and change one thing at a time.
- Do not trust the progress bar or the app. Read the mesh list and test each
  unit directly.
- Learn the lights on your units. Here: solid blue is ready to be added,
  flashing blue is searching, white is online. ASUS adds: yellow means a weak
  link between units, red means no internet or a unit cut off.
- A wall outlet only helps if its other end is plugged into your router.
- After any Wi-Fi setting change the units drop for a minute or two and come
  back. Wait before concluding something broke.
- Laptops and TVs hold on to a far unit. Switch their Wi-Fi off and on after
  moving things.
- Keep a diary. Half of day two's fixes came from day one's notes.

## What we tried and took out again: IPv6

Not every step was a step forward. This one cost most of an afternoon, and
at the end of it everything we had set up was removed.

**Why we wanted it.** Some services we use are reachable only over IPv6, and
the internet provider does not deliver IPv6 on this fibre network.

**What we built.** A free IPv6 tunnel from Hurricane Electric, set up on the
main unit.

1. An old tunnel from years ago still existed. It ended on another continent,
   163 ms away, and would have slowed everything. We did not use it.
2. We created a new tunnel to the nearest endpoint, 17 ms away, and set the
   router to use it. It came up on the first try.
3. [test-ipv6.com](https://test-ipv6.com/) gave 10 out of 10. On paper, done.

**What it cost, measured.** Downloads over IPv6 were about a third slower than
over IPv4, and the addresses showed up as located in the United States.

**Where it broke.** That evening HBO Max would not open on a phone or on the
TV box, and Netflix would not play. The streaming servers answered normally
over IPv4 from a laptop. The difference was the tunnel: these services also
have IPv6 addresses, devices prefer IPv6 when they have it, and streaming
services tend to treat tunnel addresses as a VPN or a foreign country.

**What we tried before giving up.**

- Giving IPv6 only to the one device that needed it, by switching off the
  router's automatic IPv6 hand-out. That does not work when the device is a TV
  box with no place to type an address by hand, and the same box runs the
  streaming apps.
- Switching the hand-out back on and testing each service one by one.

**What we did in the end.** IPv6 off on the router, completely. HBO Max worked
again within minutes. The TV box kept failing to play video until it had been
restarted twice, because it was still holding on to its old IPv6 settings.

**What we learned.**

- A perfect score on a test page is not the test. Play the things your
  household actually watches before you keep a change.
- A tunnel gives you reach, not speed, and it changes where services think
  you are.
- IPv6 from the provider itself avoids all of this. That is the plan for the
  next contract, not another tunnel.
- After removing IPv6, restart the devices that had it. Some keep trying the
  old path.

Rome was not built in a day. The table at the top shows two days of work;
this section is the part of those two days that ended back where it started,
with one thing gained: we know why.

## The health check script

[`scripts/healthcheck.sh`](scripts/healthcheck.sh) runs on a Mac in the room
you want to judge. It changes nothing. It measures and then says what it found
in plain words.

```
./scripts/healthcheck.sh --plan 1000 --expect 3
```

Output from the top floor of this house:

```
Home mesh health check, 2026-12-25 07:55

== Connection of this computer ==
Router: .1   interface: en0
Wi-Fi: 6 GHz, 160 MHz wide, signal -37 dBm, link rate 2401 Mbps, 802.11be

== Mesh units ==
  main (.1): answers, 10.122 ms average, 58.137 ms worst, 0.0% lost
  second-floor (.148): answers, 6.626 ms average, 44.449 ms worst, 0.0% lost
  top-floor (.193): answers, 9.547 ms average, 65.437 ms worst, 0.0% lost
  3 unit(s) answering, listed in units.conf. 16 devices seen on the network.

== Steadiness ==
To the router:   8.163 ms average, 65.468 ms worst, 0.0% lost
To the internet: 17.742 ms average, 76.829 ms worst, 0.0% lost
Name lookups through the router: slowest 7 ms, 0 of 3 failed

== Setup ==
One router between this network and the internet.
IPv6: not in use.

== Speed from this spot ==
Download: 348 Mbps best of 3 (lowest 258)   Upload: 407 Mbps

== Findings ==
CHECK    Download here is 348 Mbps, 34% of the 1000 Mbps you pay for. Normal
         for a spot served by a wireless mesh unit; a cable between the units
         is what raises it.
CHECK    This computer's own Wi-Fi link is fast (2401 Mbps) but the download
         is much lower. The slow part is behind the nearest unit: its wireless
         link to the main unit, or the line itself. Run this check again next
         to the main unit to tell which.
OK       Wi-Fi signal here is good (-37 dBm).
OK       3 mesh units are online.
OK       The connection to the router is steady.

No problems, 2 thing(s) to check.
```

Limits: it is tested on macOS only. The Linux parts are written but have not
been run. Without a list of your units it guesses them from the hardware
address, and that guess missed one of the three units here. `--help` shows how
to list them.

## How the AI was used

The work was done in a terminal with Claude Code, which could run commands on
the laptop and operate the router's web page in a browser. The person stayed
in charge of anything physical and of every password.

What worked well:

- **Measuring instead of guessing.** Each "it feels slow" became a number, and
  each change was checked with the same test afterwards.
- **Reading the router page by page** to compare what was set with what was
  planned.
- **Finding the vendor's own fix.** The MLO answer came from searching ASUS
  support for the exact symptom and firmware number.
- **Writing things down** as the work went, including what was not verified.

Where it was wrong, and how that was caught:

- It recommended the IPv6 tunnel. A TV that would not play caught that.
- It assumed the units had been carried upstairs when they were still on the
  table, and reported "nearest unit" results that meant nothing. The person
  corrected it and the test was redone after placement.
- An early guess that the fibre box link was limited to 100 Mbps was wrong.
  The manual and an upload test disproved it.

The pattern that held: the AI is fast at measuring, reading and trying, and a
person on site is still needed to say what the lights show, move the hardware
and notice when a result does not match the room.

## Resources

What we read, and what each one was used for.

**ASUS support pages**

| Page | Used for |
|---|---|
| [FAQ 1057798: BT8 node blinking blue while the router shows white](https://www.asus.com/support/faq/1057798/) | The fix that ended the pairing failures: turn MLO off on firmware 3.0.0.6.102_58601 |
| [FAQ 1035087: Set up an AiMesh system from the web page](https://www.asus.com/support/faq/1035087/) | The pairing steps: units 1 to 3 metres apart, reset the node, search from the main unit |
| [FAQ 1035130: Why can I not find any AiMesh node?](https://www.asus.com/support/faq/1035130/) | Checklist when the search finds nothing. Note that it asks for WPS to be on during the search |
| [FAQ 1047005: Assign a preferred uplink AP](https://www.asus.com/support/faq/1047005/) | Pinning the top floor unit to the unit one floor below |
| [FAQ 1044184: Ethernet Backhaul Mode and Backhaul Connection Priority](https://www.asus.com/support/faq/1044184/) | Why Ethernet Backhaul Mode must stay off when any unit is wireless |
| [FAQ 1044577: ZenWiFi status from the light colour](https://www.asus.com/support/faq/1044577/) | What each light colour means |
| [FAQ 1036730: Roaming Assistant](https://www.asus.com/support/faq/1036730/) and [FAQ 1042471: Wi-Fi Agile Multiband](https://www.asus.com/support/faq/1042471/) | The two settings that help a device move to a nearer unit |
| [ZenWiFi BT8 firmware downloads](https://www.asus.com/supportonly/zenwifi%20bt8/helpdesk_bios/) | Checking whether a newer firmware exists than the router offers by itself |
| [ZenWiFi BT8 user guide (PDF)](https://dlcdnets.asus.com/pub/ASUS/wireless/BT8/E24422_ZenWiFi_BT8_UM_WEB.pdf) | Ports, buttons and lights |

**Tools and services**

| What | Used for |
|---|---|
| [Speedtest](https://www.speedtest.net/) | Phone speed tests and their history |
| [Cloudflare speed test](https://speed.cloudflare.com/) | The server the laptop download and upload tests ran against |
| [ntfy](https://ntfy.sh/) | Free phone alerts from the watchdog, no account needed |
| [Hurricane Electric tunnel broker](https://tunnelbroker.net/) and [test-ipv6.com](https://test-ipv6.com/) | The IPv6 tunnel that was tried and switched off again |

## Still open

- The in-wall network cables to the second floor give no signal since they
  were re-plugged. With a cable, the upper floors would be faster.
- The main unit is one firmware version behind the other two. MLO stays off
  until the update is offered.
- The watchdog detects and alerts. It does not repair anything yet.
- Download on the top floor swings between about 120 and 400 Mbps when a TV
  there is streaming. The shared wireless link is the suspect, not yet confirmed.
