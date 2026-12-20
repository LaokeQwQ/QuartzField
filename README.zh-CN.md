<p align="center">
  <img src="Marks/Icon.png" width="112" height="112" alt="QuartzField">
</p>

<h1 align="center">QuartzField</h1>

<p align="center">
  <a href="README.md">English</a> · <a href="README.zh-CN.md">简体中文</a> · <a href="README.ja.md">日本語</a>
</p>

<p align="center"><strong><a href="https://github.com/LaokeQwQ/QuartzField/releases/download/v0.2.1/QuartzField-0.2.1-arm64.dmg">下载 DMG · Apple Silicon</a></strong> · <a href="https://github.com/LaokeQwQ/QuartzField/releases/download/v0.2.1/QuartzField-0.2.1-arm64.dmg.sha256">SHA-256</a> · <a href="https://github.com/LaokeQwQ/QuartzField/releases/latest">Latest</a></p>

为《明日方舟：终末地》国服 PC 版打造的非官方 macOS 启动器。可选[鹰角官服][hg]或[哔哩哔哩服][bili]，两个渠道分别保存游戏和运行环境。

**[下载 Apple Silicon 版][release]** · [自动构建][ci] · [维护文档][ops]

需要 Apple Silicon Mac 和 macOS 26 或更高版本。QuartzField 使用 SwiftUI 和 AppKit 开发，Windows 游戏由 [FineWine 3.5.1][fw] 和 FEX 运行，Vulkan 通过 [MoltenVK][mvk] 转到 Metal。无需安装 CrossOver。

**从 0.1.x 升级**时请先到[发布页][release]手动下载一次 DMG。旧版更新器只识别 ZIP。替换应用会保留游戏安装目录。

## 首次使用

1. 下载 arm64 DMG 及对应的校验文件，在下载目录执行下方命令。校验通过后打开 DMG，将 QuartzField.app 拖入「应用程序」。安装包使用本地签名，未经 Apple 公证。

   ```sh
   shasum -a 256 -c QuartzField-*.dmg.sha256
   ```

2. 首次打开为英文，在 **Settings → Appearance → Language** 中选择「简体中文」。切换只影响 QuartzField。默认循环播放动态背景，可在「设置 → 启动器外观 → 背景」改为「静态」。游戏运行时自动停播。
3. 选择渠道，点「一键准备」。运行时和渠道启动器下载量约 345 MB，游戏本体另计。已有安装可通过「资源 → 关联 `Launcher.exe`」选择渠道根目录的入口文件。
4. 在官方启动器中安装或更新游戏。如需 Vulkan，保持 DirectX 11 兼容选项关闭。用官方窗口登录并点击「开始游戏」，B 服可扫码登录。

## 启动与修复

- 「开始游戏」先校验运行时、启动器和游戏版本。自动查找范围限当前渠道的 Wine 盘。外置安装请用「关联 Launcher.exe」。首页窗口图标可单独打开官方启动器。
- 自动启动需要 macOS「辅助功能」和「屏幕录制」权限，可在「设置 → 启动器外观 → 检查权限」中按需授权。每项授权后可能需要再次检查或重启应用。QuartzField 在本机识别已验证启动器右下角的「开始游戏」，重复确认后只点击一次，检测到游戏进程才收起启动器。锁屏、权限不足、页面不匹配或需要更新时由用户继续。画面不保存、不上传。该功能仍需在解锁状态下验证。
- 「资源 → 修复游戏」下载并核验官方完整包的最后一个分卷，从 ZIP 目录逐项比对基础文件的大小和 CRC32，支持取消。发现差异后，通过「显示官方启动器」进入开始按钮旁的「游戏完整性检查」。游戏文件的修复仍由官方程序执行。基础包不一定覆盖游戏内热更新内容。
- 若卡在加载界面并提示 GPU 地址错误，请完全退出游戏和启动器后点「使用稳定配置」，恢复同步提交、4 个预热线程并关闭 HUD。独立的缓存重建会将旧缓存移入 Recovery。
- 精简 HUD 显示整机 GPU 占用和游戏驻留内存，帧时间请看 Metal HUD。ACE 模块加载和服务状态分开显示，两者均不能证明内核保护或账号安全。

### 花线与退出卡住

- 出现花线时，先退出游戏和渠道启动器，在「资源」中选择「备份并重建 Vulkan 缓存」。首次重新编译会慢一些。可通过「恢复上次缓存」还原同一系统、驱动和游戏版本的备份。缓存重建不会改动游戏安装文件。
- 仅在屏幕上沿闪烁时，可尝试「设置 → 图形与性能 → 全屏模式 → 避开刘海」。完全退出渠道后生效。若登录窗口被遮挡，请切回同桌面无边框。100% 渲染比例默认关闭 MetalFX 自动缩放。
- 正常退出请优先使用游戏菜单。若游戏窗口卡住，可在 QuartzField 首页点电源按钮，确认后结束游戏。未保存的进度可能丢失。游戏退出后，这个按钮可以关闭渠道启动器。
- QuartzField 运行并监测当前渠道时，游戏退出 5 秒后若仍有同一网页辅助进程，会尝试单独清理。可在设置中关闭。程序不会自动结束游戏、登录器或整个 Wine 环境。

