# Yangfan Health V1.9.0

Yangfan Health is an Android app for health tracking and rehabilitation management aimed at people recovering from mental illness. I built it by hand using Claude Code. It uses local data storage, requires no account registration, and its core tracking features work without an internet connection.

## Key Features

- **Routine medication and follow-up reminders**: The home screen displays today’s medication plan and upcoming follow-up appointments. For medication, users can mark each item as “not taken / taken / delayed / taken early,” and the completion progress updates in real time. Follow-up reminders include remaining-day counts, plan management, and local notification reminders.

- **Follow-up countdown widget**: Provides a home screen widget that directly shows how many days remain until the next follow-up appointment, so users can quickly check their follow-up schedule without opening the app.

- **Multi-dimensional mental health tracking based on an in-depth understanding of rehabilitation pain points**: Supports modules for visits, medication, mood, sleep, dreams, cognitive function, hallucinations, mood events, diary, and more. Modules can be intelligently sorted and recommended based on the user’s illness type. Each tracking page provides historical records and trend charts.

- **DeepSeek-powered intelligent natural-language recognition**: Users can speak or type a natural-language description, and the AI parses it into structured health records or reminders. Parsed results are displayed one by one as cards for confirmation, with support for editing, selecting, and batch saving.

- **DeepSeek-powered intelligent rehabilitation status summaries**: Displays monthly adherence rate, average mood score, exercise duration, and consecutive check-in days. Supports generating AI status summaries for the previous month, the current week, and the period since the last follow-up visit, and the text can be copied for reference during consultations.

- **Local-first and privacy-friendly**: Health records are stored by default in a local SQLite database. No account registration or self-hosted server is required for core tracking features. Only “Intelligent Recording” and “AI Status Summary” require an internet connection.

- **Rehabilitation community content browsing (not yet developed)**: The “World” section provides entry points for posts, updates, knowledge, and finding companions, and supports filtering peers by illness type, region, and rehabilitation status. Community interaction features are reserved for a future networked version.

## Special Notes
The app is currently no longer maintained, and the built-in API has been removed. As a result, the intelligent natural-language recognition feature is disabled. Interested developers can download the zip archive and develop or try it themselves. The project is fully open source and free of charge.


# 扬帆健康 V1.9.0

扬帆健康是我用 Claude Code 手搓的一款面向精神疾病康复人群的健康记录与康复管理类 Android 应用，采用本地数据存储，无需注册账号，核心记录功能无需联网即可使用。

## 重点功能特性简介

- **常规用药与复诊提醒功能**：首页集中展示今日用药计划与未来复诊安排；用药支持「未服用 / 已服用 / 延迟服用 / 提早服用」状态打卡并实时更新完成进度；复诊支持剩余天数提示、计划管理与本地通知提醒。

- 复诊倒计时小组件功能：提供桌面小组件，直接提示距离下次复诊还有多少天，方便用户在不打开应用时也能快速查看复诊安排。

- **深入了解精神疾病康复痛点的精神健康记录**：支持就诊、用药、情绪、睡眠、梦境、认知功能、幻觉、情绪事件、日记等记录模块；可根据用户疾病类型智能排序并标注推荐模块；各记录页面提供历史列表与趋势图表。

- **接入 DeepSeek 的智能自然语言识别功能**：用户可口述或输入一段自然语言，由 AI 解析为结构化健康记录或提醒；解析结果以卡片形式逐条确认，支持编辑、勾选和批量保存。

- **接入 DeepSeek 的智能康复状态总结**：展示本月依从率、情绪平均分、运动时长和连续打卡天数；支持生成上月、本周及距上次复诊以来的 AI 状态总结，并可复制文本用于复诊参考。

- **本地优先与隐私友好**：健康记录默认保存在本机 SQLite 数据库，无需注册账号，无需自建服务器即可使用核心记录功能；仅「智能记录」与「AI 状态总结」需要联网。

- **康复社区内容浏览（未开发）**：「世界」板块提供帖子、动态、知识、找伙伴等内容入口，支持按疾病类型、地区与康复状态筛选同行者；社区互动功能预留后续联网版本开放。

## 特别说明
软件目前停止维护，内置 API 已删除，因此智能自然语言识别功能停用。感兴趣的开发者可下载 zip 文档自行开发试用。项目完全开源，不收费。
