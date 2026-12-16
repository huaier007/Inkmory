# Inkmory

Inkmory 是一款为 **Android 平板和触控笔**设计的英语单词学习应用。导入 PDF 词书后，你可以先对照释义记单词，再听发音或看释义手写答案。停笔两秒后，应用会在原位识别拼写、标出对错，并安排后续复习。

当前版本 **0.4.12**，使用 Flutter 开发，支持 Android 8.0 及以上、横竖屏、简体中文和英语。

<p align="center">
  <img src="docs/screenshots/words.png" width="43%" alt="单词页，四列展示两组单词和释义">
  <img src="docs/screenshots/plans.png" width="43%" alt="计划页，包含日历、每周学习量和词书进度">
</p>

## 第一次使用

1. 打开 **单词**，用内置的 100 个示例词体验学习流程。首次使用英文手写识别时，请联网下载 ML Kit 模型。词典和英美发音资源随应用安装。
2. 使用自己的词书时，进入 **计划 → 导入 PDF**。核对识别出的单词，取消勾选不需要的词，设置每天学习 **1–100** 个新词。预览会显示预计所需天数。
3. 点击 **创建学习计划**。有多本词书时，在目标词书上点 **进入学习**。点 **调整数量** 可以修改每日目标，最低不能少于当天已经提交的词数。
4. 在 **单词 → 今日词表** 选择学习模式。用触控笔书写，用手指滚动词表。以后打开 **复习词表**，就能练习当前词书中已到期的单词。

PDF 需要有可选中的文本层，文件上限为 50 MB、1,000 页。扫描件请先做 OCR。导入支持带词性和等级标记的 Oxford 风格词表，复杂分栏可能影响提取结果，建议在创建计划前核对预览。

## 记单词、听写和默写

| 模式 | 词表与操作 |
| --- | --- |
| 记单词 | 每行从左到右显示两组「单词、释义」。点击单词查看单词卡。练习中点此按钮会停止播放、恢复清晰词表。 |
| 听写 | 在弹窗内选择间隔（3、5、8、10 或 15 秒）和每词播放次数（1–3 次）。开始播放后英文列模糊，可以边听边在第三列书写。 |
| 默写 | 英文列模糊，根据第二列释义在第三列手写单词。逐词自动判分，也可点「检查默写」检查整张词表。 |

**每次点击模式按钮都会清空当前词表的笔迹、答案和对错标记**，包括重复点击同一模式。已保存的学习记录会保留。

- **书写范围** 覆盖答题栏中上下两条行分隔线之间的区域。中间横线是书写基准，写 `y`、`p`、`g` 时可以自然向下延伸。
- **自动识别** 从最后一次抬笔开始计时。两秒内继续写会重新计时。识别后自动填写并判分，比较时忽略大小写和首尾空格。
- **重试与重写** 识别失败时保留笔迹，点击提示可以重试。点右侧 **重写** 只清空这一行。整表检查会把空白答案计为错误。

## 查词和单词卡

在单词页顶部输入英文、词干或中文释义，从悬浮列表中选择结果。列表内部可以滚动。打开单词卡时搜索结束，输入框清空，键盘收起。

单词卡支持切换英美发音、复制单词和释义、查看词形变化、跳转词干和返回上一个词。内置示例词另有双语例句、例句朗读、常见搭配及释义、近义词和反义词。补充内容与 ECDICT 原始词条分开存放，覆盖范围不同。词典音标主要采用英式标注。

在 **我的** 中可以切换五种主题、界面语言和默认发音，查看连续学习天数及开源许可。

## 学习计划与复习

- **今日词表** 从尚未学习的词中随机抽取。未提交的词仍可在以后分配。已加入熟词本的词跳过新词学习和到期复习。
- **复习词表** 按到期日排列，包含逾期词。连续答对时，下一次复习间隔依次为 1、2、4、7、15、30 天。答错后次日复习。同一词书中每个词每天仅首次判分更新复习日期。
- **错词专项复习** 在「复习词表」右侧。输入数量后随机抽取错词，先进入四列记单词模式，再按需切换听写或默写。答对的词会移出错词本，本轮词表顺序保持不变。
- **错词本和熟词本** 在计划页以列表打开。点击词条可查看单词卡，在卡片中可加入或移出熟词本。加入熟词本也会从错词本移除该词。

在 **计划** 页点日历日期，可以查看该日期所在周的学习量。同一天反复练习同一个词只计一次。每本词书显示两条进度。

