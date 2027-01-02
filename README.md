<div align="center">
  <img src="assets/app-icon.png" width="112" alt="烟理校园应用图标">

  # 烟理校园

  **烟台理工学院校园信息客户端 · 一套 Flutter 代码覆盖五端**

  课表 / 校历 / 成绩 / 学业规划 / 空调电费 / 个人信息

  [![Build](https://github.com/Dremous/yanli-campus-app/actions/workflows/build.yml/badge.svg?branch=main)](https://github.com/Dremous/yanli-campus-app/actions/workflows/build.yml)
  [![Release](https://img.shields.io/badge/release-v1.6.0-2ea44f)](https://github.com/Dremous/yanli-campus-app/releases/tag/v1.6.0)
  ![Version](https://img.shields.io/badge/version-1.6.1%2B21-blue)
  ![Flutter](https://img.shields.io/badge/Flutter-3.50%2B-02569B?logo=flutter&logoColor=white)
  ![Platforms](https://img.shields.io/badge/platform-Windows%20%7C%20Android%20%7C%20iOS%20%7C%20macOS%20%7C%20Linux-lightgrey)

  <sub>非官方学生工具，仅用于查询本人数据。</sub>
</div>

## 目录

- [界面预览](#界面预览)
- [为什么没有后端](#为什么没有后端)
- [功能一览](#功能一览)
- [下载与安装](#下载与安装)
- [本地运行](#本地运行)
- [测试与构建](#测试与构建)
- [打包五端](#打包五端)
- [目录结构](#目录结构)
- [应用图标](#应用图标)
- [安全与限制](#安全与限制)
- [相关文档](#相关文档)

## 界面预览

<table>
  <tr>
    <td width="50%" align="center">
      <img src="docs/screenshots/schedule-desktop.png" alt="桌面端周课表">
      <br><sub>桌面端 · 七列周课表</sub>
    </td>
    <td width="50%" align="center">
      <img src="docs/screenshots/schedule-phone.png" alt="手机端周课表">
      <br><sub>移动端 · 课表与底部导航</sub>
    </td>
  </tr>
  <tr>
    <td align="center">
      <img src="docs/screenshots/grades-mobile.png" alt="成绩查询页">
      <br><sub>成绩查询 · 学期筛选与课程卡片</sub>
    </td>
    <td align="center">
      <img src="docs/screenshots/calendar-phone.png" alt="校历页">
      <br><sub>校历 · 教学周与假期标记</sub>
    </td>
  </tr>
  <tr>
    <td align="center">
      <img src="docs/screenshots/login-phone.png" alt="登录页">
      <br><sub>登录 · 直连教务系统</sub>
    </td>
    <td align="center">
      <img src="docs/screenshots/settings-phone.png" alt="设置页">
      <br><sub>我的 · 设置与更新检查</sub>
    </td>
  </tr>
</table>

## 为什么没有后端

原生应用直连教务系统，不需要额外代理服务器：

```
┌──────────────┐  HTTPS + Cookie   ┌───────────────────────────┐
│  烟理校园客户端 │ ◀──────────────▶ │ jwxt.yitsd.edu.cn         │
│  本地加密存储  │                  │ 正方 V-9.0 教学管理信息服务平台 │
└──────────────┘                  └───────────────────────────┘
        │
        └─ 登录密码在本地用教务系统公钥 RSA PKCS#1 v1.5 加密后提交
```

- 登录密码在应用内用教务系统公钥加密后提交，不经过任何第三方服务器；
- 会话 Cookie、学号、姓名等敏感信息保存在系统安全存储或加密缓存中；
- 不需要购买域名、备案或部署后端。

## 功能一览

### 教务数据

- **登录**：直连教务系统登录，自动读取姓名与学号。
- **课表**：七列周课表，支持周次切换、学期切换、今日高亮、课程详情与下拉刷新；学期下拉只显示第 1 / 第 2 学期且不显示未来学期，周次上限随校历扩展到最多 30 周。
- **课表接口兼容**：适配正方 V-9.0 JSON 课表接口，同时保留旧版 `kbtable` 页面解析；学期下拉与课程加载支持按日期过滤。
- **校历**：独立学期选择，优先读取教务系统校历；学生菜单未开放时按教务处公开校历与开学日期生成教学周历，法定假期按具体日期单元格橙色标记，寒暑假所在行保留备注。
- **成绩查询**：读取全部学期成绩，按学期筛选，展示已获学分、参考绩点与加权均分；未通过、重修、补考、缺考、学位课均有标识，点击课程可查看成绩详情。
- **成绩接口修复**：补齐正方成绩查询参数，异常时自动回退参数重试；登录失效时自动返回登录页并保留本地缓存。

### 学习规划

- **学业规划**：毕业所需总学分自动读取教务「学生学业情况」中的培养方案，也支持手动覆盖；展示学分完成度、待修学分与未通过课程 / 学位课预警。
- **目标测算**：输入目标绩点或目标均分，反推剩余课程需要达到的平均水平。

### 校园生活

- **空调电费**：第五个主标签，绑定项目与宿舍后可查询电表余额、今日用电、表号与空调回路；支持多表、水表识别。充值时复制官方缴费链接并在微信内完成（学校当前仅配置微信支付）。
- **个人信息**：在「我的」进入，查看学籍字段（学院、专业、班级、年级、性别、入学时间、学籍状态）、学业概览（学分、绩点、均分、通过课程）、课程与校历统计，以及账号与缓存状态。

### 体验与安全

- **自动登录**：登录会话、学号与姓名加密保存在系统安全存储中，下次打开直接进入；退出登录或清除本地数据会删除会话。
- **加密缓存**：课表、校历、成绩使用 AES-256-GCM 加密缓存在本机，启动应用与切换标签不自动请求教务系统，只有点击刷新或切换学期时才重新拉取。
- **会话保持**：自动识别教务会话失效并返回登录页；服务端轮换的 Cookie 会写回安全存储。
- **应用内更新**：启动时查询 jsDelivr 版本清单（失败回退 GitHub Release API），发现新版本可直接跳转对应平台安装包；「我的」页也可手动检查更新。
- **演示模式**：没有账号时可加载内置 10 门课、20 周校历与 12 条演示成绩，离线也能查看完整界面。
- **多端适配**：深浅色主题跟随系统，手机底部导航与桌面侧栏自适应。

## 下载与安装

当前最新正式版本为 [v1.6.0 Release](https://github.com/Dremous/yanli-campus-app/releases/tag/v1.6.0)，包含 Android / Windows / macOS / iOS 四端安装包与 `SHA256SUMS.txt`（Linux 构建在 v1.6.0 发布后才加入工作流，未随该 Release 发布）。

- **Android**：Release 中的 APK 仅含 `arm64-v8a`，支持 Android 7.0+：

  ```bash
  adb install -r yanli-campus-1.6.0-android.apk
  ```

  该包使用 Android debug 证书签名，适合自行安装测试；正式签名发布前按 [`docs/07-四端打包与发布.md`](docs/07-四端打包与发布.md) 配置 `android/key.properties` 后重新构建。

- **Linux**：除通用 `linux-x64.zip` 外，还提供 `.deb`、`.rpm` 与 Arch Linux 的 `.pkg.tar.zst`，可从 GitHub Actions 的 `linux-release`、`linux-packages` 产物下载。
- **其他平台**：Windows 安装包 / 压缩包、macOS 与 iOS 安装包见 Release 资产或 Actions 构建产物。

## 本地运行

环境要求：Flutter 3.50+。

```bash
flutter pub get
flutter run -d windows     # 或 macos / linux / 安卓设备 / iOS 模拟器
```

没有账号时，在登录页点击「没有账号？先看看演示」即可进入演示模式。

## 测试与构建

测试与五端构建统一在 GitHub Actions 的 `Build Desktop & Mobile` 工作流执行，本机不跑测试和构建：

1. `test` job 执行 `flutter analyze` 与 `flutter test`，运行 `test/` 目录下的全部测试；
2. 测试全部通过后，并行构建 Android / Windows / macOS / iOS / Linux 五端；
3. 测试日志以 `flutter-test-results` 产物上传，各端安装包从 Actions 产物下载；
4. 推送 `v*` 标签后，`release` job 自动汇总五端产物并创建 GitHub Release；手动触发 workflow 只产出构建产物，不发布 Release。

测试覆盖课表表头 / rowspan / 合并列、V-9.0 JSON 课表、单双周、学期下拉与按日期过滤、校历表格与图片、404 维护页防护、开学日期推断、成绩查询参数与回退、成绩 JSON / 缺考 / 重修 / 定性成绩 / 最佳成绩统计、成绩页筛选与展示、学分进度与目标绩点反推、RSA 密文长度、周次计算、登录页冒烟、会话 Cookie 与本地缓存往返、会话失效识别、Cookie 轮换回调、明文迁移与加密缓存防篡改、个人信息页学籍 / 学业概览、版本比较与 Release 解析、更新弹窗下载跳转、设置页更新入口，以及电费模型 / 接口协议 / 页面与宽窄屏布局。

另有一份本地模拟教务系统联调脚本（仅用于调试接口，不作为发版测试）：

```bash
node tool/mock_jwxt.js &
dart run tool/integration_check.dart http://127.0.0.1:3200
```

会验证错误密码拒绝、Cookie 会话、302 跳转、RSA 解密、课表 5 门课与校历 20 周。

## 打包五端

完整步骤、签名配置与常见报错见 [`docs/07-四端打包与发布.md`](docs/07-四端打包与发布.md)。

```bash
flutter build windows --release
flutter build apk --release
flutter build ipa --release          # macOS 上执行，需 Xcode 签名
flutter build macos --release
flutter build linux --release        # Ubuntu 需 clang cmake ninja-build libgtk-3-dev libsecret-1-dev
```

Linux 的 `.deb` / `.rpm` / `.pkg.tar.zst` 由 nFPM 生成：

```bash
VERSION=1.6.1 RELEASE=21 ARCH=amd64 nfpm package -f packaging/linux/nfpm.yaml -p deb -t build/packages
VERSION=1.6.1 RELEASE=21 ARCH=amd64 nfpm package -f packaging/linux/nfpm.yaml -p rpm -t build/packages
VERSION=1.6.1 RELEASE=21 ARCH=amd64 nfpm package -f packaging/linux/nfpm.yaml -p archlinux -t build/packages
```

安装后可从应用菜单启动「烟理校园」，或执行 `yanli-campus`；程序安装在 `/opt/yanli-campus`。

## 目录结构

```
lib/
├── main.dart / app.dart        # 入口与主题
├── auth_gate.dart              # 启动时恢复本地会话
├── app_session.dart            # 登录会话
├── core/                       # 主题、周次计算、加密缓存与身份
│   ├── cache_store.dart        # AES-256-GCM 加密业务缓存
│   ├── local_cipher.dart       # 本地加密与主密钥读取
│   ├── update_service.dart     # jsDelivr / GitHub Release 更新检查
│   └── profile_store.dart      # 安全存储学号、姓名、开学日期
├── jwxt/                       # 直连教务系统
│   ├── client.dart             # Cookie、重定向、登录、会话失效识别
│   ├── session_store.dart      # 加密保存会话 Cookie
│   ├── rsa.dart                # PKCS#1 v1.5 加密
│   ├── parsers.dart            # 课表、校历、成绩解析
│   └── service.dart            # 课表、校历、成绩编排
├── models/                     # 数据模型与演示数据
├── electricity/                # 云控水电接口、模型与房间令牌存储
├── pages/                      # 登录、课表、校历、成绩、电费、个人信息、我的
└── widgets/                    # 课程详情弹层、更新提示等组件
```

## 应用图标

图标不是图片素材，也不是模型生成：由 [`tool/make_icon.py`](tool/make_icon.py) 用 Pillow + NumPy 纯代码绘制（渐变底、白色圆角卡片、校园主楼剪影的山墙 / 立柱 / 台阶，以及珊瑚色朝阳），输出 `assets/app-icon.png`，再由 `flutter_launcher_icons` 派生 Windows `.ico`、macOS `.icns`、Android mipmap 与 iOS `AppIcon`：

```bash
python3 tool/make_icon.py
dart run flutter_launcher_icons
```

## 安全与限制

- 密码不落盘、不写日志；登录会话 Cookie、学号与姓名加密保存在系统安全存储中，退出登录或清除数据即删除。
- 课表、校历、成绩以 AES-256-GCM 加密缓存在本机，主密钥只保存在系统安全存储；启动和切换标签不请求教务系统，只有点击刷新或切换课表学期时才重新拉取。
- 登录接口由客户端直接请求，失败次数受学校策略限制，请勿反复试错。
- 学校若开启验证码，当前版本不支持，需要补充验证码流程。
- 课表模板改版时，可参考 `tool/mock_jwxt.js` 抓取页面后调整 `parsers.dart`。
- 附件型校历只显示文件名，需在已登录的浏览器中下载。
- 请仅查询本人数据，不要改造成代查或批量抓取工具。

## 相关文档

- [`docs/07-四端打包与发布.md`](docs/07-四端打包与发布.md) —— 五端打包、签名与发布流程
- [`docs/08-V9接口修复记录.md`](docs/08-V9接口修复记录.md) —— 正方 V-9.0 接口适配记录
- [`docs/09-成绩查询接入记录.md`](docs/09-成绩查询接入记录.md) —— 成绩查询接口接入与解析
- [`docs/17-1.5.0空调电费.md`](docs/17-1.5.0空调电费.md) —— 空调电费查询与充值说明
- [`docs/18-学业规划总学分.md`](docs/18-学业规划总学分.md) —— 学业规划与培养方案总学分
- 更多版本更新与修复记录见 [`docs/`](docs/) 目录。

---

<div align="center">
  <sub>烟理校园 · 非官方校园信息工具 · 仅用于查询本人数据</sub>
</div>