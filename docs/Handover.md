# Pip | MC-Net local release handover

**Decision** Keep this release for an isolated communications trial. No live rollout. Physical station departures are deliberately inhibited. The railway, power, freight and proximity simulations are TEST-only.

## Recovery and release pins

| Item | Value |
|---|---|
| Branch | dev/0.11-local-foundation |
| Baseline | b1e209a4b4128ce1a173ff3f1b8e9b2bb2302131 |
| Baseline tag | recovery/pre-0.11-b1e209a |
| Programme release | 0.11.0-rc1, protocol 1, offline installer 2.0 |
| Candidate tag | candidate/0.11-rc1-ac75c7b |
| Exact programme commit | ac75c7bd079dec1dc82d9b0b950b356bc862056a |
| Trusted kit | C:\Users\max\MCNet-Recovery\kit-ac75c7b |
| Bootstrap SHA-256 | 9D1DE2BD0C7DCE048F10DCA9A47CE6586EEFA92F139F75F30AE06E22424D86AC |
| Pre-edit full ZIP | C:\Users\max\MCNet-Recovery\2026-12-30-b1e209a\full.zip |
| Complete history | C:\Users\max\MCNet-Recovery\2026-12-30-b1e209a\history.bundle |

The original main was clean and 0 ahead / 0 behind local origin/main. No fetch, push, merge or clone access. The ZIP passed CRC and byte comparisons for all 99 files including Git metadata. Git verified the bundle with complete history. These backups protect source only. Restore to a new directory, never over the working branch. Local commits use MCNet local development as no local Git author was configured. Documentation follows the pinned programme commit.

## Checkpoints and changed areas

* **4a52360** ? installer/install.lua, startup.lua, kernel/boot.lua, manifest, console, diagnostics, tests and tools. Staged release, per-file Adler-32, syntax checks, activation journal, recovery shell, aligned versions, corrected tests.
* **bf1ed74** ? communications/network, routing, network_config, core_config, core_client and core_server under services, menu, tower, display and settings. Cache, coalesced advertisements, hold-down for roaming, no unknown-destination data flood, bounded retries, lighter clients, idle UI and simulation.
* **5d9d312** ? services/system/store.lua, messaging, core server, archive manager and reader. Durable writes before positive receipts, retained duplicate IDs, non-executing format-1 data parser.
* **ceb199d** ? station application and controller, station_config, platform_controller and TEST interlocking. On-demand snapshots, bounded diagnostic history, availability checks, verified local authority requirement, no restored release on emergency clearance.
* **d5e90d7** ? TEST dispatch and bench modules plus tests, console and public test-board labels.
* **ac75c7b** ? role activation transaction, optional indexed mirror, commissioning UI, timing profile and restore, device validation, PDA and server status, wider advertisement staggering, installed-role, startup and reconnect checks. See Inventory.md for the complete 69-file deployment list. Tools are host-only.

## Verified kit sizes

| Role | Files | Programme bytes |
|---|---:|---:|
|Default and generic|26|200,419|
|SERVER|28|297,091|
|PDA|28|217,234|
|TOWER|27|206,989|
|DISPLAY|34|398,183|
|STATION|32|353,532|
|ARCHIVE|27|245,373|
|TEST|55|464,149|

Allow additional space for existing programmes, staging, metadata, data, temporary writes and reserve. The kit requires external capacity or an explicitly approved isolated mirror. The generated bootstrap contains the pin. Do not run installer/install.lua by itself. Do not use the old raw-main updater to test this branch.

## State and compatibility

Existing device identities, programme destinations, core address, preferred tower, channel, message IDs, mailbox, archive format, wiring and passenger graphics remain represented. No world files were read or migrated. This candidate keeps protocol 1 but changes operational assumptions. Do not assume mixed timers, older acknowledgement semantics or a 16-hop fleet are compatible. Keep test radios isolated.

Existing settings override new defaults. The operator can apply or restore test timings using Commissioning checks. This saves .mcnet/timing_backup.lua and writes network.lua and core.lua under .mcnet individually. If interrupted between files, restore both before continuing. The timing backup is separate from programme rollback. New fields include optional mail seen IDs, counters and station dwell / timeout values. The store reader accepts serialised table literals. Preserve and inspect any unusual hand-written files, corrupt data and orphan .tmp files before conversion. Programme rollback does not rewind durable mail, archive commits or timing choices. Use a consistent computer-save backup for a full data rollback.

## Outstanding risks

* Burst reduction is measured in simulation only. Radio broadcasts still reach all listeners in range. Accepted LSAs still propagate mesh-wide. A newly rejoined partition may need the next periodic refresh. Duplicate memory is finite at 2,048 entries per ring. Endpoint and LSA conflicts, multi-restart stale sessions, equal routes and lossy links require longer testing.
* Local pending traffic is capped at 128 with 16 reserved for priority 8+ and a 60-second age limit. Urgency affects originating sends and retries. Relays lack an independent fair priority scheduler. Core presence is based on acknowledged heartbeats. There is no authentication or guaranteed delivery when all paths fail.
* PDA directory checks use revisions but changed data still travels as a full directory. Communication displays request aggregate snapshots. No paging or hard wire-size budget. Server events stop accumulating at the configured limit and increment an omitted-event counter until archived. Full mailbox still rejects new mail. Disk-full, archive readability, late confirmations and long-running reconciliation need real trials.
* Only selected screens use cached rendering. Controls and configuration wizards remain partial. System console commissioning is an inspection checklist plus timing controls, not automatic wire mapping. The old station guide and wiring reference are historical. Do not treat them as an approved wiring schedule.
* Station outputs are inhibited without an authority provider. The logical startup EMPTY state cannot establish real occupancy. Isolate the full output side. There is no commissioned track, junction, dispatch or live ETA feed. Test locks are in-memory and require inspection after restart. The bench does not model simultaneous shared-boundary transitions, real point feedback or distributed authority.
* Simulated fleet selection, dwell, trip limits, maintenance exceptions, energy calculations, inventory and access do not operate the world. No live replacement rotation, shutdown routing, fuel verification, persistent logistics, player authentication, remote unlocking or physical actuation. The complete remaining programme is in ROADMAP.md.

## Trial sequence

1. Obtain Max's approval for the pin and identify the clone by world name, save path, date and server configuration. Independently back up and verify the world, ComputerCraft saves and removable media before eventual deployment.
2. Spare machine. Follow Commissioning.html, including role change, deliberate failed update, rollback and recovery prompt.
3. Isolated tower, core and two PDAs. Prove mail in both directions, offline delivery, restarts, then alternate paths and partitions. Record actual performance and compare Test-report.md.
4. Add a representative isolated station and display. Test detector observation only. Run the TEST scenarios. Never enable automatic trains from this candidate.
5. Only after separate results review and approval, consider further isolated groups of 10, 20, 35, 50 and 69 towers. No production cutover, main update or publication is authorised. Stop and restore the last proven state on regression.
