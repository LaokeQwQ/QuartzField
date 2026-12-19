# QuartzField

面向 Apple Silicon 和 macOS 26 及以上系统的非官方《明日方舟：终末地》国服 PC 启动器。支持鹰角官服和哔哩哔哩服，两个渠道分别保存安装目录和运行环境。

**[下载预发布版](https://github.com/LaokeQwQ/QuartzField/releases)** · [自动构建](https://github.com/LaokeQwQ/QuartzField/actions) · [鹰角官网](https://endfield.hypergryph.com/) · [B 服官网](https://www.biligame.com/detail/?id=108422)

## 开始使用

1. 下载 arm64 ZIP 和同名的 .sha256 文件，在下载目录执行 `shasum -a 256 -c QuartzField-*.zip.sha256`。解压并打开 QuartzField.app。预发布包仅做本地签名，未做 Apple 公证。
2. 选择渠道，点「一键准备」。首次准备从 [FineWine 3.5.1](https://github.com/stoicswe/FineWine/releases/tag/3.5.1) 和鹰角获取运行时与渠道启动器。若已有相应渠道安装，可在「资源」页关联根目录的 Launcher.exe。请勿选中版本子目录内的同名文件。
3. 在官方窗口安装或更新游戏，再点「开始游戏」，保持 DirectX 11 未勾选。B 服可使用官方扫码登录。遇到校验或账号问题时请走官方渠道处理。
4. QuartzField 会根据本次游戏的 Player.log 识别渲染路径。创建交换链只能证明渲染初始化进度，不能证明画面、帧率或反作弊状态。

## 适配范围

- 启动器使用 SwiftUI、AppKit、AVFoundation 和 Metal。游戏运行 Windows 版，使用 ARM64 FineWine、FEX 和 MoltenVK 将 Vulkan 映射到 Metal。无需 CrossOver。没有原生 macOS 版的游戏可执行文件。
- B 服 1.7.2 已在 M1 Max 上通过官方入口进入实机场景。官服已验证清单、启动器安装、摘要及《终末地》页面选择，游戏登录与场景尚未验证。
- 保留游戏生成的缓存。后台管线重放只覆盖客户端加载的已记录管线。初次进入场景仍可能编译。默认关闭 FineWine 编译浮层。启动器默认循环播放动态背景，可在「设置 → 启动器外观 → 背景」中选择「静态」。游戏运行、窗口隐藏或系统开启减弱动态效果时暂停播放。
- 默认同桌面无边框显示以减少登录框被全屏空间遮挡。高 DPI 感知与 Retina 显示已启用。选用 85% 或 75% 渲染比例可降低像素负担，但可能影响 Wine 窗口和文字清晰度。改动后需完全退出对应渠道再启动。
- 已知问题包括个别游戏场景局部黑块、顶部闪线、首次打开卡片的短暂停顿。保守数学与同步提交属于排查选项，没有保证修复。未测定稳定帧率或输入延迟。
- 标志固定为六角 Q。原生窗口使用系统三键与可选系统字体。对兼容布局的渠道窗口，独立面板根据位置显示标志或版本信息，不修改官方程序。未知尺寸自动隐藏。官方窗口和 B 服登录页沿用各自的控件。
- 这是第三方兼容环境，无法保证账号安全或验证 ACE 内部状态。QuartzField 不读取或写入游戏进程内存，不替换游戏 DLL，不修改游戏文件，不提供绕过反作弊、验证或登录的功能。运行前请自行判断是否接受第三方运行时及其兼容性风险。

## 下载、校验和隐私

Cloudflare Worker 提供两个渠道的公开版本、总字节数和分卷数，以及本仓库的 GitHub 发布清单。缓存时间为 10 分钟，游戏或程序文件仍从原站获取。原站链接由客户端直接向鹰角请求。分卷使用 1–6 个独立 curl 进程，支持暂停、续传与重试。默认不使用应用层代理，可选 HTTP 或 SOCKS5H。该开关不影响其他程序、系统 VPN 或官方启动器。

「获取游戏分卷」优先选择官方增量。检查下载大小后再确认。文件仅下载至 QuartzField 的 Downloads，不自动写入游戏目录。官方安装器可能不复用预下载分卷，若想避免重复下载，请直接在渠道窗口安装。安装、合并、游戏内部更新和完整性修复由官方客户端执行。

运行时和已收录的渠道包固定 SHA-256。启动前比对 Launcher.exe、Games.exe 的 SHA-256，结合官方摘要核验游戏文件列表并检查四个核心文件的 PE 文件头。分卷使用官方提供的大小和 MD5 校验传输完整性。上述检测不能代替全量文件校验。遇到版本变更、来源不一致或校验失败不会自动覆盖旧目录。

「资源」页可检查 QuartzField 新版并从本仓库下载 ZIP，使用 GitHub 发布摘要校验后保存在 Downloads/QuartzField。兼容的旧渠道启动器可升级到已收录的 1.7.4，升级前备份入口，只适用于 QuartzField 管理的默认目录。官方换版后需等独立校验值更新。若已有目录或版本不匹配，请通过官方程序解决，避免自动覆盖安装。

数据在 `~/Library/Application Support/QuartzField`。官服使用 `Prefixes/official`，B 服使用 `Prefixes/bilibili`。请勿公开日志、账号文件、缓存、下载链接或整个前缀。公开安装包不含游戏、官方启动器、第三方运行时或官方宣传素材。背景从官方 CDN 获取，失败时使用本地 Metal 场景。

## 构建

```sh
swift test
node --test edge/test.mjs
./scripts/package.sh 0.1.0-beta.3
```

main 分支、PR 和手动触发执行测试及打包。推送 v 开头的版本标签后，Actions 校验同一份 ZIP 并发布预发布版。Worker 位于 edge，运行 `npx wrangler deploy` 前需配置自己的账号和服务地址。

QuartzField 与鹰角网络、哔哩哔哩、Apple、CodeWeavers 及 FineWine 无隶属关系。第三方名称、图标及素材归各自权利人所有。感谢 [FineWine](https://github.com/stoicswe/FineWine)、[MoltenVK](https://github.com/KhronosGroup/MoltenVK)、[HG-Link](https://github.com/ERSTT/HG-Link) 和 [Hi3Helper](https://github.com/misaka10843/Hi3Helper.Plugin.Hypergryph) 的兼容性工作及公开接口资料。