| 指标 | 计算方式 |
| --- | --- |
| 新词学习进度 | 已有学习记录的词数 ÷ 整本词书的词数 |
| 今日复习进度 | 今日已复习词数 ÷（今日已复习词数 + 仍到期的词数）。当天首次学习的新词不计入复习。 |

点击词书可查看每个词的学习状态和下次复习日期。删除词书会移除该计划的进度，历史学习统计、错词本和熟词本仍会保留。

## 从源码构建

已验证的开发环境为 Flutter 3.50.2、Android SDK 和 Build Tools 36、NDK 28.2.13676358、Gradle 9.5.0、Android Gradle Plugin 9.3.1。以下命令在 Windows PowerShell 的仓库根目录执行。先安装 Flutter 和 Android SDK，用 `flutter doctor` 确认 Android 工具链可用。

### 编译和安装

大体积的 Kokoro 模型和音色文件未提交到 Git。首次构建前运行准备脚本，它会根据 [资源清单](assets/kokoro/MANIFEST.json) 下载缺失资源并校验 SHA-256。

```powershell
./tools/prepare-kokoro.ps1
flutter pub get
flutter analyze
flutter test
flutter build apk --release
./tools/verify-apk.ps1
```

生成的安装包位于 `build/app/outputs/flutter-apk/app-release.apk`。平板开启 USB 调试并授权电脑后，执行以下命令。设备上已有同签名版本时，`-r` 会覆盖安装并保留应用数据。

```powershell
adb devices
adb install -r build/app/outputs/flutter-apk/app-release.apk
```

当前 release 构建使用本机 Android 调试密钥签名。在其他电脑上构建时，密钥可能不同。发布到应用商店前请配置自己的发布签名。

### 测试与资源维护

- `flutter test` 覆盖学习调度、进度统计、手写、查词、模式切换和横竖屏布局。[界面预览说明](lib/design/README.md) 包含截图和图标的生成方法。
- 使用 `dart run tools/smoke-kokoro.dart` 检查桌面语音合成。平板播放测试使用独立包名 `com.inkmory.devtest`，将下方的 `DEVICE_ID` 换成设备序列号。

```powershell
flutter test integration_test/kokoro_device_test.dart -d DEVICE_ID --no-uninstall
```

应用已包含 770,611 条词典数据。首次使用时，Android 将约 53 MB 的 `dictionary.pack` 解压到应用私有目录，约占 251 MB。普通构建可直接使用仓库内的词典。需要重新生成时，参阅 [原型与词典构建说明](prototype/START.md)，依次执行以下命令。

```powershell
node prototype/build-dictionary.cjs
node tools/prepare-assets.cjs
```

## 代码与数据

| 位置 | 用途 |
| --- | --- |
| [lib/main.dart](lib/main.dart) | 三个主页面、导入预览和听写控制 |
| [lib/core.dart](lib/core.dart) | 每日任务、间隔复习、学习统计和状态保存 |
| [lib/inline_ink.dart](lib/inline_ink.dart) | 触控笔采样、独立笔迹绘制和延时识别。识别使用原始采样点 |
| [lib/word_card.dart](lib/word_card.dart) | 单词卡、词形跳转和发音 |
| [lib/kokoro_speech.dart](lib/kokoro_speech.dart) | 后台语音合成，按口音和文本缓存音频 |
| [Android 原生代码](android/app/src/main/java/com/inkmory) | SQLite 本地存储、离线词典查询、PDF 提取、手写识别和音频播放 |

学习记录通过 SQLite 保存在设备本地。旧版 v0.1 的复习记录会导入独立计划，原生手写笔记仍单独保存。[HTML 原型](prototype/) 保留供参考。

## 资源与许可

- [ECDICT](https://github.com/skywind3000/ECDICT) 提供英汉词典，附 [MIT 许可](assets/ECDICT-LICENSE.txt)。
- [PDFBox-Android](https://github.com/TomRoush/PdfBox-Android) 用于 PDF 文本提取，采用 Apache-2.0。[ML Kit Digital Ink Recognition](https://developers.google.com/ml-kit/vision/digital-ink-recognition/android) 用于英文手写识别。
- Kokoro 使用 Bella（美式）和 Emma（英式）音色，配合 sherpa-onnx 2.0.4 与 piper_phonemize 1.6.1 离线合成。Kokoro 权重与 sherpa-onnx 采用 Apache-2.0，见 [Kokoro 许可](assets/kokoro/LICENSE-KOKORO.txt)。
- piper-phonemize / eSpeak NG 前端采用 [GPL-3.0-or-later](assets/kokoro/LICENSE-PHONEMIZER.txt)。分发包含该前端的构建时，需遵守相应许可，包括提供对应源代码的要求。
