# 烟理校园

烟台理工学院（`jwxt.yitsd.edu.cn`，正方 V-9.0）校园信息客户端。当前提供课表、校历、成绩、空调电费与个人信息；一套 Flutter 代码覆盖 **Windows / Android / iOS / macOS / Linux**。

> 非官方学生工具，仅用于查询本人数据。

![桌面端课表](docs/screenshots/schedule-desktop.png)

## 为什么没有后端

原生应用直连教务系统，不需要额外代理服务：

```
应用 ──HTTPS + Cookie──▶ jwxt.yitsd.edu.cn
      └─ 本地 RSA PKCS#1 v1.5 加密密码
```

- 登录密码在应用内用教务系统公钥加密后提交，不经过任何第三方服务器；
- 会话 Cookie 只存在内存，退出即失效；
- 不需要买域名、不需要备案、不需要部署后端。

## 功能

- 登录教务系统，自动读取姓名、学号；
- 七列周课表：周次切换、学期切换、今日高亮、课程详情、下拉刷新；学期下拉只显示第 1 / 第 2 学期且不显示未来学期，周次上限随校历扩展到最多 30 周；
- 适配正方 V-9.0 的 JSON 课表接口，同时保留旧版 `kbtable` 页面解析；
- 校历：独立学期选择，优先读取教务系统校历；学生菜单未开放时，按教务处公开校历与开学日期生成教学周历，法定假期按具体日期单元格橙色标记，寒暑假所在行保留备注；
- 成绩查询：读取全部学期成绩，按学期筛选，展示已获学分、参考绩点与加权均分；未通过、重修、补考、缺考、学位课均有标识，点击可看课程成绩详情；
- 学业规划：毕业所需总学分自动取教务「学生学业情况」里的培养方案（可手动覆盖），查看学分完成度、待修学分、未通过课程/学位课预警；目标绩点或目标均分计算器反推剩余课程需要达到的平均水平；
- 空调电费：第五个主标签，绑定项目和宿舍后查询电表余额、今日用电、表号与空调回路；支持多表、水表识别；充值时复制官方缴费链接并在微信内完成（学校当前只配置微信支付）；
- 自动登录：登录会话、学号与姓名加密保存在系统安全存储中，下次打开直接进入；退出登录或清除本地数据会删除会话；
- 加密缓存：课表、校历、成绩使用 AES-256-GCM 加密缓存在本机，打开应用不再自动请求；只有点击刷新或切换学期时才重新拉取；
- 个人信息：在「我的」进入，查看学籍字段（学院、专业、班级、年级、性别、入学时间、学籍状态）、学业概览（学分、绩点、均分、通过课程）、课程与校历统计、账号与缓存状态；
- 应用内更新：启动时自动查询 jsDelivr 上的版本清单（失败回退 GitHub Release API），发现新版本可跳转对应平台安装包；「我的」页也可手动检查更新；
- 内置演示模式，不联网也能看完整界面；

![成绩页：学期筛选与课程成绩卡片](docs/screenshots/grades-mobile.png)
- 深浅色主题，手机底部导航 / 桌面侧栏自适应。

## 应用图标

图标不是图片素材，也不是模型生成：由 [`tool/make_icon.py`](tool/make_icon.py) 用 Pillow + NumPy 纯代码绘制（渐变底、白色圆角卡片、校园主楼剪影的山墙/立柱/台阶，以及珊瑚色朝阳），输出 `assets/app-icon.png`，再由 `flutter_launcher_icons` 派生 Windows `.ico`、macOS `.icns`、Android mipmap 和 iOS `AppIcon`。

```bash
python3 tool/make_icon.py
dart run flutter_launcher_icons
```

