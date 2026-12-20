<p align="center">
  <img src="Marks/Icon.png" width="112" height="112" alt="QuartzField">
</p>

<h1 align="center">QuartzField</h1>

<p align="center">
  <a href="README.md">English</a> · <a href="README.zh-CN.md">简体中文</a> · <a href="README.ja.md">日本語</a>
</p>

<p align="center"><strong><a href="https://github.com/LaokeQwQ/QuartzField/releases/download/v0.2.1/QuartzField-0.2.1-arm64.dmg">Download DMG · Apple Silicon</a></strong> · <a href="https://github.com/LaokeQwQ/QuartzField/releases/download/v0.2.1/QuartzField-0.2.1-arm64.dmg.sha256">SHA-256</a> · <a href="https://github.com/LaokeQwQ/QuartzField/releases/latest">Latest</a></p>

A native macOS launcher for the mainland China PC edition of **Arknights: Endfield**. Choose [Hypergryph][hg] or [Bilibili][bili]. Each has its own installation and Wine prefix.

**[Download for Apple Silicon][release]** · [Builds][ci] · [Maintenance][ops]

Requires macOS 26 or later and an Apple Silicon Mac. QuartzField uses SwiftUI and AppKit. The Windows game runs through [FineWine 3.5.1][fw] and FEX, with Vulkan translated to Metal by [MoltenVK][mvk]. CrossOver is not required.

**Upgrading from 0.1.x?** Download the DMG from [Releases][release] once. Older update clients only recognize ZIP files. Replacing the app preserves your game installations.

## First launch

1. Download the arm64 DMG and its matching SHA-256 file. Run the following command in the download folder, then open the DMG and drag QuartzField.app to Applications. Builds are ad hoc signed and have no Apple notarization.

   ```sh
   shasum -a 256 -c QuartzField-*.dmg.sha256
   ```

2. Pick a channel and click **Set up**. The runtime and launcher need about 345 MB of downloads. The game is separate. If you already installed the channel launcher, use **Downloads → Link Launcher.exe** and choose the executable at its root.
3. Install or update the game in the publisher’s launcher. To use Vulkan, leave the DirectX 11 compatibility box unchecked. Sign in there and use its Start button. Bilibili supports QR sign-in.
4. Open **Settings → Appearance → Language** to switch between English, Simplified Chinese and Japanese. This affects QuartzField only. Choose **Background → Still** to stop the loop. The launcher also stops playback while the game runs.

## Start, verify and recover

- **Start game** checks the runtime, launcher and game build before handing off to the publisher. Discovery searches a bounded set of folders in the selected Wine drive. For an external installation choose **Link Launcher.exe**. The window icon opens the official launcher separately.
- With macOS Accessibility and Screen Recording permission, QuartzField can recognize the Start button locally in the bottom-right of the verified launcher. Select **Settings → Appearance → Check permissions** to configure access. macOS may require another check or a restart after each grant. The app checks the button repeatedly, sends one click, and hides the launcher after the game process appears. A locked screen, unfamiliar layout, update or missing permission leaves control with the user. No desktop image is saved or transmitted. This optional integration still needs testing on an unlocked Mac.
- **Downloads → Repair game** checks the publisher's final package part and compares the listed files against the official ZIP directory by size and CRC32. Expect a one-time download of the last part and a full read of installed base files. Cancel at any time. If files differ, select **Show launcher** and use **游戏完整性检查** beside the Start button. Only the publisher writes or repairs game files. Updates downloaded inside the game may not appear in the base archive.
- If the game hangs with a GPU fault, quit the game and launcher and choose **Use stable settings**. This restores synchronous submission, four warm-up workers and no HUD. The separate cache reset moves the cache to Recovery for a cold rebuild. Use it only after both programs exit.
- Compact HUD displays system GPU load and resident game memory. Choose Metal HUD for frame times. ACE module observation and the Windows service state are separate indicators. Neither certifies kernel protection or account safety.

### Artifacts and slow exits

- For visual artifacts, quit both the game and publisher launcher. In Downloads, back up and reset the Vulkan cache. Expect a slower first load. Restore a matching backup if necessary. Switching shader math settings or changing the runtime or game build can also trigger a rebuild.
- For flicker along the top edge, try **Settings → Graphics → Full screen → Below camera housing**. Restart the channel. Switch back to borderless if sign-in opens behind the game. Native resolution disables automatic MetalFX scaling.
- Use the game menu for a normal exit. If the game stops responding, the home power button can end it after confirmation. Unsaved progress may be lost. After the game exits, the button can close the publisher launcher instead.
- When monitoring this channel, QuartzField waits at least five seconds after the game exits before attempting to close its leftover web helper. Disable this in Settings if needed. Automatic cleanup never terminates the game, sign-in application or entire Wine session.

