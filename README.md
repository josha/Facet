# Facet performance

Latest: `96c9de6f6a6b9210eb7eda4e13b6eb2c91341e97` on 2026-12-22T165659Z, measured on the CI Ubuntu runner by the paired performance shards.
Times are milliseconds per frame or operation: the median over paired rounds of each round's p50 and p95.
Retained heap is the scene's mounted retained Luau heap. Change compares the p50 with the previous main commit measured in the same paired shard, on the same runner.

| Scene | p50 ms | p95 ms | Retained KiB | Change |
| --- | ---: | ---: | ---: | ---: |
| adaptive-navigation-images | 0.9891 | 1.0773 | 4029 | -1.8% |
| alert-present-dismiss | 3.5572 | 5.6146 | 566 | +1.1% |
| animation-interruption | 0.0188 | 0.0193 | 383 | +0.1% |
| async-image-burst | 0.0404 | 0.0422 | 461 | -2.1% |
| async-image-grid | 1.6766 | 2.5912 | 686 | +0.3% |
| collection-mutation | 0.3841 | 0.4440 | 2942 | -0.7% |
| control-motion | 0.1137 | 0.4385 | 1817 | -0.7% |
| dense-hud | 0.1461 | 0.1569 | 737 | +0.2% |
| dense-motion | 0.7794 | 1.1450 | 1575 | +0.6% |
| hud-binding-storm | 0.1341 | 0.1404 | 463 | -3.6% |
| lab-collection-churn | 0.3675 | 0.5885 | 4999 | +1.5% |
| lab-dense-scroll | 0.1493 | 0.2110 | 6109 | -0.8% |
| locale-textsize-change | 0.0372 | 0.0386 | 523 | -1.7% |
| native-scroll-drag | 0.0441 | 0.0554 | 2045 | +4.5% |
| navigation-customization | 0.0563 | 0.0664 | 3906 | -0.1% |
| picker-menu-open-close | 6.4525 | 9.2350 | 776 | -0.4% |
| picker-segmented-textsize | 0.0807 | 0.0916 | 924 | -0.0% |
| radial-menu-open-close | 3.7256 | 5.1367 | 2284 | +0.7% |
| screen-lifecycle-churn | 12.3192 | 19.6132 | 639 | +3.1% |
| scroll-focus-traversal | 0.2287 | 0.3720 | 1359 | +1.9% |
| settings-churn | 3.8030 | 5.3609 | 570 | -0.4% |
| shadow-storm | 0.0004 | 0.0004 | 2107 | +0.0% |
| stylesheet-state-churn | 0.2179 | 0.2686 | 2619 | -3.7% |
| theme-swap-assets | 2.1646 | 2.6948 | 5744 | -1.0% |
| theme-swap-flat | 1.2097 | 1.5400 | 3767 | +2.0% |
| theme-swap-metrics | 1.8281 | 2.1206 | 5549 | -1.2% |
| virtual-list-scroll | 0.1539 | 0.2310 | 4061 | +7.3% |

| Microbenchmark | p50 ms | p95 ms | Change |
| --- | ---: | ---: | ---: |
| billboard-nameplate-storm | 0.1476 | 0.1557 | +0.4% |
| collection-mutation | 0.0059 | 0.0081 | -0.8% |
| collection-selection-update | 0.0025 | 0.0029 | +0.8% |
| hud-binding-storm | 0.3314 | 0.3505 | -0.4% |
| motion-declarative | 0.8509 | 1.0773 | +0.6% |
| motion-explicit | 0.5347 | 0.7371 | -0.5% |
| mount-ramp | 246.5919 | 275.9926 | +0.8% |
| mount-ramp-inherited | 128.4108 | 144.2229 | +1.5% |
| mounted-slice-update-storm | 0.2089 | 0.2188 | +0.3% |
| outline-measured-update | 0.8761 | 1.2142 | +1.0% |
| reserved-slot-record-update | 0.2997 | 0.3302 | +0.3% |
| settings-churn | 0.0220 | 0.0273 | +3.4% |
| sparse-update-under-load | 0.0027 | 0.0037 | +0.4% |
| table-mutation | 0.2171 | 0.2562 | -3.0% |
| table-resize-drag | 1.1910 | 1.4673 | -2.0% |
| table-sort-values | 0.6970 | 0.9091 | -0.4% |
| table-source-refresh | 0.1891 | 0.2979 | +1.8% |
| textinput-typing-storm | 0.1750 | 0.3222 | +1.2% |
| timer-readout-storm | 0.1390 | 0.7905 | +1.6% |
| zz-yardstick-cpu-after | 1.9827 | 2.0115 | +0.2% |
| zz-yardstick-cpu-before | 1.9783 | 2.0232 | -0.4% |

