# YdCLH

基于 [Palladium](https://github.com/tfourj/Palladium) 修改（界面参照 [yt-dlp-gui](https://github.com/imsyy/yt-dlp-gui) 的版式），增加音轨和字幕选择的图形选择界面。

- **字幕选择**：下载前读取该链接实际提供的字幕轨（人工/自动生成、语言、格式），按条勾选，替代原来的预设语言模式。
- **音轨选择**：下载前读取该链接实际提供的音频轨（原声/配音语言、编码、码率、容器），强制指定一条；视频合并与仅音频（mp3）模式均生效。

构建：GitHub Actions → `Build Palladium .ipa (Unsigned)` → Artifacts 下载未签名 IPA，用 Sideloadly 等工具签名安装。

许可证：继承上游 GPL-3.0，见 [LICENSE](LICENSE)。
