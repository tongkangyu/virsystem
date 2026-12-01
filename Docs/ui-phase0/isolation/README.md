# U0.5 磁盘镜像隔离

- 结论：**PASS**
- 脚本：`verify-isolation.ps1`
- 日志：`isolation.log`

```text
smokeExitCode=0
projectDiskBefore=431BDD583453F993004E1F3A4BC1762B691E2F66E1F94F57D6562038DCAA3DDA
projectDiskAfter=431BDD583453F993004E1F3A4BC1762B691E2F66E1F94F57D6562038DCAA3DDA
projectDiskUnchanged=True
tempDiskExists=True
tempDiskBytes=16384
```

说明：

- 烟测从 `C:\Users\19370\AppData\Local\Temp\opencode\virsystem-phase0-run` 启动；
- 项目目录 `disk.img` 哈希前后一致；
- 临时目录生成独立 16 KiB 镜像；
- 未删除、覆盖或重置项目目录现有镜像。
