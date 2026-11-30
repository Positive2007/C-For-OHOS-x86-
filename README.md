# 小熊猫 C++ 开鸿版（C for OHOS x86）

[![Version](https://img.shields.io/badge/version-v1.2.0-blue.svg)](https://github.com/Positive2007/C-For-OHOS-x86-/releases)
[![Platform](https://img.shields.io/badge/platform-KaihongOS%20x86%206.1-orange.svg)](https://www.kaihongos.cn/)
[![API](https://img.shields.io/badge/API-23%2B-green.svg)](https://gitee.com/openharmony)
[![License](https://img.shields.io/badge/license-MIT-lightgrey.svg)](LICENSE)

面向 **KaihongOS 6.1 x86（OpenHarmony，系统 API 23）** 的本地 C 语言学习与写代码工具，使用 **ArkTS + ArkUI** 开发。完全离线、无需网络、无需系统特权。

> Windows 上的小熊猫 C++ 编译产物是 PE 格式，开鸿跑不了；三方 HAP 也没有进程执行 API，调不起系统 gcc。因此本项目采用「内置 C 子集解释器」路线：代码不编译成 exe，由应用直接解释执行。

## 功能（v1.2.0）

### 编辑侧

| 功能 | 说明 |
|---|---|
| 语法高亮 | 关键字 / 类型 / 数字 / 字符串 / 字符 / 注释 / 预处理 / 函数名 / 宏分色加粗，带行号，错误行标底色；深浅两套配色 |
| 字号调节 | 工具栏 `A-` / `A+`，10~24 号，编辑区、预览、输出、诊断同步变化 |
| 符号自动补全 | 输入 `(` `[` `{` `"` `'` 自动补右半，退格成对删除，可一键关闭 |
| 代码自动补全 | 按前缀匹配关键字、类型、内置函数和当前文档出现过的标识符，点击即插入 |
| 静态错误分析 | 「检查」按钮输出带行列号 / 错误码 / 修改建议的诊断列表，点击跳到对应行（13 类检查） |
| 查找 / 替换 | 大小写不敏感文本查找、替换当前 / 全部，定位到匹配位置 |
| 多文档 | 新建空白 `untitledN.c`（自带最小 `main()` 骨架）、标签切换、关闭，各文档代码互不干扰 |
| 彩色预览 | 右侧实时高亮预览分栏 |

### 运行侧

- 解释器支持：变量声明、算术 / 比较 / 逻辑 / 位运算、`printf`、`if/else`、`for` / `while` / `do-while`、函数与递归、数组、`++/--`、复合赋值、`break/continue`、单行与多行注释、`#include` 跳过。
- **交互输入**：`scanf`（`%d` / `%i` / `%u` / `%f` / `%lf` / `%s` / `%c` / `%x` / `%o` / `%*d` 抑制赋值）与 `getchar()`；工具栏「输入:开」展开标准输入区，填入数据后点「运行」。
- 内置函数：`printf` / `puts` / `scanf` / `getchar` / `abs` / `strlen` / `pow` / `sqrt` / `max` / `min`。
- 12 个内置示例，覆盖循环、数组、函数递归、位运算、`scanf`、`getchar` 等。

## 下载与安装

从 [Releases](https://github.com/Positive2007/C-For-OHOS-x86-/releases) 下载签名 HAP：

- `KaihongCpp_v1.2.0_signed.hap` — 最新功能版（多文档 + scanf）
- `KaihongCpp_v1.1.3_signed.hap` — 稳定版（补全主页启动入口后的首个可用版本）

传到开鸿设备后，用系统包安装器打开 `.hap` 安装；桌面会出现独立的「小熊猫C++」入口。`prebuilt/` 目录内也附有两份 HAP。

安装命令（已连接设备时）：

```bash
bm install -p KaihongCpp_v1.2.0_signed.hap
```

- bundleName：`com.positive2007.cppide`
- compatibleSdkVersion / minAPIVersion：23
- 签名 profile：普通三方应用（`normal` + `hos_normal_app` + `os_integration`）
- 版本：v1.2.0（versionCode 1000006）

## 从源码构建

环境：DevEco Studio 6.x（实测 hvigor 6.26.4）、OpenHarmony SDK（API 23+，compileSdk 26）。

1. 克隆仓库，用 DevEco Studio 打开。
2. 新建 `local.properties`，写入 `sdk.dir=<你的 SDK 根目录>`。
3. 在 `build-profile.json5` 中把 `signingConfigs` 的证书 / profile / 密钥库路径和密码改成自己机器自动签名生成的值（当前文件里是占位符）。
4. 构建：`Build > Build Hap(s) / APP(s) > Build Hap(s)`。

`sign/` 目录保留了 profile 模板（`cppide_profile_normal.json`）、已签发的 `cppide_normal.p7b` 和重签说明 `resign.md`。旧的系统应用 profile `cppide.p7b` / `cppide_profile.json` 仅作历史备份，新版本不要使用。

## 项目结构

```
AppScope/                       应用级配置与资源（名称、图标）
entry/src/main/ets/
  entryability/EntryAbility.ets UIAbility 入口（含 skills 主页声明）
  pages/Index.ets               编辑器 + 高亮预览 + 诊断面板 + 多文档 + stdin
  common/
    CInterpreter.ets            C 子集解释器（含 scanf/getchar）
    SyntaxHighlighter.ets       语法着色引擎
    CodeChecker.ets             静态检查器
    AutoComplete.ets            符号配对与候选词
    Examples.ets                内置示例
sign/                           profile 模板、已签 profile、重签说明
prebuilt/                       v1.1.3 / v1.2.0 签名 HAP
```

## 已知限制

- 不是真正的 C 编译器：**没有 gcc 编译/链接、没有断点调试、没有工程文件、不能生成 exe**。
- 仅支持 C 的一个子集：不支持指针运算、结构体、`malloc`、文件 IO 和 C++ 特性。
- 错误分析是启发式静态检查 + 解释器运行时错误，复杂写法可能误报；误报不阻塞「运行」。
- 高亮在右侧预览面板，不是叠加在输入光标下面（ArkUI 基础组件做透明覆盖层容易光标错位）。

## 许可证

MIT，见 [LICENSE](LICENSE)。
