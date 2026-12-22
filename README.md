# nix-packages

个人软件包 flake，仅导出 `x86_64-linux`。包定义从 `nix-config` 迁出，服务、桌面偏好及设备资源继续由系统配置管理。

| 输出 | 初始版本 | 定制内容 |
| --- | --- | --- |
| `brave-origin-beta` | `1.99.48` | 官方 deb 重新打包，ELF 修正、启动包装、桌面入口 |
| `paseo-desktop` | `0.13.1` | 官方 deb 重新打包、动态链接修正、XDG 协议处理 |
| `workbuddy` | `5.11.8.45417984` | 腾讯官方 x86_64 deb，Electron、内置 Node / Python、桌面入口和协议处理 |
| `sable-next` | `26.11.4` | 复用上游 `sable-desktop` 源码构建，沿用上游桌面入口与 Matrix 链接处理 |
| `oxideterm` | `2.2.6` | 官方 deb 重新打包，CLI / GUI、WebKit 运行环境 |
| `godwit` | `1.36.0` | 官方 amd64 deb，GTK4 / WebKitGTK 6.0、SQLite 原生库和桌面入口 |
| `mydouyin` | `0.3.22` | 官方 amd64 deb，GTK3 / WebKitGTK、GStreamer 视频与音频播放、系统托盘和桌面入口 |
| `shotori` | `0.19.1` | 官方 Linux x86_64 发布包，修正动态链接，安装桌面入口和图标 |
| `fluxdown` | `0.6.8` | 官方 x86_64 deb 重新打包，保留桌面入口、后台服务与浏览器桥接程序 |
| `doona-web` | `0.1.0-rc.6` | pnpm 源码构建的静态 Web UI，由 Honk 的原生 API 提供 |
| `honk-core` | `0.1.0-beta.6` | Rust 源码构建，内置 eBPF，提供原生 API、Clash API 和 `honk-tool` |
| `neiro` | `0.2.0` / `2c48e7e` | Rust 源码构建，PipeWire / WirePlumber / ffmpeg 包装 |
| `gamescope-patched` | 跟随 nixpkgs | `-fno-fast-math` 和 Gamescope 退出修复补丁 |
| `nautilus-with-extensions` | 跟随 nixpkgs | GStreamer good/bad，以及 nautilus-python、open-any-terminal、code-nautilus、Flickernaut、GVfs、Sushi |
| `wechat-jailed` | 跟随 nixpkgs `wechat` | 原生 Wayland、jail.nix 沙箱、独立数据目录、Documents 只读、网页门户 |
| `qq-jailed` | 跟随 nixpkgs `qq` | 同上 |
| `baidupcs-rust` | `2.4.0` | BaiduPCS-Rust 官方 Linux x86_64 发布包，直接运行本机 Web 服务 |
| `wps-office` | 跟随 nixpkgs `wpsoffice-cn` | 独立 Windows 字体、Fcitx、裸 Alt 过滤、退出时清理云服务子进程 |
| `bottles` | 跟随 nixpkgs | 移除警告弹窗、OpenLDAP 测试修正，包含 WineBridge、运行库、DXVK、VKD3D、NVAPI、LatencyFleX、Caffe/Soda 和 Proton GE |
| `pilinara` | `2.6.2` | 参考 [AUR pilinara-bin](https://aur.archlinux.org/packages/pilinara-bin) 的官方 Linux 发布包布局、依赖和桌面入口，修正 ELF 与 Flutter 动态库路径 |

Nautilus 输出是 `nautilus-env` 组合环境。使用它时，将
`NAUTILUS_4_EXTENSION_DIR` 设置为 `${package}/lib/nautilus/extensions-4`；终端选择等 dconf 设置由消费端配置。
Neiro 不包含厂商调音 XML、用户状态或服务定义。

`packages/` 中每个软件目录以 `package.nix` 为入口，由 nixpkgs 的 `packagesFromDirectoryRecursive` 自动发现，同时导出到 `packages.x86_64-linux` 和 `overlays.default`。新增包只需新增目录；共享沙箱和更新器工具放在 `lib/`。

## 构建与检查

```sh
nix flake show
nix build '.#brave-origin-beta'
nix build '.#gamescope-patched'
nix build '.#nautilus-with-extensions'
nix build '.#wechat-jailed' '.#qq-jailed'
nix build '.#baidupcs-rust'
nix build '.#sable-next'
nix build '.#godwit'
nix build '.#mydouyin'
nix build '.#shotori'
nix build '.#fluxdown'
nix build '.#doona-web' '.#honk-core'
nix build '.#wps-office' '.#bottles' '.#pilinara'
nix fmt -- --check .
./scripts/test-update-neiro.sh
./scripts/test-update-all.sh
./scripts/test-package-updates.sh
./scripts/test-select-builds.sh
nix flake check --print-build-logs
nix run '.#checks.x86_64-linux.jailed-desktop-policy'
```

`nix flake check` 会构建所有软件包和沙箱检查工具，Neiro 保留上游测试。沙箱检查需在构建沙箱外运行上面的 `nix run`，会启动临时的 headless Weston 和测试 D-Bus，不访问真实应用数据或打开浏览器。首次使用 Git flake 前，需将文件加入 Git：

```sh
git add .
```

## 在系统配置中使用

本地开发期间：

```nix
inputs.nix-packages.url = "path:/home/zh/Documents/nix-packages";
```

发布后改为 `github:<owner>/<repo>`，并执行 `nix flake update nix-packages`。
不要给这个 input 添加 `inputs.nixpkgs.follows`；直接消费已锁定的包输出，才能与本仓库 CI 使用相同的依赖和构建哈希：

```nix
{inputs, pkgs, ...}: {
  environment.systemPackages = [
    inputs.nix-packages.packages.${pkgs.stdenv.hostPlatform.system}.brave-origin-beta
  ];
}
```

也导出 `overlays.default`，供需要使用自己的 nixpkgs 或覆盖依赖的配置使用。overlay 导出相同的包名，其中 `bottles` 为包含组件的定制版本；消费端需允许微信和 QQ 的 unfree 许可，使用不同依赖时需要重新构建。
Paseo 使用官方 deb，不再携带 AppImage 中的 GTK2 兼容库。

`workbuddy` 根据 [workbuddy-linux 项目](https://github.com/ziyue67/workbuddy-linux)提供的接口信息，从腾讯官方 CDN 获取 x86_64 deb，修正 Electron、内置 Node / Python 和原生模块的动态链接，保留桌面图标与 `workbuddy://` 协议处理。可通过 `nix run '.#workbuddy'` 或桌面入口启动，Wayland 下支持 `NIXOS_OZONE_WL=1`。WorkBuddy 为腾讯专有软件，消费端需允许 unfree 许可。

`sable-next` 使用 [Sable 官方桌面 flake](https://docs.sable.moe/installation/#nix)，可用 `nix run '.#sable-next'` 启动，安装后的命令为 `sable`。

运行 `baidupcs-rust` 后，在 `http://127.0.0.1:18888` 打开 Web 界面；配置、登录数据和默认下载目录保存在 `$XDG_DATA_HOME/baidupcs-rust`（默认 `~/.local/share/baidupcs-rust`）。它不使用 jail.nix 沙箱。

`godwit` 使用官方发布的 amd64 deb，保留随包附带的 SQLite 原生库和桌面资源，补齐 GTK4 / WebKitGTK 6.0 运行环境；可通过 `nix run '.#godwit'` 启动，也可运行 `godwit --headless` 或 `godwit mcp`。Nix 管理版本更新，上游在只读安装目录中自动禁用自更新。Secret Service 和桌面门户由系统配置提供。

`mydouyin` 使用 [MyDouyin 官方发布](https://github.com/margbug01/MyDouyin/releases/latest)的 amd64 deb，可通过 `nix run '.#mydouyin'` 或桌面入口启动。包含 GTK3、WebKitGTK 4.1、GStreamer 插件和系统托盘依赖；硬件解码还需系统提供对应 GPU 驱动。上游 Linux 桌面支持仍为实验性。Nix 管理版本更新，应用在只读安装目录中自动禁用自更新；离线听书所需的 Piper 与语音模型由用户另行配置。

在支持 `wlr-screencopy` 的 Wayland 会话（如 niri 或 Hyprland）中，运行 `nix run '.#shotori'` 开始截图，或运行 `nix run '.#shotori' -- tray` 启动托盘。保存对话框使用会话提供的 `xdg-desktop-portal`。OCR 模型首次使用时下载，识别在本地运行。

Honk 的透明代理需要 Linux 6.12+ 和 root 权限。包内附带 `honk-core.service`，可通过 `systemd.packages` 引入，由系统配置提供 `/etc/honk/config.dae`、运行目录和资源路径。将配置中的 `experimental.native_api.ui` 设为 `doona-web` 的 Nix store 路径，即可由 Honk 提供该 Web UI。

本地修改包定义后，在 `nix-config` 中执行 `nix flake update nix-packages`，刷新本地 input 的锁定快照。

## 微信、QQ 沙箱

两个包通过 [~alexdavid/jail.nix](https://git.sr.ht/~alexdavid/jail.nix) 包装，适用于 Wayland 会话：

- `~/Documents` 只读，沙箱内的 `Documents/jail` 为空且只读，避免各应用读取彼此的私有数据；其余宿主用户目录不挂载，包括 Downloads、SSH 密钥和浏览器配置。应用内也不能通过文件选择门户读取其他位置。
- 每个应用的可写 HOME 独立保存在 `~/Documents/jail/<包名>/`，首次启动时自动创建，登录状态、缓存和接收文件保存在这里。应用通过自己的 HOME 读写这些数据；共享 Documents 不能作为下载目标。旧的 `~/.local/share/jail.nix/home/<包名>/` 不自动迁移或删除。
- 允许网络、GPU、PulseAudio / PipeWire 音频播放和麦克风录音、`/dev/video*` 摄像头设备、Wayland 及剪贴板；旧 X11 客户端使用沙箱内部独立的 xwayland-satellite。
- 微信使用 nixpkgs 的 deb 打包和原生 Wayland 输入支持，由上游启动脚本选择 Wayland 和 text-input-v3；沙箱不设置微信的旧式输入法变量和 `QT_QPA_PLATFORM`。
- QQ 按 Flathub 的包级配置，仅转发宿主已设置的 `QT_IM_MODULE`、`GTK_IM_MODULE` 和 `XMODIFIERS`，不强制指定输入法，并使用 nixpkgs 已提供的 Wayland IME 和 text-input-v3 参数。
- D-Bus 允许通知、托盘、Fcitx5，以及桌面门户的 `OpenURI`、`Settings.Read/ReadOne/ReadAll` 和 `SettingChanged`。应用可读取系统深浅色模式并接收切换通知；应用内需选择跟随系统。微信另允许注册 `org.kde.*`，适配其 Qt 旧式托盘服务名，与 Flathub 微信的权限一致。`xdg-open` 和 `$BROWSER` 只接受 HTTP(S)，通过宿主门户使用系统默认浏览器；禁止调用 `OpenFile`、文件选择器及任意宿主服务。
- 安装后的命令 `wechat-jailed`、`qq-jailed`，以及兼容命令 `wechat`、`qq` 和桌面入口均经过沙箱。

网络、音频和剪贴板属于主动授予的权限；这两个客户端仍可上传 Documents 中的内容。旧 Flatpak 的安装和用户数据不会自动删除或迁移。
微信和 QQ 随 `nix flake update nixpkgs` 更新。微信使用腾讯官方带对象版本号的下载地址，版本和 SHA-256 继续跟随 nixpkgs，避免归档站返回旧版安装包。

## 更新版本

```sh
# 更新全部 flake inputs：
nix flake update
# 更新所有导出 updateScript 的应用和组件：
./scripts/update-all.sh
# 或仅更新一个应用：
nix run '.#neiro.updateScript'
nix flake check --print-build-logs
```

自带更新器的软件包通过 `passthru.updateScript` 导出更新器，可在仓库内执行 `nix run '.#<包名>.updateScript'`。运行环境由 Nix 提供，工作目录自动切到 Git 仓库根目录。`update-all.sh` 自动发现这些更新器，逐个执行并汇总失败。原有 `scripts/update-*.sh` 仍可直接调用，GitHub API 请求支持 `GITHUB_TOKEN`。
Paseo、OxideTerm、Godwit 和 FluxDown 通过 GitHub Release API 跟踪最新稳定版并更新下载哈希。Godwit 的 deb 来自官方 `dl.godwit.email` 下载站。这些更新器和 Doona、Honk 的更新器都直接调用仓库锁定的 nixpkgs 提供的 `nix-update`。从 1.17.0 起，上游使用 `nix flake prefetch` 将源树复制到 Nix store，兼容 Nix 2.35。Shotori 同时检查最新稳定版的发布附件哈希，同版本重新上传附件时也会刷新；优先使用 GitHub SHA-256，缺失时下载计算。
MyDouyin 通过 GitHub Release API 跟踪最新桌面稳定版的 amd64 deb，跳过移动端发布、草稿和预发布；同版本附件重新上传时也会刷新哈希。优先使用 GitHub SHA-256，缺失时下载计算，查询或下载失败时保留原包定义。可用 `nix run '.#mydouyin.updateScript'` 单独更新，也会自动参与每日更新。

WorkBuddy 通过腾讯 `workbuddy-linux-x64-deb` 更新接口跟踪版本与下载地址，每次从 CDN 下载实测 SHA-256，同版本重传也会刷新哈希。查询、元数据校验或下载失败时保留原包定义。可用 `nix run '.#workbuddy.updateScript'` 单独更新，也会自动参与每日更新。
Sable Next 通过上游 Forgejo 发布 API 跟踪最新稳定版。定时更新会同步修改 `flake.nix` 的版本标签和 `flake.lock`，通过 CI 检查后一起提交。可用 `nix run '.#sable-next.updateScript'` 单独更新。
Doona 和 Honk 跟踪 GitHub 上的版本化发布，包含 RC 和 beta。更新同时刷新源码和依赖哈希，包括 Doona 的 pnpm 依赖以及 Honk 主程序与 eBPF 子包各自的 Cargo 依赖。
Brave Origin 保留按指定 beta deb 筛选发布的脚本；Neiro 跟踪默认分支提交，并在源码、Cargo 哈希和构建测试通过后替换包定义。
WPS、Bottles 主程序、Gamescope、Nautilus、微信和 QQ 随 nixpkgs 更新。
Bottles 的更新器另外跟踪 WineBridge 最新发布，以及 Bottles 组件索引中的稳定版运行库、DXVK、VKD3D、NVAPI、LatencyFleX、Caffe 和 Soda；全部成功后才写回包定义。所有组件和带自定义显示名的 Proton GE 均放入 `bottles` 的输出闭包，CI 构建和上传会一并处理。消费端可通过 `bottles.winebridge`、`bottles.runtimeComponent`、`bottles.caffeRunner` 等 passthru 获取组件，用户数据目录和 Proton 链接由系统配置管理。
Pilinara 跟踪 GitHub 最新稳定版，按实际发布资产查找 Linux amd64 tar.gz，分别记录发布标签和下载 URL，适配标签 `2.6.2` 与文件名 `2.2.0+6232` 不一致的情况。优先使用 GitHub SHA-256，缺失时下载计算；下载或解析失败时保留原包定义。打包时移除 Linux 不使用的 Android JNI 库 `libdartjni.so`，避免引入 headless Java 运行库。该包使用官方二进制，不包含 AUR 源码版单独添加的 Dart 补丁。
`rime-wanxiang` 将万象的小鹤双拼辅助码方案及简体中文 LTS 语法模型放在 `share/rime-data`。上游的 `default.yaml` 以 `wanxiang_suggested_default.yaml` 提供，便于 Rime 用户通过 `default.custom.yaml` 引入；个人补丁和部署由消费端管理。更新器跟踪稳定版方案，并独立检查 `LTS` 发布下同名模型的哈希。
WPS 的字体与输入法可通过 `wps-office.override { windowsFontsPackage = ...; qtImModule = "fcitx"; }` 调整；默认字体来自锁定的 chinese-fonts-overlay。
Gamescope 的补丁可能在后续 nixpkgs 中失效或已被上游合并，届时需调整补丁后再更新。

## GitHub Actions 与 Attic

参考[自动化 NUR](https://blog.starryreverie.cc/posts/2026/automate-nur/)，`.github/workflows/packages.yml` 分为求值、构建和提交更新三个阶段，仅运行于 `x86_64-linux` 的 `ubuntu-latest` runner。长期公开缓存使用 [Attic](https://cache.455500.xyz/)，缓存名为 `nix-packages`。

构建阶段继续启用 [Magic Nix Cache](https://github.com/DeterminateSystems/magic-nix-cache-action)，无需额外密钥。接入 Attic 后，求值阶段仅查询公开缓存，避免包仅命中 CI 内部缓存就跳过发布；构建阶段仍可从 Magic Nix Cache 下载后上传到 Attic。尚未配置 Attic 时，保持原求值缓存行为。

求值阶段检查格式、脚本回归和 flake，并通过锁定 nixpkgs 提供的 `nix-eval-jobs --check-cache-status` 并行求值。`scripts/select-builds.sh` 为公开缓存缺失的每个包生成一个 matrix job；已由更新脚本在本地构建的包也进入构建阶段，以便上传。缓存被清理或上次构建失败后，即使 Git 内容没有变化也会重试；全部命中时跳过构建。每个 job 独立完成，单包失败不取消其他包。matrix 最多同时运行两个 jobs，单个 Attic 客户端默认两路上传，默认总上传并发最多为四路；构建和 runner 准备仍可并行。

沙箱检查工具仍按 derivation 变化运行权限测试：push 对比推送前的提交，PR 对比与目标分支的共同祖先，定时更新对比更新前的 HEAD，手动不更新时对比上一个提交。缺少基线或基线无法求值时运行权限测试。测试验证 Documents 只读、其他用户目录不可见、私有数据持久化、网页打开、桌面通知、摄像头设备挂载、音频 socket 连接、主题读取与切换通知、托盘注册及回调，以及 D-Bus 文件选择器隔离；使用模拟设备、临时 headless Wayland 和 D-Bus，Ubuntu runner 为 bubblewrap 开放用户命名空间。

每天 UTC 03:17（北京时间 11:17）更新 flake inputs，并运行发现的应用更新器，包括 Rime 万象、Doona、Honk、Shotori 和 Bottles 组件。手动运行可勾选 `update`。求值阶段将更新后的源码打包，构建和提交阶段使用同一份快照。所有检查和构建通过后，由独立 job 提交版本更新。仅此 job 拥有仓库写权限。公开仓库适用 GitHub Actions 免费额度。

发布后，在 GitHub 仓库的 **Settings → Secrets and variables → Actions** 设置：

| 类型 | 名称 | 内容 |
| --- | --- | --- |
| Secret | `ATTIC_TOKEN` | Dokploy attic 容器内 `/var/lib/atticd/credentials/github-actions.token` 的完整内容 |
| Variable | `ATTIC_PUBLIC_KEY` | `https://cache.455500.xyz/nix-packages/attic-cache-info` 中的完整 `public_key` |
| Variable（可选） | `ATTIC_PUSH_JOBS` | 每个客户端同时上传路径数，默认 `2`（总并发最多四路）；设为 `1` 可退回总并发最多两路 |

先保存 Secret，再保存 Variable。`ATTIC_PUBLIC_KEY` 非空即切换到 Attic；API 地址 `https://cache.455500.xyz/` 和缓存名已固定在工作流中。只有默认分支上的成功包上传，PR 只读且不接收写令牌。启用后缺少 token 或上传失败会使对应 job 失败。

上传由 `scripts/push-attic.sh` 将一个包的所有 outputs 作为参数传给一次 `attic push --jobs 2`，统一规划和去重依赖闭包，跳过已缓存路径及官方签名依赖。先显示目标缓存和 output 路径，随后每 30 秒报告命令仍在运行及已耗时，并保留每个路径的成功/失败日志；结束时显示总耗时。定时提示表示命令仍在执行，不能据此判断字节传输进度或服务端处理进度。

Attic 本就把一个 store path 内的文件打包成一个 NAR 请求，再 tar/scp 无法直接替代缓存 API；并发上传可重叠不同路径的网络等待，但不会拆分单个大 NAR。配套 [Dokploy Compose](https://github.com/Invisibox/Dokploy-services/tree/main/attic) 使用平均 1 MiB 分块，减少 HDD 上的文件和数据库操作。

2026-11-10 更换节点后的[硬件报告](https://nodequality.com/r/kmw0xjsBYJ2AMXnxB75TFAl2feGsv29j)显示：单核 E5-2660 v2、约 1.4 GB 内存，1 MiB 顺序写入 Q1 约 203 MB/s，但 4 KiB 随机写入 Q1 仅约 249 IOPS。更换后 Actions 已有上传成功，Brave 批次约 37 秒，单个大路径日志约 15 MiB/s；不同批次不能直接作速度对比。默认四路是为小路径重叠等待，不代表能达到顺序写盘速度或保证比两路更快。保留两个 matrix jobs，观察实际上传耗时及 VPS 的 CPU、内存和 I/O；若耗时恶化、出现 OOM 或上传错误，将 `ATTIC_PUSH_JOBS` 设为 `1` 并从最新默认分支启动新运行。

首次迁移先保留原 `CACHIX_CACHE_NAME` / `CACHIX_AUTH_TOKEN`，在 **Actions → Packages → Run workflow** 选择默认分支，勾选 `cache_backfill`、不勾选 `update`。它会包含当前全部包的所有 output，读取旧 Cachix 以复用已有结果，再通过上述批量上传脚本发布到 Attic；官方签名依赖由 Attic 默认过滤，沙箱测试工具不上传。缺失的包在 runner 上构建，无需在 VPS 上搬运 Nix store。该操作覆盖当前版本，需要保留的历史版本需另行迁移。应用上传逻辑修改后应从最新默认分支启动新工作流，重跑旧 run 仍使用旧配置和源码快照。

普通运行启用 Attic 后不再读取或写入 Cachix；尚未设置 `ATTIC_PUBLIC_KEY` 时沿用原 Cachix 流程。回填、实际下载及备份恢复验证完成后可删除旧 Cachix 变量与 Secret。完整部署和轮换步骤见 [Dokploy-services/attic](https://github.com/Invisibox/Dokploy-services/tree/main/attic)。服务器默认生成的 CI token 有效期为 365 天；到期前递增 Dokploy 的 `ATTIC_CI_TOKEN_REVISION`、重新部署并更新 GitHub Secret。

同时允许仓库 Actions 写入内容，以便定时任务提交已验证的版本更新。若主分支启用了禁止直接推送的保护规则，需允许该工作流更新，或改为手动合并更新。

NixOS 消费端保留官方缓存，并添加：

```nix
nix.settings = {
  extra-substituters = [ "https://cache.455500.xyz/nix-packages" ];
  extra-trusted-public-keys = [ "nix-packages:替换为实际公钥" ];
};
```

公钥可用 `curl -fsS https://cache.455500.xyz/nix-packages/attic-cache-info | jq -r .public_key` 取得。普通消费端不需要 token；仓库不保存私钥或令牌。`cachix/install-nix-action` 仅负责安装 Nix，与选择哪个二进制缓存无关。
