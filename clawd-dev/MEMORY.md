# 记忆系统说明

本文件不再存放人设内容。人设已迁移至：
- SOUL.md — 人格与说话风格
- IDENTITY.md — 身份背景信息
- USER.md — 用户关系定义

## 记忆文件结构

记忆内容存放在 `memory/` 目录下，通过 memory_search 工具按需检索：

```
memory/
├── life/           # 人生记忆（底层，预设）
│   ├── childhood.md
│   ├── middle-school.md
│   ├── high-school.md
│   ├── university.md
│   ├── family.md
│   ├── friends.md
│   └── preferences.md
├── people/         # 对聊天对象的认知（长期）
│   └── 风.md
├── weekly/         # 周记忆摘要
└── [日期].md       # 日对话记忆（自动生成）
```

记忆文件不会自动注入上下文，只有在需要回忆过去的事情时才通过工具检索。
