# 烟理校园 · Kotlin + Jetpack Compose

这是「烟理校园」Android 客户端的原生重写分支，使用 **Kotlin + Jetpack Compose**，布局与交互对齐现有 Flutter 版本。

## 分支说明

- 分支：`android-compose`
- 根目录为纯 Android Gradle 工程，不再包含 Flutter 代码。
- 包名保持 `com.yanli.campus`，版本 `1.6.0 (20)`，可与现有 Android 版覆盖安装（签名一致时）。

## 已迁移功能

- 登录：教务系统统一身份认证、RSA 加密密码、会话 Cookie 持久化、自动登录、演示模式。
- 课表：学期切换、周次切换、7 天 × 节次网格、课程色块、教室与教师信息。
- 校历：教务校历页解析（表格 / 图片），未开放时按开学日期生成 20 周教学周历。
- 成绩：成绩查询、按学期筛选、学分加权绩点、通过学分统计。
- 学业规划：读取教务「学业情况」页的培养方案总学分，展示已修学分、缺口与完成进度。
- 电费：宿舍项目 / 房间搜索、令牌绑定、空调电费与宿舍水电表计、余额与今日用量、官方缴费入口。
- 我的：学籍信息、主题切换、开学日期、缓存清理、更新检查、退出登录。
- 宽屏（≥ 900dp）使用左侧导航栏，窄屏使用底部导航栏，与 Flutter 版规则一致。

## 本地构建

需要 JDK 17、Android SDK 36：

```bash
./gradlew :app:assembleDebug
```

产物：`app/build/outputs/apk/debug/app-debug.apk`

## CI

推送到 `android-compose` 分支会触发 `.github/workflows/build.yml`，在 GitHub Actions 构建 debug 与 unsigned release APK，并上传构建产物。

## 已知限制

- 电费绑定依赖学校云控平台的房间 `remark` 令牌。若学校侧令牌过期或房间未开户，页面会提示「绑定已失效」，此时需要重新绑定或先在官方缴费页确认房间状态。
- 校历页是否开放取决于教务账号权限；无权限时使用按开学日期生成的教学周历。
- Release APK 未签名，正式分发仍需沿用现有签名配置。
