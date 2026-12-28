# Make TV Dumb Again

## Disclaimer

1. These instructions are provided as is, with no warranty. Use them at your own risk.
   Everything here can be undone, and a factory reset restores every preinstalled app.
2. The same approach may work on other Android TVs, but package names differ between brands and models.
   Check your own list with `adb shell pm list packages | sort` before disabling anything.
3. Keep monitoring the TV's outgoing traffic, and block more domains if needed.

## About

Notes and scripts for trimming the preinstalled apps on a Xiaomi Mi TV Q1 75" (Android TV) over ADB,
and since then on a Prism+ 4K Google TV as well (see [Prism+ 4K TV](#prism-4k-tv)).
The TV has only 2 GB of RAM and Xiaomi no longer updates it, so the background services it ships with
(analytics, update checks, recommendation rows, casting, voice) cost real memory and send usage data home.
Nothing here roots the TV: apps are disabled or removed for the user profile only, and everything can be undone.

Quick start: see [Using the scripts](#using-the-scripts) at the bottom. The package lists are in [`packages/`](packages/).

## Tested on Xiaomi TV

- model: MiTV-MOOQ1
- version: ATVE 17.0.5

```
> for p in ro.product.manufacturer ro.product.model ro.product.device ro.build.version.release ro.build.version.sdk ro.build.version.security_patch ro.build.display.id ro.build.fingerprint; do echo "$p: $(adb shell getprop $p)"; done
ro.product.manufacturer: Xiaomi
ro.product.model: MiTV-MOOQ1
ro.product.device: tarzan
ro.build.version.release: 10
ro.build.version.sdk: 29
ro.build.version.security_patch: 2022-04-05
ro.build.display.id: QTG3.200305.006.4322
ro.build.fingerprint: Xiaomi/tarzan/tarzan:10/QTG3.200305.006/4322:user/release-keys
```

## Hardware

What the TV reports about itself (measured after the debloat), next to Xiaomi's
[spec page](https://www.mi.com/global/product/mi-tv-q1-75/specs/):

| | Reported by the TV | Xiaomi's spec page |
| --- | --- | --- |
| SoC | `m7632` | MediaTek MT9611 |
| CPU | 4 cores, CPU part `0xd05` (Cortex-A55), up to 1.5 GHz | Quad-core, up to 1.5GHz |
| GPU | Mali-G52 | Mali G52 MP2 |
| RAM | 1,841,816 kB total (about 1.76 GiB), 952,052 kB available, plus about 400 MB swap | 2GB |
| Storage | `/data` 11G, 2.8G used, 8.2G free; Android reports 16 GB in total | 32GB |
| Kernel | Linux 4.19.79+, 32-bit (`armv7l`, `armeabi-v7a`) | |

The storage doesn't add up: all mounted partitions together come to about 13 GiB, and Android reports
16 GB, against the advertised 32 GB. Where the rest is isn't confirmed. One theory, not verified yet: there may be
two 16 GB chips, with the second used as a backup or spare. `/proc/partitions` and `/sys/block/mmcblk0/size`
would show the real size, but both return "Permission denied" without root.

Listing the block devices shows a single eMMC device, `mmcblk0`, with 36 partitions (`mmcblk0p1` to `mmcblk0p36`)
plus `mmcblk0boot0` and `mmcblk0boot1`, the chip's own boot areas. There's no `mmcblk1` or any other storage device,
so what Android can see doesn't support the two-chip theory, though a chip hidden from Android can't be ruled out.
The chip's real size is still unconfirmed, because the unmounted partitions can't be sized without root.

```bash
adb shell 'ls /sys/block; ls /dev/block'
```

The partition names, from `/dev/block/by-name` (the same list also appears under `/dev/block/platform/mstar_mci.0/by-name`):

```bash
adb shell 'ls -l /dev/block/by-name/ /dev/block/platform/*/by-name/ 2>&1'
```

```
p1  MBOOT           p2  MPOOL           p3  vbmeta          p4  tvcertificate
p5  ciplus          p6  eeprom_a        p7  tvconfig        p8  misc
p9  recovery        p10 boot            p11 optee           p12 armfw
p13 RTPM            p14 dtb             p15 dtbo            p16 metadata
p17 frc             p18 MBOOTBAK        p19 linux_rootfs_a  p20 basic_a
p21 3rd_a           p22 3rd_rw          p23 vbmeta_a        p24 dvbsdb_a
p25 cha             p26 chb             p27 upgrade         p28 schedpvr
p29 oem             p30 super           p31 cache           p32 tvservice
p33 factory_a       p34 vbmeta_system   p35 ipanic          p36 userdata
```

`MBOOTBAK` looks, by its name, like a backup of the bootloader (`MBOOT`), and there's a `recovery` partition.
Several names end in `_a` but none in `_b`, and there's only one `super` partition, so no full spare copy of the system shows up.
That makes a single 16 GB chip the likeliest reading, but it stays unconfirmed until the partition sizes can be read, which needs root.

```
> adb shell '
echo "== SoC"; getprop ro.board.platform; getprop ro.hardware; getprop ro.product.cpu.abi
echo "== CPU"; echo "cores: $(grep -c ^processor /proc/cpuinfo)"; grep -E "Hardware|CPU part" /proc/cpuinfo | sort | uniq -c
echo "max kHz: $(cat /sys/devices/system/cpu/cpu0/cpufreq/cpuinfo_max_freq 2>/dev/null)"
echo "== GPU"; dumpsys SurfaceFlinger | grep GLES
echo "== RAM"; grep -E "MemTotal|MemAvailable|SwapTotal" /proc/meminfo
echo "== Storage"; df -h /data
'
== SoC
m7632
m7632
armeabi-v7a
== CPU
cores: 4
      4 CPU part	: 0xd05
      2 Hardware	: m7632
max kHz: 1500000
== GPU
GLES: ARM, Mali-G52, OpenGL ES 3.2 v1.r21p0-01rel0.Bifrost-20210708.87ac123
== RAM
MemTotal:        1841816 kB
MemAvailable:     952052 kB
SwapTotal:        409596 kB
== Storage
Filesystem            Size  Used Avail Use% Mounted on
/dev/block/mmcblk0p36  11G  2.8G  8.2G  26% /data
> adb shell uname -a
Linux localhost 4.19.79+ #1 SMP PREEMPT Wed Apr 20 03:27:50 CST 2022 armv7l
```

```
> adb shell 'dumpsys mount | grep -i "total size"; cat /sys/block/mmcblk0/size; df -h'
Internal storage (null) total size: 16000000000 (16777216000000000 MiB)
cat: /sys/block/mmcblk0/size: Permission denied
Filesystem            Size  Used Avail Use% Mounted on
tmpfs                 899M  632K  899M   1% /dev
tmpfs                 899M     0  899M   0% /mnt
tmpfs                 899M     0  899M   0% /apex
/dev/block/dm-2       1.5G  1.5G     0 100% /
/dev/block/dm-3       212M  211M     0 100% /vendor
/dev/block/mmcblk0p29 4.2M   28K  4.0M   1% /oem
/dev/block/mmcblk0p31  90M   80K   87M   1% /cache
/dev/block/mmcblk0p33 928K   72K  756K   9% /factory
/dev/block/mmcblk0p7  153M   56M   94M  38% /vendor/tvconfig
/dev/block/mmcblk0p4   59M  2.4M   55M   5% /vendor/tvcertificate
/dev/block/mmcblk0p36  11G  2.8G  8.2G  26% /data
/dev/block/mmcblk0p22 144M  2.5M  138M   2% /data/vendor/3rd_rw
tmpfs                 899M  220K  899M   1% /data/vendor/tmp
/data/media            11G  2.8G  8.2G  26% /storage/emulated
> adb shell 'grep -E "mmcblk0$" /proc/partitions'
grep: /proc/partitions: Permission denied
```

## Enable Developer mode

Press the build number 7 times to unlock the Developer menu.

## Install Android platform tools

```bash
 brew install --cask android-platform-tools
```

## Connect to the TV

```bash
adb connect 192.168.1.33:5555
```

If `adb connect` is refused, put the TV on Wi-Fi instead of Ethernet. Some TVs only keep network or Wireless debugging
switched on while they're on Wi-Fi: the Prism+ had to be moved to Wi-Fi before ADB would connect
(see [Prism+ 4K TV](#prism-4k-tv)). You can go back to Ethernet once you're done.

## List running applications

```bash
adb shell dumpsys meminfo | head -50
Applications Memory Usage (in Kilobytes):
Uptime: 39143363 Realtime: 186905627

Total PSS by process:
    121,974K: com.netflix.ninja (pid 20822 / activities)
    117,806K: com.google.android.tvlauncher (pid 20372 / activities)
     94,457K: com.google.android.youtube.tv (pid 12469)
     91,212K: com.google.android.gms (pid 13211)
     83,736K: com.spotify.tv.android (pid 14197)
     73,793K: system (pid 3371)
     71,762K: com.google.android.katniss:search (pid 24038)
     70,723K: com.android.vending (pid 23618)
     61,062K: com.android.tv.settings (pid 4122)
     55,328K: com.google.android.katniss:interactor (pid 30739)
     48,758K: com.mitv.tvhome.atv (pid 24059)
     44,715K: com.xiaomi.mitv.updateservice (pid 31025)
     34,439K: com.google.android.videos (pid 24142)
     33,084K: xiaomi.tvservice (pid 4437)
     30,875K: com.android.systemui (pid 3771)
     27,175K: com.google.android.packageinstaller (pid 24590)
     25,617K: com.android.vending:background (pid 24357)
     22,508K: dtv_svc (pid 3212)
     20,258K: com.google.android.inputmethod.latin (pid 30255)
     19,287K: com.google.android.tvrecommendations (pid 14602)
     16,075K: com.google.android.apps.mediashell (pid 5402)
     15,076K: com.miui.tv.analytics (pid 29760)
     13,592K: surfaceflinger (pid 2753)
     11,586K: com.google.android.tungsten.setupwraith (pid 23871)
     10,831K: com.mediatek.tv.agent (pid 3829)
     10,489K: com.google.android.permissioncontroller (pid 24475)
      9,646K: com.xiaomi.android.tvsetup.partnercustomizer (pid 4453)
      9,582K: com.android.bluetooth (pid 3751)
      9,343K: com.xiaomi.mitv.smartshare (pid 23254)
      9,338K: com.google.android.youtube.tv.recommendations (pid 22533)
      8,306K: com.mitv.milinkservice (pid 7595)
      8,267K: com.google.android.tv.remote.service (pid 29990)
      8,018K: com.mediatek.wwtv.tvcenter (pid 6100)
      7,140K: android.hardware.graphics.composer@2.2-service (pid 2730)
      6,801K: android.process.media (pid 24694)
      6,694K: com.mediatek.tv.service (pid 4478)
      5,933K: com.android.providers.tv (pid 23107)
      5,815K: audioserver (pid 2750)
      5,787K: com.google.process.gservices (pid 23693)
      5,769K: com.google.process.gapps (pid 24296)
      5,689K: com.android.settings.intelligence (pid 23828)
      5,141K: media.codec (pid 2867)
      4,920K: com.android.keychain (pid 24639)
      4,708K: media.extractor (pid 2860)
      4,555K: logd (pid 2394)
      4,275K: com.mediatek.tvinput (pid 4414)
```

## List of installed packages

```bash
package:android
package:android.auto_generated_rro_product__
package:android.auto_generated_rro_vendor__
package:android.autoinstalls.config.xiaomi.amelie
package:com.amazon.amazonvideo.livingroom
package:com.android.backupconfirm
package:com.android.bluetooth
package:com.android.bluetooth.auto_generated_rro_product__
package:com.android.bluetooth.auto_generated_rro_vendor__
package:com.android.captiveportallogin
package:com.android.certinstaller
package:com.android.companiondevicemanager
package:com.android.cts.ctsshim
package:com.android.cts.priv.ctsshim
package:com.android.deskclock
package:com.android.dreams.basic
package:com.android.dynsystem
package:com.android.externalstorage
package:com.android.htmlviewer
package:com.android.inputdevices
package:com.android.keychain
package:com.android.localtransport
package:com.android.location.fused
package:com.android.modulemetadata
package:com.android.networkstack.inprocess
package:com.android.networkstack.permissionconfig
package:com.android.pacprocessor
package:com.android.printspooler
package:com.android.providers.calendar
package:com.android.providers.contacts
package:com.android.providers.contacts.auto_generated_rro_product__
package:com.android.providers.downloads
package:com.android.providers.media
package:com.android.providers.settings
package:com.android.providers.settings.auto_generated_rro_product__
package:com.android.providers.settings.auto_generated_rro_vendor__
package:com.android.providers.tv
package:com.android.providers.userdictionary
package:com.android.proxyhandler
package:com.android.se
package:com.android.settings.intelligence
package:com.android.sharedstoragebackup
package:com.android.shell
package:com.android.statementservice
package:com.android.systemui
package:com.android.tv.settings
package:com.android.vending
package:com.android.vpndialogs
package:com.android.wallpaperbackup
package:com.apple.atve.androidtv.appletv
package:com.disney.disneyplus
package:com.duokan.factorytest
package:com.google.android.apps.mediashell
package:com.google.android.backdrop
package:com.google.android.boot.appsplashscreen
package:com.google.android.ext.services
package:com.google.android.ext.shared
package:com.google.android.feedback
package:com.google.android.gms
package:com.google.android.gsf
package:com.google.android.inputmethod.latin
package:com.google.android.katniss
package:com.google.android.leanbacklauncher
package:com.google.android.leanbacklauncher.recommendations
package:com.google.android.marvin.talkback
package:com.google.android.onetimeinitializer
package:com.google.android.packageinstaller
package:com.google.android.partnersetup
package:com.google.android.permissioncontroller
package:com.google.android.play.games
package:com.google.android.sss.authbridge
package:com.google.android.syncadapters.calendar
package:com.google.android.syncadapters.contacts
package:com.google.android.tts
package:com.google.android.tungsten.setupwraith
package:com.google.android.tv.bugreportsender
package:com.google.android.tv.frameworkpackagestubs
package:com.google.android.tv.remote.service
package:com.google.android.tvlauncher
package:com.google.android.tvrecommendations
package:com.google.android.videos
package:com.google.android.webview
package:com.google.android.youtube.tv
package:com.google.android.youtube.tvkids
package:com.google.android.youtube.tvmusic
package:com.hbo.asia.androidtv
package:com.mediatek.hotkey.dispatcher
package:com.mediatek.network
package:com.mediatek.tv.agent
package:com.mediatek.tv.factory
package:com.mediatek.tv.service
package:com.mediatek.tvinput
package:com.mediatek.wwtv.setupwizard
package:com.mediatek.wwtv.tvcenter
package:com.mediatek.wwtv.webview
package:com.mitv.dream
package:com.mitv.gallery
package:com.mitv.milinkservice
package:com.mitv.tvhome.atv
package:com.mitv.tvhome.michannel
package:com.mitv.tvhome.mitvplus
package:com.mitv.tvlock
package:com.mitv.videoplayer
package:com.miui.tv.analytics
package:com.mstar.android.tv.disclaimercustomization
package:com.netflix.ninja
package:com.spotify.tv.android
package:com.xiaomi.amazon.alexa
package:com.xiaomi.android.tvsetup.partnercustomizer
package:com.xiaomi.floatingframe
package:com.xiaomi.mimusic2
package:com.xiaomi.mitv.mediaexplorer
package:com.xiaomi.mitv.res
package:com.xiaomi.mitv.smartshare
package:com.xiaomi.mitv.tvmanager
package:com.xiaomi.mitv.updateservice
package:com.xiaomi.statistic
package:com.xiaomi.wfdsinkhelperservice
package:com.xiaomo.tv.milegal
package:com.xm.webcontent
package:fusion.android.tv.demo
package:mediatek.factorymenu.ui
package:mitv.service
package:sg.mediacorp.android
```

## Turn off tracking

```bash
for p in \
  com.miui.tv.analytics \
  com.xiaomi.mitv.updateservice \
  com.google.android.tvrecommendations \
  com.google.android.youtube.tv.recommendations \
  com.google.android.videos
do
  adb shell pm disable-user --user 0 "$p"
done
```

Apps are not uninstalled but only hidden.

## Remove cruft

```bash
for p in \
  com.xiaomi.statistic \
  com.mitv.tvhome.michannel \
  com.mitv.tvhome.mitvplus \
  com.xm.webcontent \
  com.xiaomi.amazon.alexa \
  com.google.android.leanbacklauncher \
  com.google.android.leanbacklauncher.recommendations \
  com.google.android.play.games \
  com.google.android.feedback \
  com.google.android.tv.bugreportsender \
  fusion.android.tv.demo
do
  adb shell pm disable-user --user 0 "$p"
done
```

## Add packages that might have been removed by accident

```bash
for p in \
  com.spotify.tv.android \
  com.google.android.youtube.tvmusic \
  com.hbo.asia.androidtv
do
  adb shell cmd package install-existing "$p"
  adb shell pm enable --user 0 "$p"
done
```

## Currently installed packages

```bash
>  adb shell pm list packages | sort
package:android
package:android.auto_generated_rro_product__
package:android.auto_generated_rro_vendor__
package:android.autoinstalls.config.xiaomi.amelie
package:com.amazon.amazonvideo.livingroom
package:com.android.backupconfirm
package:com.android.bluetooth
package:com.android.bluetooth.auto_generated_rro_product__
package:com.android.bluetooth.auto_generated_rro_vendor__
package:com.android.captiveportallogin
package:com.android.certinstaller
package:com.android.companiondevicemanager
package:com.android.cts.ctsshim
package:com.android.cts.priv.ctsshim
package:com.android.deskclock
package:com.android.dreams.basic
package:com.android.dynsystem
package:com.android.externalstorage
package:com.android.htmlviewer
package:com.android.inputdevices
package:com.android.keychain
package:com.android.localtransport
package:com.android.location.fused
package:com.android.modulemetadata
package:com.android.networkstack.inprocess
package:com.android.networkstack.permissionconfig
package:com.android.pacprocessor
package:com.android.printspooler
package:com.android.providers.calendar
package:com.android.providers.contacts
package:com.android.providers.contacts.auto_generated_rro_product__
package:com.android.providers.downloads
package:com.android.providers.media
package:com.android.providers.settings
package:com.android.providers.settings.auto_generated_rro_product__
package:com.android.providers.settings.auto_generated_rro_vendor__
package:com.android.providers.tv
package:com.android.providers.userdictionary
package:com.android.proxyhandler
package:com.android.se
package:com.android.settings.intelligence
package:com.android.sharedstoragebackup
package:com.android.shell
package:com.android.statementservice
package:com.android.systemui
package:com.android.tv.settings
package:com.android.vending
package:com.android.vpndialogs
package:com.android.wallpaperbackup
package:com.apple.atve.androidtv.appletv
package:com.disney.disneyplus
package:com.duokan.factorytest
package:com.google.android.apps.mediashell
package:com.google.android.backdrop
package:com.google.android.boot.appsplashscreen
package:com.google.android.ext.services
package:com.google.android.ext.shared
package:com.google.android.feedback
package:com.google.android.gms
package:com.google.android.gsf
package:com.google.android.inputmethod.latin
package:com.google.android.katniss
package:com.google.android.leanbacklauncher
package:com.google.android.leanbacklauncher.recommendations
package:com.google.android.marvin.talkback
package:com.google.android.onetimeinitializer
package:com.google.android.packageinstaller
package:com.google.android.partnersetup
package:com.google.android.permissioncontroller
package:com.google.android.play.games
package:com.google.android.sss.authbridge
package:com.google.android.syncadapters.calendar
package:com.google.android.syncadapters.contacts
package:com.google.android.tts
package:com.google.android.tungsten.setupwraith
package:com.google.android.tv.bugreportsender
package:com.google.android.tv.frameworkpackagestubs
package:com.google.android.tv.remote.service
package:com.google.android.tvlauncher
package:com.google.android.tvrecommendations
package:com.google.android.videos
package:com.google.android.webview
package:com.google.android.youtube.tv
package:com.google.android.youtube.tvkids
package:com.google.android.youtube.tvmusic
package:com.hbo.asia.androidtv
package:com.mediatek.hotkey.dispatcher
package:com.mediatek.network
package:com.mediatek.tv.agent
package:com.mediatek.tv.factory
package:com.mediatek.tv.service
package:com.mediatek.tvinput
package:com.mediatek.wwtv.setupwizard
package:com.mediatek.wwtv.tvcenter
package:com.mediatek.wwtv.webview
package:com.mitv.dream
package:com.mitv.gallery
package:com.mitv.milinkservice
package:com.mitv.tvhome.atv
package:com.mitv.tvhome.michannel
package:com.mitv.tvhome.mitvplus
package:com.mitv.tvlock
package:com.mitv.videoplayer
package:com.miui.tv.analytics
package:com.mstar.android.tv.disclaimercustomization
package:com.netflix.ninja
package:com.spotify.tv.android
package:com.xiaomi.amazon.alexa
package:com.xiaomi.android.tvsetup.partnercustomizer
package:com.xiaomi.floatingframe
package:com.xiaomi.mimusic2
package:com.xiaomi.mitv.mediaexplorer
package:com.xiaomi.mitv.res
package:com.xiaomi.mitv.smartshare
package:com.xiaomi.mitv.tvmanager
package:com.xiaomi.mitv.updateservice
package:com.xiaomi.statistic
package:com.xiaomi.wfdsinkhelperservice
package:com.xiaomo.tv.milegal
package:com.xm.webcontent
package:fusion.android.tv.demo
package:mediatek.factorymenu.ui
package:mitv.service
package:sg.mediacorp.android
```

## Adjust the UI for better responsiveness

- Set the window, transition and animator scales to off, which makes the interface feel faster.
- Limit background processes "at most 2 processes".

## Known issues

- **Xiaomi status light (solved):** after the debloat, the status light kept blinking white while the TV was off.
  A reboot (`adb reboot`) or a power cycle fixes it, and the TV then turns off properly. Reboot once after disabling packages.

## Using the scripts

The steps above as repeatable scripts. Each TV has its own folder under [`packages/`](packages/) with plain-text lists
of package names (one per line, `#` starts a comment). The scripts take a TV folder, or a single list file in one,
and always skip anything on that TV's `do-not-touch.txt`.

```bash
adb connect <tv-ip>:5555                                  # accept the prompt on the TV the first time
scripts/disable.sh -n packages/xiaomi-mitv-mooq1          # dry run: show what would happen
scripts/disable.sh packages/xiaomi-mitv-mooq1             # disable everything in disabled.txt
scripts/restore.sh packages/xiaomi-mitv-mooq1             # bring back everything in keep.txt
scripts/restore.sh packages/xiaomi-mitv-mooq1/disabled.txt  # undo the whole debloat
adb shell pm list packages -d                             # what's disabled now
adb shell pm list packages -e | sort                      # what's enabled now
```

Run either script with no arguments to see the TVs in the repo. With more than one ADB device connected,
set `ANDROID_SERIAL=<tv-ip>:<port>` before running a script.

| TV | Folder |
| --- | --- |
| Xiaomi Mi TV Q1 75" (MiTV-MOOQ1) | [`packages/xiaomi-mitv-mooq1`](packages/xiaomi-mitv-mooq1) |
| Prism+ 4K Google TV | [`packages/prismplus-4k`](packages/prismplus-4k), see [Prism+ 4K TV](#prism-4k-tv) |

| File in each folder | What's in it |
| --- | --- |
| `disabled.txt` | Packages disabled on that TV, grouped and commented |
| `keep.txt` | Apps to keep, or brought back after being disabled |
| `undecided.txt` | Candidates not disabled yet, each with what you lose |
| `do-not-touch.txt` | Packages and name patterns the scripts refuse to touch |

## Disable first, uninstall later

1. Disable with `pm disable-user --user 0 <package>` and live with it for a few days.
2. Once you're sure you don't miss an app, remove it for user 0: `scripts/disable.sh -u <list>`,
   which runs `pm uninstall -k --user 0 <package>`.

Neither frees storage, because the APKs live in the read-only system partition. Both free the same RAM.
Disabled apps are easier to keep track of, since `pm list packages -d` lists them.

## How to undo

- **One app:** `adb shell cmd package install-existing <package>` then `adb shell pm enable --user 0 <package>`.
  This works whether the app was disabled or uninstalled, and does no harm if it's already there.
- **A list:** `scripts/restore.sh <list>`.
- **Everything:** a factory reset brings back every preinstalled app.

## Risks

- Disabling the wrong system package can leave the TV without a home screen, remote buttons or HDMI inputs.
  Stick to the lists here, change one thing at a time, and reboot (`adb reboot`) to check the TV still behaves.
- If the home screen disappears, ADB usually still works over the network: restore the last package you disabled.
- Package names vary by region and firmware. Check yours with `adb shell pm list packages | sort` before running a list.
- ADB over the network stays open while Developer options has network/USB debugging on. Turn it off when you're done.

## Find the package behind an app

Open the app on the TV, then run:

```bash
adb shell dumpsys window | grep mCurrentFocus
```

It prints the package in the foreground. To find an app by name among installed and uninstalled packages:

```bash
adb shell pm list packages -u | grep -i <name>
```

## Sign out of Netflix (or reset any app)

Netflix on the Xiaomi offers no sign-out or uninstall. Instead of reinstalling it, wipe its data over ADB,
which should bring it back to a fresh state:

```bash
adb connect <tv-ip>:5555
adb -s <tv-ip>:5555 shell pm clear com.netflix.ninja
```

It prints `Success`. This deletes all of the app's local data, sign-in and settings included, so the app starts
at its sign-in screen again. The same command resets any other app by its package name, for example Disney+:

```bash
adb shell pm clear com.disney.disneyplus
```

Used in December 2026 on the Xiaomi for Netflix, and on the Prism+ for both Netflix and Disney+, signing in again with
different credentials afterwards. On the Prism+, connect to its Wireless debugging port instead of 5555
(see [Prism+ 4K TV](#prism-4k-tv)); the port changes, so check it on the TV first.

Netflix's [help page](https://help.netflix.com/en/node/40719) also gives a remote-only way, untested here:
with Netflix open, press Up, Up, Down, Down, Left, Right, Left, Right, Up, Up, Up, Up, then choose
Sign out, Start Over, Reset or Deactivate.

## Results

After disabling the 21 packages, `dumpsys meminfo` no longer lists the Xiaomi analytics, update service,
Google recommendations and movie store, or voice search's separate search process: roughly 230 MB that used to stay resident.

- `com.google.android.youtube.tv.recommendations` isn't a package of its own (it's a process inside YouTube),
  so disabling it in the loop above fails harmlessly.
- `hbbtv_content_shell` and `wpf_browser` are HbbTV, the interactive layer for broadcast TV. They're native processes,
  so ADB can't disable them. Turn HbbTV off in the TV's channel settings if you don't watch antenna or cable channels.
- PatchWall (`com.mitv.tvhome.atv`) didn't show up as running while still enabled, so it may only start when its home screen opens.

## Blocking tracking on the network

Disabling apps stops most of it, and a network-level block catches the rest. On a Firewalla (or Pi-hole, AdGuard Home, etc.),
block per device for the TV:

- Xiaomi's tracking and ad domains stopped appearing after the analytics and statistic packages were disabled. Keep the block anyway.
- `sessions.bugsnag.com` and `firebase-settings.crashlytics.com`: crash reporting, nothing breaks without them.
- `app-measurement.com`: Google Firebase analytics inside streaming apps.
- `sg.tv.global.mi.com`: frequent Xiaomi traffic, probably PatchWall fetching content. Watch whether it stops once PatchWall is off; block it if not.
- Leave Google's connectivity checks, `mtalk` and the Play APIs alone, or the system and push notifications break.

## TV settings worth changing

- **Privacy:** turn off Usage & diagnostics, and opt out of ad personalization under Ads.
- Turn off any Xiaomi "user experience program" or viewing-information option your menu has.
- **Channels:** turn off HbbTV if you don't use broadcast TV.

## Planned: a minimal launcher of our own

Not started. Parked until someone is home and can live with it for a week before trusting it.
The idea came from [cleanyourtv's PROMPT.md](https://github.com/Gathin23/cleanyourtv/blob/main/PROMPT.md),
which builds a small Apple TV-style launcher.

### Why

The stock launcher (`com.google.android.tvlauncher`) is the biggest process on the TV at about 149 MB,
shows only one row of favourites, and fills the rest with recommendations.

### Specs

- **Layout:** two rows of apps, close to the tvOS home screen. Optionally list every installed app below,
  so a new streaming app shows up without editing the launcher.
- **Light:** a fraction of the stock launcher's RAM. No recommendations, no network calls, no background services.
- **Settings tile:** opens the normal Android TV settings, which must stay reachable.
- **Just works:** nobody may be around to fix it, so it must survive reboots and never leave the TV without a Home screen.
- **Remote:** Netflix, Prime Video and Google Assistant buttons are handled by the system and work with any launcher.
  Home opens the default home app, so it would open this one. Back is handled by each app. Exit varies by brand and needs testing.

### Considerations

- On Google TV the stock launcher also handles some setup and input screens, and may still answer the
  app, Input and Settings buttons after it's disabled.
- Keep `com.google.android.tungsten.setupwraith` enabled. It can take over Home after the stock launcher is disabled,
  and disabling it can delete the Wi-Fi network saved during setup, which drops the TV off Wi-Fi and ADB.
- Other people report black Home screens and boot loops after swapping launchers. Make one change per reboot.
- Never open factory menu apps such as `mediatek.factorymenu.ui`, even to look. Use `dumpsys package <name>` to inspect one.
- Android 11+ needs a `<queries>` entry for `android.intent.category.LEANBACK_LAUNCHER`, or the app list comes up empty.
  Use an opaque theme, or the TV app can keep running under Home.
- **Safety net:** reach the TV over ADB from the NAS at home (through Tailscale), so the stock launcher can be
  turned back on remotely if the new one breaks.

### Plan

1. Write a small native Android TV app in a `launcher/` folder in this repo and build a debug APK.
2. Install it with `adb install <apk>` and set it as Home with `adb shell cmd package set-home-activity <component>`.
   Confirm with `adb shell dumpsys activity activities | grep mFocusedApp`, because some builds report success without changing anything.
3. Disable the stock launcher, never uninstall it: `adb shell pm disable-user --user 0 com.google.android.tvlauncher`.
4. Test for about a week: every remote button, HDMI inputs, settings, voice, casting, each streaming app, and a few cold reboots.
5. To undo at any point: `adb shell pm enable --user 0 com.google.android.tvlauncher`.

## Prism+ 4K TV

A second TV: "PrismPlus 4K TV" on Google TV, Android 14, with a MediaTek board. The `com.smartdevice.*` and
`com.tianci.*` packages suggest Skyworth software under the Prism+ badge. The lists are in
[`packages/prismplus-4k`](packages/prismplus-4k).

### Connecting

Network ADB on port 5555 was refused even with USB debugging on. This TV only offers Wireless debugging, which uses pairing:

1. Put the TV on Wi-Fi. Wireless debugging switches itself back off while the TV is on Ethernet,
   so the whole debloat was done over Wi-Fi.
2. In Developer options, turn on **Wireless debugging** and choose **Pair device with pairing code**.
3. Pair, using the pairing port and code the TV shows:

   ```bash
   adb pair <tv-ip>:<pairing-port>
   ```

4. Connect to the port under **IP address & port**. It's neither 5555 nor the pairing port:

   ```bash
   adb connect <tv-ip>:<port>
   export ANDROID_SERIAL=<tv-ip>:<port>   # if adb says "more than one device" (it lists the TV by IP and by mdns)
   ```

The port changes after a reboot or when the TV sleeps, and adb then says `device offline`. Pairing survives,
so reconnect to the new port. `adb tcpip 5555` gives a fixed port until the next reboot. `adb mdns services` finds the current port.

### What was disabled

- **Batch 1:** store demo, Google feedback and feedback consent, Play Games, Ginga (Brazilian broadcast extras),
  calendar sync, TalkBack, iQiyi, and a Russian keyboard that had no business being there.
- **Batch 2:** screen mirroring from phones (Miracast and iCast), Daily Manage and its shortcut, Skyworth recommendations,
  activation reporting, the e-manual, and MHEG (UK broadcast extras).

Chromecast stays (`mediashell` and `dialservice`), and so do the streaming apps in use: Apple TV, Disney+, HBO Max,
Netflix, Prime Video, YouTube and YouTube Music. A few tuner and Skyworth packages came disabled from the factory;
they're listed in [`factory-disabled.txt`](packages/prismplus-4k/factory-disabled.txt) and best left as they are.

Daily Key (`com.smartdevice.myapp`) was still enabled after the disable command, so it stays installed,
moved to the end of the app row. Uninstalling it for user 0 hasn't been tried.

### Prism+ specifics

- Keep `com.smartdevice.bleconnectservice` and `com.smartdevice.duplebluetooth`: they're most likely how the Bluetooth remote pairs.
- Never open `com.smartdevice.factory`, even to look.
- Netflix and Prime Video back the remote's dedicated buttons, so they're on the do-not-touch list.
- To find the package behind an app on this Android version, open it and run
  `adb shell dumpsys activity activities | grep topResumedActivity`. The package is the part before the `/`.
