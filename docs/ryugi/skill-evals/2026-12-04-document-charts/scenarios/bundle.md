packages/artifacts 的 dist 越来越大了，帮我写一份文档分析构建产物的构成，说明大头在哪、哪些值得先砍。数据来自 du -k（单位 MB，共约 46.3 MB）：

| 目录 | 文件 | MB |
| viewer/ | other chunks | 13.68 |
| viewer/ | editor chunk | 7.64 |
| viewer/ | index4.css | 0.77 |
| viewer/ | WhiteboardEditor | 0.52 |
| runtime/ | (整个目录) | 7.64 |
| native | loro_wasm_bg.wasm | 4.06 |
| native | adeck-daemon | 3.62 |
| native | ryugi-daemon | 3.49 |
| scripts | document-engine.cjs | 3.46 |
| scripts | cli.cjs | 1.27 |
| scripts | other | 0.16 |
