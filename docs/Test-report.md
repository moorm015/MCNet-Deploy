# MC-Net RC1 verification record

30 December 2026. Baseline b1e209a, candidate ac75c7b. Windows PowerShell, Python 3.13, Lupa 2.6 with Lua 5.1. No Minecraft process, save, mod, clone, remote repository or deployment was used.

## Commands and results

From the repository root with the isolated dependency installed outside the checkout, the checks used these commands.

~~~powershell
$env:PYTHONPATH="$env:USERPROFILE\MCNet-Recovery\tools"
python -B tools/check.py --base
python -B tools/check.py
python -B tools/scale.py --both
python -B tools/scale.py
$rev="ac75c7bd079dec1dc82d9b0b950b356bc862056a"
$kit="$env:USERPROFILE\MCNet-Recovery\kit-ac75c7b"
python -B tools/kit.py $rev $kit
python -B tools/verify_kit.py $kit $rev
git diff --check
~~~

The builder requires a new directory. Use another output name when repeating. The dependency was installed with Python pip using --only-binary=:all: --target "$env:USERPROFILE\MCNet-Recovery\tools" lupa==2.6. No Python or Lua runtime is installed on a Minecraft computer by these commands.

* Original source from git archive at b1e209a. **14 of 16** programmes passed. messaging_test expected DELIVERED after transport acceptance of a submission. display_config_test expected three train dashboards despite seven registered. Block and infrastructure tests were absent from the console list.
* RC1. **19 of 19 packaged programmes and seven host checks passed**. The runner compiles Lua sources and verifies destinations, versions, catalogue coverage and manifest source existence. Mock CraftOS uses memory-backed storage and controllable clocks. No physical hardware proof.
* Installer test stages all package selections, rejects damaged code, injects a failed kernel activation, keeps old startup, checks rollback and role identity, mocks an HTTP fallback and runs role boot to the first simulated input wait. This does not exercise real parallel scheduling or the Minecraft watchdog. The separately built kit completed eight exact-content install and rollback checks. Recovery test covers R, interrupted activation, log rotation and three failed starts.
* Mail test uses actual network, messaging and core services on a simulated one-tower bus. The recipient boots after submission and both the sender and server restart. One copy arrives and the sender sees DELIVERED. Removing the server also exercises direct fallback. Store tests cover refused writes, retained previous data and rejection of executable archive content. No physical disk rotation test.
* 1,000 alternating modem and timer events then Enter. Instrumenting drawHeader in the test_menu fixture on both revisions counted **1,001 versus 1** draws. Timing profile application and restoration preserve custom channel, preferred tower and core.
* The diamond test checks initial delivery at second 22, alternate path 44 s after link removal, partition 46 s after another break, and recovery with a retry by 40 s after rejoining. These are check windows, not measured minimum convergence times. A first check at 30 s found one outstanding reverse ACK. The additional retry window verifies it clears without a second application delivery. A 5% improvement retains the current attachment. A 50% improvement changes it within the next 20 s check. Duplicate DATA and an older LSA are exercised. With no tower, 150 attempted sends leave at most 112 ordinary entries and all expire by 65 s. No probabilistic weather model.
* Station tests inject explicit mock authority for permitted movements. Additional assertions deny release with no provider and require fresh permission after emergency or fault. Interlocking tests exercise two synthetic sections, shared junction conflict, loss of freshness, uncertain identity and out-of-order samples. Dispatch tests exercise VIP scheduling, simulated elapsed dwell, midnight, overdue and stale status, trip allowance and shutdown exceptions. Bench tests cover meter arithmetic, hysteresis, partial receiving, replay and expiry. All are software models.

## Scale experiment

The --both run established baseline counts and initial candidate results. The final standalone run repeated the candidate after spreading periodic advertisements and adding device ages. Tables use the final candidate numbers. Each row starts simultaneously. Seconds 0 through 59 are warm-up. Seconds 60 through 179 are the comparison window. Peak is the busiest single simulated second. TX counts actual calls to the test modem. RX counts the resulting neighbour modem events before filtering. LSA counts original and forwarded announcements. The 120-second window has one RC periodic wave and 15 baseline waves. Do not extrapolate it as a fixed sustained rate.

