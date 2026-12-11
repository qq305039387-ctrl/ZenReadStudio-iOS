# 静阅 Studio (iOS 原生 SwiftUI 版)

专为 **iPhone 15 Pro Max** 打造的原生沉浸式电子书阅读器，支持：
- **单手拇指热区底部工具栏** + 屏幕左边缘上下滑动无级调亮度
- **OLED 真黑护眼模式 (`#000000`)**、温润纸感、中性冷灰三套主题
- **原生后台保活听书**：支持息屏、锁屏控制、AirPods 播放/暂停与自动气口停顿
- **多格式导入**：直接从「文件」App 或微信导入 `.txt` / `.md` / `.pdf`，自动提取章节大纲
- **AI 深度精读与闪卡复习**：支持配置 Gemini API Key 一键划重点、生成 4 维解析与左滑/右滑记忆闪卡（无 Key 时自动启用本地离线精读算法）
- **专注番茄钟 + 触感反馈 (Taptic Engine)**

## 零 Mac 云端打包安装步骤

1. 在 GitHub 新建一个仓库（Public 或 Private 均可）。
2. 将本压缩包解压后的所有文件（包含 `.github` 文件夹、`project.yml`、`Sources` 文件夹）上传到该仓库的 `main` 分支。
3. 打开仓库顶部的 **Actions** 页面，等待约 2~3 分钟构建完成。
4. 点击构建记录底部的 **Artifacts -> ZenReadStudio-iOS-IPA** 下载 `ZenReadStudio.ipa`。
5. 在电脑上打开 **Sideloadly**，拖入 `ZenReadStudio.ipa`，通过 Wi-Fi 或数据线直接签名安装到 iPhone 15 Pro Max。