## Performance

| Setting | Suggested use |
| --- | --- |
| Conservative rendering | Default. Synchronous submission and fast math off. Start here if you see artifacts. |
| Driver defaults | Synchronous submission and shader-controlled fast math. Compare with the default in the same scene. |
| Async submits | Experimental. Changes only queue submission relative to Driver defaults. Check input response and frame times. |
| Render scale | Start at 100%. Try 85% or 75% with MetalFX if GPU limited. Reduced scale may soften text. |
| Pipeline warm-up | Four workers by default. Set 0 to disable background replay. Only recorded pipelines can be replayed. New effects can still stall. |

Quit the game and channel launcher before testing a new profile. Let the first load finish, then repeat the same route for 60 seconds with Metal HUD enabled. Compare a second run at the same resolution and frame cap. Keep the original settings if there is no clear improvement. Cache contents stay on the Mac.

## Downloads and checks

- **Downloads → Get game files** checks the publisher’s catalog for a delta or full set. Confirm the size before starting. Up to six curl processes fetch parts from the original CDN. Each part is checked against the publisher’s size and MD5. Pause and fetch the catalog again to resume.
- Parts are staged separately in QuartzField’s Downloads. The publisher’s launcher handles installation, merging and repairs, and may download them again. Use the publisher’s download directly to avoid duplication.
- Connections are direct by default. HTTP and SOCKS5H proxy settings apply to QuartzField only. The official launcher and game keep their own network settings.
- QuartzField verifies an Ed25519-signed policy from Cloudflare or GitHub, seven runtime components and two launcher executables. Network outages can leave only the last verified or bundled policy available. Publisher checks may still need a connection. See [policy behavior and recovery][ops].
- Game checks cover the file list digest and four executable headers. Known builds can also have an Endfield.exe SHA-256 pin. Use the official integrity tool for a full scan. App updates use the GitHub asset digest and save a DMG for manual replacement.

## Compatibility and privacy

Bilibili 1.7.2 reached gameplay on an M1 Max in an earlier build. The Hypergryph launcher opened the Endfield page. In-game login on that channel and comparative performance of the new profiles remain unverified. Some scenes showed black rectangles, top-edge flicker or brief menu stalls. A swapchain log entry confirms initialization only.

QuartzField does not inject code, modify game files, read process memory or bypass login. **ACE operation and account safety cannot be guaranteed** in a third-party environment. No automatic telemetry, account data or shader caches are sent to the project. Servers still receive normal request metadata. Keep local logs, signed URLs and the contents of [the data folder](#local-data) private.

### Local data

Under `~/Library/Application Support/QuartzField`, `Prefixes/official` and `Prefixes/bilibili` hold each installation. `Runtimes` and `Policies` are shared. Public builds fetch artwork from the publisher and fall back to a Metal landscape if unavailable. No game assets, Wine runtime or account files ship in the public archive.

## Build

```sh
swift test
node --test edge/test.mjs
./scripts/package.sh 0.2.1
```

The signed policy is verified during packaging. Tags starting with v trigger GitHub Actions to build and publish a release. See [maintenance][ops] for signing and deployment.

Independent project. Game titles, artwork and trademarks belong to their owners. Thanks to [FineWine][fw], [MoltenVK][mvk], [HG-Link][links] and [Hi3Helper][helper].

[release]: https://github.com/LaokeQwQ/QuartzField/releases
[ci]: https://github.com/LaokeQwQ/QuartzField/actions/workflows/release.yml
[hg]: https://endfield.hypergryph.com/
[bili]: https://www.biligame.com/detail/?id=108422
[fw]: https://github.com/stoicswe/FineWine/releases/tag/3.5.1
[mvk]: https://github.com/KhronosGroup/MoltenVK/blob/v1.4.2/Docs/MoltenVK_Configuration_Parameters.md
[ops]: docs/maintenance.md
[links]: https://github.com/ERSTT/HG-Link
[helper]: https://github.com/misaka10843/Hi3Helper.Plugin.Hypergryph
