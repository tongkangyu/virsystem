# U0.4 SpringAnimation 探针

- 结论：**PASS**
- 探针：`SpringProbe.qml`
- 运行：`qml.exe -I Docs/ui-phase0/glass/runtime-module Docs/ui-phase0/spring/SpringProbe.qml`
- 退出码：0
- 日志：`stderr.log`
- 截图：`panel.png`

关键日志：

```text
SPRING_SCALE_MID=0.970
SPRING_SCALE_AFTER_EXPAND=1.000
REDUCE_MOTION_IMMEDIATE_SCALE=0.920
REDUCE_MOTION_AFTER_TOGGLE_SCALE=0.920
REDUCE_MOTION_EXPAND_SCALE=1.000
SPRING_PROBE_DONE
```

说明：

- 使用 `spring: 3.0`、`damping: 0.30`、`epsilon: 0.001`；
- 不使用 `mass` 或 `SpringAnimation.enabled`；
- 通过 `Behavior.enabled: !Theme.reduceMotion` 控制；
- 中间帧 `0.970` 证明弹簧实际运行；减少动效开启后立即到目标值。
