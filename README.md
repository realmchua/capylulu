<div align="center">

# 🦫 LuluPet · 噜噜桌面宠物

**A capybara desktop pet that mirrors your typing and mouse**
**会跟着你打字和动鼠标的水豚桌面宠物**

![Platform](https://img.shields.io/badge/platform-macOS%20%7C%20Windows-blue)
[![Release](https://img.shields.io/badge/release-v1.0-green)](https://github.com/realmchua/capylulu/releases)

<img src="docs/preview.png" alt="LuluPet frames 预览" width="720">

</div>

---

## ✨ Features · 特色

- ⌨️ **Typing paws** — type, and Lulu's paws tap the little keyboard;
  the key you pressed floats up as a tiny keycap
  **打字爪爪** — 你打字时，噜噜的爪子会跟着敲小键盘，按下的字母还会变成小键帽飘起来
- 🖱️ **Paw on mouse** — move your mouse and Lulu's paw slides on
  the mouse too; click, and Lulu clicks too
  **爪子握鼠标** — 你移动鼠标，噜噜的爪子会在小鼠标上滑动；你点击，它也跟着点
- 👂 **Ear flicks** — both ears flick together every few seconds, the
  way real capybaras do
  **耳朵抖抖** — 两只耳朵会像真正的水豚一样，每隔几秒一起抖一抖
- 👀 **Blinks & idle life** — Lulu blinks, idles, and waits for you
  **眨眼待机** — 它会眨眼、发呆，静静陪着你
- ✋ **Draggable** — drag Lulu anywhere; it remembers the spot,
  across all your monitors
  **可拖动** — 把噜噜拖到屏幕任何位置，它会记住；多显示器也没问题
- 🔒 **Private by design** — no networking, nothing stored, ever
  **隐私设计** — 完全不联网，永不保存任何数据

## ⬇️ Download · 下载

Get the latest build from the **Releases** page:
到 **Releases** 页面下载最新版本：

👉 https://github.com/realmchua/capylulu/releases

### macOS

1. Download `LuluPet.dmg` 下载 `LuluPet.dmg`
2. Open it and drag **LuluPet** into your **Applications** folder
   打开后把 **LuluPet** 拖进「应用程序」文件夹
3. First launch: **right-click → Open** (the build is not yet
   notarized, so Gatekeeper asks once)
   首次打开请 **右键 → 打开**（尚未做苹果公证，系统会多问一次）
4. Grant **Input Monitoring** when asked: System Settings →
   Privacy & Security → Input Monitoring — without it Lulu can't
   see your typing
   按提示授予「输入监控」权限：系统设置 → 隐私与安全性 → 输入监控；
   没有这个权限，它看不到你的打字

### Windows

1. Download `LuluPet.exe` 下载 `LuluPet.exe`
2. Double-click to run — no install needed
   双击直接运行，无需安装
3. If SmartScreen appears, choose **More info → Run anyway**
   (unsigned build)
   如出现 SmartScreen 提示，点「更多信息 → 仍要运行」（未签名版本）

## 🔒 Privacy · 隐私

LuluPet listens to keyboard and mouse activity **only** to animate
the pet. Key labels are resolved in memory for under a second to
draw the floating keycap — they are **never logged, never written
to disk, and never sent anywhere**. There is no networking code in
the app at all. The full source is in this repo; check it yourself.

噜噜只会「听」键盘和鼠标的动作，用来驱动动画。按键字母只在
内存中停留不到一秒，用来绘制飘起的小键帽——**绝不记录、绝不写盘、
绝不上传**。本应用没有任何联网代码。全部源码都在这个仓库里，
欢迎自行检查。

## 🛠️ Build from source · 源码构建

**macOS** (Xcode Command Line Tools 命令行工具）:

```bash
./build.sh            # builds build/LuluPet.app
./package-dmg.sh      # optional: build/LuluPet.dmg
```

**Windows**: see `windows/` — a .NET 8 project; publish produces a
single `LuluPet.exe`. 详见 `windows/` 文件夹（.NET 8 项目）。

## 📁 Project layout · 项目结构

- `Sources/LuluPet/` — macOS app (Swift + AppKit) Mac 版源码
- `windows/` — Windows app (C# + .NET) Windows 版源码
- `Resources/` — animation frames 动画帧图片
- `docs/` — build plan and art notes 构建计划与素材说明

---

Made with ❤️ for capybara fans · 献给所有喜欢水豚的朋友