## 图形与性能

| 选项 | 使用建议 |
| --- | --- |
| 保守渲染模式 | 默认。同步提交，关闭快速数学。出现局部黑块时优先测试。 |
| 驱动默认 | 同步提交，由着色器控制快速数学。适合在同一场景做对照。 |
| 异步提交 | 实验选项。相对「驱动默认」仅改变队列提交方式，留意输入延迟和帧时间。 |
| 渲染比例 | 默认 100%。GPU 满载时可尝试 85% 或 75% 配合 MetalFX，文字可能变软。 |
| 管线预热线程 | 默认 4，设为 0 可关闭后台重放。只能重放已有管线，新特效首次出现时仍可能卡顿。 |

先退出游戏和渠道启动器，再测试新配置。首次加载结束后，打开 Metal HUD，在相同分辨率、帧率上限和游戏场景下沿固定路线跑 60 秒。第二次再看帧时间尖峰和操作响应。没有明确收益时保留原配置。缓存仅留在本机。

## 下载与校验

- 「资源 → 获取游戏分卷」从官方清单选择增量包或完整包，确认大小后再下载。最多 6 个 curl 进程从原站取回文件，逐卷比对官方大小和 MD5。暂停后重新获取清单即可续传。
- 分卷单独保存在 QuartzField 的 `Downloads` 目录。官方程序负责安装、合并和修复，可能重复下载。如不想重复下载，可直接在官方窗口安装游戏。
- 默认直连，支持 HTTP 和 SOCKS5H 代理。设置只影响 QuartzField，不改变系统、游戏或渠道窗口的网络设置。
- 启动前校验由 Cloudflare 或 GitHub 获取的 Ed25519 签名清单、7 个运行时组件和 2 个渠道启动器文件。网络故障时可使用本地已验签清单，游戏版本检查仍需连接官方服务。详见[维护文档][ops]。
- 游戏校验覆盖列表摘要与 4 个程序文件头。已收录的特定版本还会比对 `Endfield.exe` 的 SHA-256。完整性修复请使用官方工具。QuartzField 更新包按 GitHub 资产摘要校验，下载后打开磁盘映像，拖入应用程序文件夹替换。

## 实测与隐私

此前已在 M1 Max 上通过 B 服 1.7.2 进入实际游戏场景。官服已验证启动器可以打开《终末地》页面，尚未验证官服登录和实机场景。新配置没有完成帧率对比。局部黑块、顶部闪线和打开卡片时的短暂停顿仍需复测。日志中的交换链记录只表示初始化进度。

QuartzField 不注入游戏进程，不读写进程内存，不改游戏文件，不绕过登录验证。**无法确认 ACE 内部状态，也无法保证账号零风险。** 项目不自动上报遥测、账号信息或着色器缓存，服务端仍能看到常规网络请求信息。请勿公开本地日志、临时下载链接及运行环境。

数据位于 `~/Library/Application Support/QuartzField`。`Prefixes/official` 和 `Prefixes/bilibili` 分别保存官服和 B 服，`Runtimes` 与 `Policies` 由两者共用。公开包不含游戏素材、运行时或账号文件。背景从官方源获取，加载失败时显示内置 Metal 山景。

## 构建

```sh
swift test
node --test edge/test.mjs
./scripts/package.sh 0.2.1
```

打包脚本会验证清单签名。推送以 v 开头的版本标签后，GitHub Actions 自动构建并创建发布版。签名和部署步骤见[维护文档][ops]。

本项目独立开发。游戏名称、素材与商标归各自权利人所有。感谢 [FineWine][fw]、[MoltenVK][mvk]、[HG-Link][links] 和 [Hi3Helper][helper]。

[release]: https://github.com/LaokeQwQ/QuartzField/releases
[ci]: https://github.com/LaokeQwQ/QuartzField/actions/workflows/release.yml
[hg]: https://endfield.hypergryph.com/
[bili]: https://www.biligame.com/detail/?id=108422
[fw]: https://github.com/stoicswe/FineWine/releases/tag/3.5.1
[mvk]: https://github.com/KhronosGroup/MoltenVK/blob/v1.4.2/Docs/MoltenVK_Configuration_Parameters.md
[ops]: docs/maintenance.md
[links]: https://github.com/ERSTT/HG-Link
[helper]: https://github.com/misaka10843/Hi3Helper.Plugin.Hypergryph
