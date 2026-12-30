# MCNet-Deploy
Minecraft Communications Network for ComputerCraft

Current release **0.11.0-rc3** for ComputerCraft 1.75. Manual updates only. The v0.10.0 menu downloads a small loader. It verifies the length and Adler-32 of the installer in memory before running it. The installer verifies the manifest and each selected file from `c0358671ec1c7431fd60999a86882983b8f1d46e`.

### Back up before recovery

1. Identify each ComputerCraft ID with `id` at the CraftOS prompt. An MC-Net address can differ from the computer ID.
2. Stop the Minecraft instance in CreeperHost. Use its file manager or SFTP access. Open the instance's `server.properties` and find `level-name`.
3. Download the whole `<level-name>/computer/<ID>/` directory for each machine. Include hidden files and folders, especially `.mcnet/` and `.mcnet-update/`. Keep an untouched copy outside the server. Verify the identity in the downloaded `.mcnet/device.lua` if present.

### Failed PDA with an RC1 code backup

Download [recover.lua](https://raw.githubusercontent.com/moorm015/MCNet-Deploy/3b2f28f9d8c1faffe0402cbfd85fc45bc375f0e5/installer/recover.lua) on the PC. The raw file has 22,771 bytes and SHA-256 `d8117a9e9c4aa0a1fb4d5e73e1c455b889a1206ce932553a337765abef30ba56`. Transfer it unchanged into the stopped PDA's computer directory as a **new** file. Never replace an existing file. Start the instance, press R at the MC-Net prompt and run:

```
recover.lua rollback
```

Wait for **Code restored** and then run `reboot`. This consumes the on-device rollback transaction. The external backup remains intact. Recovery needs neither HTTP nor the old temporary installer. It will refuse a completed role change or a first install with no prior system. Stop on error and keep the entire folder.

### Update one isolated computer at a time

Use **System Console > Install or update MCNet** on the restored PDA and then TST-047. Press Enter for GitHub when prompted. HTTP access to raw.githubusercontent.com is needed for online updates. Wait for **Verified release installed** and confirm the RC3 version, identity, settings, contacts and messages across two boots. If a download fails or the installer reports a space shortfall, stop. Never clear user data or backup directories to force an update.

An RC2 console with a previous backup requires explicit acceptance before the next update. Only after backing up and deciding to retire that rollback, type **ACCEPT**, confirm and run the update again. Upgrade a reverted device to RC3 before configuring it. In RC3, accepting while configuring continues the proposed role sync. Check the saved identity after restart. A fresh device cannot recover an identity that was never committed.

Before acceptance, RC3 online code updates retain the verified recovery program. At CraftOS run `.mcnet-update/recover rollback` and reboot only after a successful restore. Keep the installed code intact for compact backups. For an offline kit use its own `bootstrap` with the kit path and `rollback`.

### Verification

Run `python tools/check.py` with lupa and `python tools/cc175.py path/to/ComputerCraft1.75.jar path/to/jjs` with Java 8. The latter uses LuaJ, CraftOS functions and real 1.75 file handles on disposable drives. It drives the original v0.10.0 menu and RC2 and RC3 consoles. HTTP, user input, timers, peripheral events and reboots are simulated. This is not a live Minecraft test.

The linked trial documents describe the earlier offline kit. Its console requires a kit directory. For the published release use the menu above from the existing GitHub-connected system. Test one non-rail endpoint first. Mixed timing profiles may cause intermittent links.

* [Operator guide for Max and Dad](docs/Commissioning.html) ? open locally and print at A4.
* [Pip handover, release pin and recovery](docs/Handover.md)
* [Tests and synthetic performance](docs/Test-report.md)
* [Package inventory](docs/Inventory.md)
* [Remaining development](docs/ROADMAP.md)

Station departures are inhibited. Track, dispatch, power, freight and proximity prototypes are confined to TEST. The historical wiring notes are not commissioning instructions.