| Devices / towers / width | Revision | Start TX | Start peak | Settled TX | Settled peak | RX | LSA TX | Online at end |
|---|---|---:|---:|---:|---:|---:|---:|---:|
|6 / 3 / 3|base|555|72|997|75|2,347|135|6|
|6 / 3 / 3|RC|91|14|173|14|385|9|6|
|80 / 69 / 9|base|85,861|14,352|107,646|7,736|411,773|71,415|80|
|80 / 69 / 9|RC|10,596|1,457|9,765|333|37,813|4,761|80|
|150 / 69 / 9|base|142,941|32,796|145,126|10,853|690,963|71,415|150|
|150 / 69 / 9|RC|13,965|1,545|16,469|552|77,447|4,761|150|
|300 / 69 / 9|base|265,654|94,645|226,207|17,545|1,514,555|71,415|300|
|300 / 69 / 9|RC|21,260|1,777|30,927|944|200,122|4,761|300|
|80 / 69 / 2|base|73,747|10,712|106,278|7,728|334,342|50,865|73|
|80 / 69 / 2|RC|15,285|2,368|12,517|521|39,145|4,761|80|

| Scenario | Next-hop calls base / RC | RC route builds over whole run | Writes base / RC | Mock serialised bytes base / RC |
|---|---:|---:|---:|---:|
|6 line|455 / 68|6|110 / 0|454,245 / 0|
|80 grid|30,779 / 3,692|175|850 / 3|60,831,974 / 60,400|
|150 grid|61,658 / 8,996|301|1,550 / 20|151,346,741 / 795,053|
|300 grid|128,566 / 20,452|524|3,050 / 58|468,524,117 / 4,750,174|
|80 ladder|50,172 / 6,444|220|780 / 3|51,460,124 / 60,403|

The baseline has no route-build counter. Next-hop calls are instrumented separately and are not a count of full graph searches. The 80-device grid shows 90.9% fewer settled transmissions. The two-wide baseline misses seven devices. The TTL changes from 16 to 64 and timing and routing policies change together. This comparison cannot isolate individual causes.

**Regression gates** in tools/scale.lua require full final presence, settled TX below 250 / 12,000 / 20,000 / 36,000 / 15,000 in table order, both peaks below 40 / 3,000 / 3,500 / 4,500 / 3,000 respectively and settled writes at most one quarter the device count rounded up. These are regression budgets calibrated to the synthetic cases, not live requirements.

**Assumptions and limits.** The 80 computers include 69 towers. Larger populations hold tower count fixed. Horizontal and vertical graph edges model loaded radio neighbours. Endpoints attach to one tower. A central server, PDAs, displays, stations and ordinary computers run real communications code, with one shared simulated clock, seed 42 and frames passed as Lua tables. The bus flushes within a simulated second without capacity limits, collision loss, real serialisation cost or queue overflow. The ladder is two wide. The grid is nine wide. No world coordinates supply a link. Network and server tick once a second. RC clients tick every three seconds. All display clients model communications data demand. No foreground, physical detectors or archive UI run in this scale test. Bytes count a test serialiser and in-memory writes. No radio byte limit, TPS, response-time distribution, modem distance accuracy, Java scheduler cost or heap measurement is established.

## Before any live consideration

Verify fresh clone identity and world and computer backup restore. Check modem capabilities, real message size limits at 300 devices, server and PDA capacity, Lua watchdog, simultaneous cold starts, storm range, unloaded chunks, returning PDAs, long partitions, interrupted journal writes, mixed release behaviour on isolation, actual archives and monitor layouts. Log real elapsed time to acknowledgement, detector edge latency, maximum poll gaps, server tick rate, queue and storage trends during a sustained trial. Stop on lost unique messages, instability, unexpected output or unreconciled occupancy. See Commissioning.html.
