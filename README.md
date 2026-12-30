# MCNet-Deploy
Minecraft Communications Network for ComputerCraft

Current release **0.11.0-rc2** for ComputerCraft 1.75. Manual updates only. The online installer checks program files against commit `a474efdfad60de79507918b2c86d3234db542aee`. HTTP must be enabled.

Use **System Console > Install or update MCNet** on a healthy machine without a pending backup. Press Enter for GitHub if prompted. Keep the previous backup until the installation has passed two boots and you have checked the device details and messages.

### RC1 recovery

Isolate one non-rail device. At the supervisor press R for CraftOS, or use the recovery shell after three failures. On a legacy computer hold Ctrl+T to stop startup. Run `lua` and enter the following line to load the installer in memory.

```lua
r=http.get("https://raw.githubusercontent.com/moorm015/MCNet-Deploy/main/installer/install.lua") f=assert(loadstring(r.readAll())) r.close()
```

* If RC1 still has its pre-update backup, run `if fs.exists(".mcnet-update/previous") then f(nil,"rollback") end` before updating. Only use this for a normal RC1 code update. A role-change rollback can also restore an earlier identity.
* If the TEST update failed during staging, run the installer directly. Restart Minecraft first if the partial file is locked. RC2 clears abandoned installer staging only after checking the ownership marker and transaction state.
* Run `f()`. Wait for **Verified release installed** before running `os.reboot()`. Stop on any error. If space is still insufficient, the installer reports the shortfall. Keep user files and recovery records intact.

RC2 reads the committed mailbox first, then checks .prev and .tmp when needed. A confirmed zero-byte mailbox with no usable or damaged alternatives starts empty. Unrecoverable data remains protected against writes. Back up the computer folder before repairing anything, including .recovery files. See `.mcnet/supervisor.log` for the file and error.

On tight disks, rollback uses verified records referencing the installed RC2 code. Keep that code intact. To undo RC2 before acceptance, load the **RC2** installer as above and run `f(nil,"rollback")`, then reboot after the restore succeeds. Do not use an older kit. Typing ACCEPT at the console source prompt retires the previous backup.

The Lua 5.1 tests run with `python tools/check.py` and lupa. Run `python tools/cc175.py path/to/ComputerCraft1.75.jar path/to/jjs` with Java 8 to exercise the LuaJ, CraftOS and disposable drive tests. HTTP, peripherals, time and events are simulated.

The linked trial documents describe the earlier offline kit. Its console requires a kit directory. For the published release use the menu above from the existing GitHub-connected system. Test one non-rail endpoint first. Mixed timing profiles may cause intermittent links.

* [Operator guide for Max and Dad](docs/Commissioning.html) ? open locally and print at A4.
* [Pip handover, release pin and recovery](docs/Handover.md)
* [Tests and synthetic performance](docs/Test-report.md)
* [Package inventory](docs/Inventory.md)
* [Remaining development](docs/ROADMAP.md)

Station departures are inhibited. Track, dispatch, power, freight and proximity prototypes are confined to TEST. The historical wiring notes are not commissioning instructions.