## 目录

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
│   ├── client.dart             # Cookie、重定向、登录
│   ├── session_store.dart      # 加密保存会话 Cookie
│   ├── rsa.dart                # PKCS#1 v1.5 加密
│   ├── parsers.dart            # 课表、校历、成绩解析
│   └── service.dart            # 课表、校历、成绩编排
├── models/                     # 数据模型与演示数据
├── electricity/                # 云控水电接口、模型与房间令牌存储
├── pages/                      # 登录、课表、校历、成绩、电费、个人信息、我的
└── widgets/                    # 课程详情弹层、更新提示、更新提示
```

## 安卓安装包

1.6.0 由 GitHub Actions 在 Ubuntu 上构建可直接安装的 APK（仅 arm64-v8a，Android 7.0+）：

```bash
adb install -r dist/烟理校园-1.6.0-安卓.apk
```

该包使用 Android debug 证书签名，适合自己安装测试；上架应用商店前，按 `docs/07` 配置 `android/key.properties` 后重新构建正式签名包。

1.6.0 的四端安装包可直接从 [v1.6.0 Release](https://github.com/Dremous/yanli-campus-app/releases/tag/v1.6.0) 下载，附 `SHA256SUMS.txt`；Linux 的 zip / deb / rpm / pkg.tar.zst 从 Actions 的 `linux-release`、`linux-packages` 产物下载。

## 本地运行

要求 Flutter 3.50+：

```bash
flutter pub get
flutter run -d windows     # 或 macos / linux / 安卓设备 / iOS 模拟器
```

没有账号时，在登录页点「没有账号？先看看演示」，直接加载内置的 10 门课、20 周校历与 12 条演示成绩。

## 测试与构建

测试和五端构建统一在 GitHub Actions 的 `Build Desktop & Mobile` 工作流执行，本机日常不再跑测试和构建：

1. `test` job 运行 `flutter analyze` 和 `flutter test`，共 62 项；
2. 测试全部通过后才进入 Android / Windows / macOS / iOS / Linux 五端构建；
3. 测试日志作为 `flutter-test-results` 产物上传，构建产物从 Actions 下载；
4. 推送 `v*` 标签后，`release` job 自动汇总五端产物并发布 GitHub Release。

62 项覆盖：课表表头/rowspan/合并列、V-9.0 JSON 课表、单双周、学期下拉与按日期过滤、校历表格与图片、404 维护页防护、开学日期推断、成绩 JSON/缺考/重修/定性成绩/最佳成绩统计、成绩页筛选、学分进度与目标绩点反推、RSA 密文长度、周次计算、登录页冒烟、会话 Cookie 与本地缓存往返、明文迁移与加密缓存防篡改、个人信息页学籍/学业概览、版本比较与 Release 解析、更新弹窗下载跳转、设置页更新入口、电费模型/接口协议/页面与宽窄屏布局。

另有一份本地模拟教务系统联调脚本（仅用于调试接口，不作为发版测试）：

```bash
node tool/mock_jwxt.js &
dart run tool/integration_check.dart http://127.0.0.1:3200
```

会验证：错误密码拒绝、Cookie 会话、302 跳转、RSA 解密、课表 5 门课、校历 20 周。

## 打包五端

完整步骤、签名和常见报错见 [`docs/07-四端打包与发布.md`](docs/07-四端打包与发布.md)。

```bash
flutter build windows --release
flutter build apk --release
flutter build ipa --release          # macOS 上，需 Xcode 签名
flutter build macos --release
flutter build linux --release        # Ubuntu 需 clang cmake ninja-build libgtk-3-dev libsecret-1-dev
```

仓库自带 `.github/workflows/build.yml`。推送 `v*` 标签后，Actions 会编译五端并自动创建同名 GitHub Release；手动触发只产出五端构建产物，不发布 Release。

Linux 除通用 `linux-x64.zip` 外，还会用 nFPM 生成 `.deb`、`.rpm` 和 Arch Linux 的 `.pkg.tar.zst`：

```bash
VERSION=1.6.0 RELEASE=20 ARCH=amd64 nfpm package -f packaging/linux/nfpm.yaml -p deb -t build/packages
VERSION=1.6.0 RELEASE=20 ARCH=amd64 nfpm package -f packaging/linux/nfpm.yaml -p rpm -t build/packages
VERSION=1.6.0 RELEASE=20 ARCH=amd64 nfpm package -f packaging/linux/nfpm.yaml -p archlinux -t build/packages
```

安装后从应用菜单启动「烟理校园」，或执行 `yanli-campus`；程序装在 `/opt/yanli-campus`。

## 安全与限制

- 密码不落盘、不写日志；登录会话 Cookie、学号与姓名加密保存在系统安全存储中，退出登录或清除数据即删除。
- 课表、校历、成绩以 AES-256-GCM 加密缓存在本机，主密钥只保存在系统安全存储；启动和切换标签不请求教务系统，只有点击刷新或切换课表学期才重新拉取。
- 登录接口在本机直连，失败次数受学校策略限制，别反复试错。
- 学校若开启验证码，当前版本不支持，需要补验证码流程。
- 课表模板改版时，用 `tool/mock_jwxt.js` 的思路抓页面后调整 `parsers.dart`。
- 附件型校历只显示文件名，需在已登录浏览器中下载。
- 请仅查询本人数据，不要改造成代查或批量抓取工具。