## Scene p50 over the last 3 main commits

```mermaid
xychart-beta
    title "adaptive-navigation-images (p50 ms)"
    x-axis 1 --> 3
    line [0.7259, 0.7706, 0.9891]
```

```mermaid
xychart-beta
    title "alert-present-dismiss (p50 ms)"
    x-axis 1 --> 3
    line [2.3518, 2.8416, 3.5572]
```

```mermaid
xychart-beta
    title "animation-interruption (p50 ms)"
    x-axis 1 --> 3
    line [0.0219, 0.0193, 0.0188]
```

```mermaid
xychart-beta
    title "async-image-burst (p50 ms)"
    x-axis 1 --> 3
    line [0.0319, 0.0336, 0.0404]
```

```mermaid
xychart-beta
    title "async-image-grid (p50 ms)"
    x-axis 1 --> 3
    line [1.6604, 1.6230, 1.6766]
```

```mermaid
xychart-beta
    title "collection-mutation (p50 ms)"
    x-axis 1 --> 3
    line [0.2725, 0.2741, 0.3841]
```

```mermaid
xychart-beta
    title "control-motion (p50 ms)"
    x-axis 1 --> 3
    line [0.1327, 0.1288, 0.1137]
```

```mermaid
xychart-beta
    title "dense-hud (p50 ms)"
    x-axis 1 --> 3
    line [0.0867, 0.1119, 0.1461]
```

```mermaid
xychart-beta
    title "dense-motion (p50 ms)"
    x-axis 1 --> 3
    line [0.6619, 0.7461, 0.7794]
```

```mermaid
xychart-beta
    title "hud-binding-storm (p50 ms)"
    x-axis 1 --> 3
    line [0.1962, 0.1807, 0.1341]
```

```mermaid
xychart-beta
    title "lab-collection-churn (p50 ms)"
    x-axis 1 --> 3
    line [0.2183, 0.2117, 0.3675]
```

```mermaid
xychart-beta
    title "lab-dense-scroll (p50 ms)"
    x-axis 1 --> 3
    line [0.1334, 0.1283, 0.1493]
```

```mermaid
xychart-beta
    title "locale-textsize-change (p50 ms)"
    x-axis 1 --> 3
    line [0.0250, 0.0297, 0.0372]
```

```mermaid
xychart-beta
    title "native-scroll-drag (p50 ms)"
    x-axis 1 --> 3
    line [0.0374, 0.0248, 0.0441]
```

```mermaid
xychart-beta
    title "navigation-customization (p50 ms)"
    x-axis 1 --> 3
    line [0.0340, 0.0347, 0.0563]
```

```mermaid
xychart-beta
    title "picker-menu-open-close (p50 ms)"
    x-axis 1 --> 3
    line [4.8845, 6.5087, 6.4525]
```

```mermaid
xychart-beta
    title "picker-segmented-textsize (p50 ms)"
    x-axis 1 --> 3
    line [0.0491, 0.0690, 0.0807]
```

```mermaid
xychart-beta
    title "radial-menu-open-close (p50 ms)"
    x-axis 1 --> 3
    line [2.5672, 2.6431, 3.7256]
```

```mermaid
xychart-beta
    title "screen-lifecycle-churn (p50 ms)"
    x-axis 1 --> 3
    line [15.5164, 11.1770, 12.3192]
```

```mermaid
xychart-beta
    title "scroll-focus-traversal (p50 ms)"
    x-axis 1 --> 3
    line [0.3050, 0.2715, 0.2287]
```

```mermaid
xychart-beta
    title "settings-churn (p50 ms)"
    x-axis 1 --> 3
    line [2.5189, 2.7683, 3.8030]
```

```mermaid
xychart-beta
    title "shadow-storm (p50 ms)"
    x-axis 1 --> 3
    line [0.0006, 0.0005, 0.0004]
```

```mermaid
xychart-beta
    title "stylesheet-state-churn (p50 ms)"
    x-axis 1 --> 3
    line [0.2586, 0.2505, 0.2179]
```

```mermaid
xychart-beta
    title "theme-swap-assets (p50 ms)"
    x-axis 1 --> 3
    line [2.5680, 2.6663, 2.1646]
```

```mermaid
xychart-beta
    title "theme-swap-flat (p50 ms)"
    x-axis 1 --> 3
    line [1.6435, 1.6561, 1.2097]
```

```mermaid
xychart-beta
    title "theme-swap-metrics (p50 ms)"
    x-axis 1 --> 3
    line [2.4922, 2.3472, 1.8281]
```

```mermaid
xychart-beta
    title "virtual-list-scroll (p50 ms)"
    x-axis 1 --> 3
    line [0.1128, 0.1082, 0.1539]
```
