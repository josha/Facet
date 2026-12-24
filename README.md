# Facet performance

Latest: `8657ad52c14fe179dcdd5eafeb0b57b29a89e861` on 2026-12-24T035041Z, measured on the CI Ubuntu runner by the paired performance shards.
Times are milliseconds per frame or operation: the median over paired rounds of each round's p50 and p95.
Retained heap is the scene's mounted retained Luau heap. Change compares the p50 with the previous main commit measured in the same paired shard, on the same runner.

| Scene | p50 ms | p95 ms | Retained KiB | Change |
| --- | ---: | ---: | ---: | ---: |
| adaptive-navigation-images | 0.7180 | 0.7529 | 3113 | -0.1% |
| alert-present-dismiss | 3.6174 | 4.8067 | 565 | -1.4% |
| animation-interruption | 0.0252 | 0.0257 | 345 | -0.3% |
| async-image-burst | 0.0408 | 0.0461 | 411 | -0.4% |
| async-image-grid | 1.6884 | 2.2954 | 580 | +0.6% |
| collection-mutation | 0.3545 | 0.3878 | 2303 | -0.1% |
| control-motion | 0.1213 | 0.4392 | 1475 | -1.2% |
| dense-hud | 0.1111 | 0.1192 | 612 | -1.1% |
| dense-motion | 0.8116 | 1.0717 | 1324 | +0.6% |
| hud-binding-storm | 0.1289 | 0.1350 | 426 | +0.6% |
| lab-collection-churn | 0.3247 | 0.4563 | 4042 | +1.3% |
| lab-dense-scroll | 0.1520 | 0.2172 | 4967 | -0.7% |
| locale-textsize-change | 0.0356 | 0.0375 | 446 | +1.3% |
| native-scroll-drag | 0.0354 | 0.0464 | 1704 | -31.3% |
| navigation-customization | 0.0593 | 0.0684 | 3016 | +0.9% |
| picker-menu-open-close | 6.3823 | 8.5516 | 687 | +0.3% |
| picker-segmented-textsize | 0.0786 | 0.0890 | 831 | +0.4% |
| radial-menu-open-close | 4.0027 | 4.7937 | 2047 | -1.0% |
| screen-lifecycle-churn | 15.1094 | 19.8231 | 607 | -0.3% |
| scroll-focus-traversal | 0.2414 | 0.3606 | 1192 | -0.0% |
| settings-churn | 2.8082 | 4.1445 | 427 | +0.7% |
| shadow-storm | 0.0004 | 0.0004 | 1437 | -0.2% |
| stylesheet-state-churn | 0.2425 | 0.2719 | 2060 | -2.5% |
| theme-swap-assets | 1.1583 | 1.3952 | 4535 | +0.5% |
| theme-swap-flat | 0.2985 | 0.3241 | 3305 | +1.8% |
| theme-swap-metrics | 0.9713 | 1.0315 | 4447 | -0.7% |
| virtual-list-scroll | 0.1561 | 0.2267 | 3363 | +0.8% |

| Microbenchmark | p50 ms | p95 ms | Change |
| --- | ---: | ---: | ---: |
| billboard-nameplate-storm | 0.1570 | 0.1660 | +0.4% |
| collection-mutation | 0.0073 | 0.0096 | +0.7% |
| collection-selection-update | 0.0022 | 0.0024 | +1.8% |
| hud-binding-storm | 0.3245 | 0.3387 | -0.2% |
| motion-declarative | 0.7736 | 0.9815 | -0.3% |
| motion-explicit | 0.6417 | 0.8182 | +0.0% |
| mount-ramp | 185.2130 | 195.2484 | +0.5% |
| mount-ramp-inherited | 112.5650 | 124.4602 | -3.8% |
| mounted-slice-update-storm | 0.2224 | 0.2345 | +0.9% |
| outline-measured-update | 1.1046 | 1.3857 | +0.0% |
| reserved-slot-record-update | 0.2684 | 0.2885 | +0.2% |
| settings-churn | 0.0207 | 0.0254 | -2.9% |
| sparse-update-under-load | 0.0026 | 0.0027 | -0.0% |
| table-mutation | 0.2334 | 0.2527 | +0.5% |
| table-resize-drag | 1.2912 | 1.4900 | +0.2% |
| table-sort-values | 0.6919 | 0.8216 | -0.6% |
| table-source-refresh | 0.2367 | 0.3517 | -0.5% |
| textinput-typing-storm | 0.2248 | 0.3548 | -0.7% |
| timer-readout-storm | 0.1153 | 0.6761 | +0.5% |
| zz-yardstick-cpu-after | 2.0100 | 2.1769 | -1.8% |
| zz-yardstick-cpu-before | 2.0615 | 2.0770 | +4.6% |

## Scene p50 over the last 12 main commits

```mermaid
xychart-beta
    title "adaptive-navigation-images (p50 ms)"
    x-axis 1 --> 12
    line [0.7259, 0.7706, 0.9891, 1.1322, 0.9545, 0.6912, 1.1218, 1.1205, 1.1344, 0.9948, 1.0386, 0.7180]
```

```mermaid
xychart-beta
    title "alert-present-dismiss (p50 ms)"
    x-axis 1 --> 12
    line [2.3518, 2.8416, 3.5572, 3.3749, 2.6387, 2.6725, 2.6086, 3.5431, 2.1583, 3.0361, 2.7834, 3.6174]
```

```mermaid
xychart-beta
    title "animation-interruption (p50 ms)"
    x-axis 1 --> 12
    line [0.0219, 0.0193, 0.0188, 0.0193, 0.0190, 0.0268, 0.0306, 0.0181, 0.0300, 0.0396, 0.0351, 0.0252]
```

```mermaid
xychart-beta
    title "async-image-burst (p50 ms)"
    x-axis 1 --> 12
    line [0.0319, 0.0336, 0.0404, 0.0343, 0.0428, 0.0280, 0.0389, 0.0284, 0.0356, 0.0305, 0.0406, 0.0408]
```

```mermaid
xychart-beta
    title "async-image-grid (p50 ms)"
    x-axis 1 --> 12
    line [1.6604, 1.6230, 1.6766, 1.6570, 1.6281, 1.7507, 2.3678, 1.5520, 2.3090, 2.5885, 2.4825, 1.6884]
```

```mermaid
xychart-beta
    title "collection-mutation (p50 ms)"
    x-axis 1 --> 12
    line [0.2725, 0.2741, 0.3841, 0.2744, 0.3493, 0.2746, 0.3853, 0.2776, 0.3436, 0.2766, 0.3534, 0.3545]
```

```mermaid
xychart-beta
    title "control-motion (p50 ms)"
    x-axis 1 --> 12
    line [0.1327, 0.1288, 0.1137, 0.1130, 0.1120, 0.1090, 0.1297, 0.1845, 0.1680, 0.1678, 0.1220, 0.1213]
```

```mermaid
xychart-beta
    title "dense-hud (p50 ms)"
    x-axis 1 --> 12
    line [0.0867, 0.1119, 0.1461, 0.1654, 0.1385, 0.0871, 0.1644, 0.1646, 0.1651, 0.1553, 0.1546, 0.1111]
```

```mermaid
xychart-beta
    title "dense-motion (p50 ms)"
    x-axis 1 --> 12
    line [0.6619, 0.7461, 0.7794, 0.7706, 0.7955, 0.7452, 0.5531, 0.5105, 0.7510, 0.5516, 0.5862, 0.8116]
```

```mermaid
xychart-beta
    title "hud-binding-storm (p50 ms)"
    x-axis 1 --> 12
    line [0.1962, 0.1807, 0.1341, 0.2079, 0.1775, 0.1921, 0.1700, 0.1800, 0.1814, 0.2493, 0.2242, 0.1289]
```

```mermaid
xychart-beta
    title "lab-collection-churn (p50 ms)"
    x-axis 1 --> 12
    line [0.2183, 0.2117, 0.3675, 0.3615, 0.2772, 0.2403, 0.2786, 0.3185, 0.1996, 0.2904, 0.2488, 0.3247]
```

```mermaid
xychart-beta
    title "lab-dense-scroll (p50 ms)"
    x-axis 1 --> 12
    line [0.1334, 0.1283, 0.1493, 0.1213, 0.1432, 0.1534, 0.1897, 0.1225, 0.1979, 0.2018, 0.1938, 0.1520]
```

```mermaid
xychart-beta
    title "locale-textsize-change (p50 ms)"
    x-axis 1 --> 12
    line [0.0250, 0.0297, 0.0372, 0.0373, 0.0379, 0.0284, 0.0230, 0.0189, 0.0297, 0.0224, 0.0211, 0.0356]
```

```mermaid
xychart-beta
    title "native-scroll-drag (p50 ms)"
    x-axis 1 --> 12
    line [0.0374, 0.0248, 0.0441, 0.0413, 0.0324, 0.0269, 0.0322, 0.0347, 0.0224, 0.0359, 0.0417, 0.0354]
```

```mermaid
xychart-beta
    title "navigation-customization (p50 ms)"
    x-axis 1 --> 12
    line [0.0340, 0.0347, 0.0563, 0.0347, 0.0445, 0.0398, 0.0561, 0.0400, 0.0508, 0.0422, 0.0565, 0.0593]
```

```mermaid
xychart-beta
    title "picker-menu-open-close (p50 ms)"
    x-axis 1 --> 12
    line [4.8845, 6.5087, 6.4525, 6.3602, 6.5878, 6.4210, 4.7458, 4.4147, 6.6172, 4.5146, 4.9638, 6.3823]
```

```mermaid
xychart-beta
    title "picker-segmented-textsize (p50 ms)"
    x-axis 1 --> 12
    line [0.0491, 0.0690, 0.0807, 0.0806, 0.0799, 0.0667, 0.0524, 0.0465, 0.0683, 0.0527, 0.0531, 0.0786]
```

```mermaid
xychart-beta
    title "radial-menu-open-close (p50 ms)"
    x-axis 1 --> 12
    line [2.5672, 2.6431, 3.7256, 2.7882, 3.3709, 2.7107, 3.6408, 2.7043, 3.4286, 3.1274, 4.0297, 4.0027]
```

```mermaid
xychart-beta
    title "screen-lifecycle-churn (p50 ms)"
    x-axis 1 --> 12
    line [15.5164, 11.1770, 12.3192, 9.4119, 9.3454, 15.4508, 11.5241, 11.0779, 14.8741, 15.2628, 14.2340, 15.1094]
```

```mermaid
xychart-beta
    title "scroll-focus-traversal (p50 ms)"
    x-axis 1 --> 12
    line [0.3050, 0.2715, 0.2287, 0.3141, 0.2692, 0.2999, 0.2591, 0.2660, 0.2705, 0.3775, 0.4774, 0.2414]
```

```mermaid
xychart-beta
    title "settings-churn (p50 ms)"
    x-axis 1 --> 12
    line [2.5189, 2.7683, 3.8030, 4.0136, 3.6344, 2.4153, 4.0095, 3.9900, 4.0127, 3.8670, 3.9838, 2.8082]
```

```mermaid
xychart-beta
    title "shadow-storm (p50 ms)"
    x-axis 1 --> 12
    line [0.0006, 0.0005, 0.0004, 0.0006, 0.0005, 0.0005, 0.0005, 0.0005, 0.0005, 0.0006, 0.0007, 0.0004]
```

```mermaid
xychart-beta
    title "stylesheet-state-churn (p50 ms)"
    x-axis 1 --> 12
    line [0.2586, 0.2505, 0.2179, 0.2240, 0.2297, 0.1961, 0.2717, 0.3399, 0.3270, 0.3077, 0.2514, 0.2425]
```

```mermaid
xychart-beta
    title "theme-swap-assets (p50 ms)"
    x-axis 1 --> 12
    line [2.5680, 2.6663, 2.1646, 2.1255, 2.1048, 1.9731, 3.2003, 3.3421, 3.1927, 1.5268, 1.1684, 1.1583]
```

```mermaid
xychart-beta
    title "theme-swap-flat (p50 ms)"
    x-axis 1 --> 12
    line [1.6435, 1.6561, 1.2097, 1.1979, 1.1698, 1.1477, 1.6798, 2.0682, 1.7727, 0.3389, 0.2983, 0.2985]
```

```mermaid
xychart-beta
    title "theme-swap-metrics (p50 ms)"
    x-axis 1 --> 12
    line [2.4922, 2.3472, 1.8281, 2.6795, 2.3553, 2.5613, 2.2751, 2.3610, 2.3980, 1.6845, 1.6032, 0.9713]
```

```mermaid
xychart-beta
    title "virtual-list-scroll (p50 ms)"
    x-axis 1 --> 12
    line [0.1128, 0.1082, 0.1539, 0.1469, 0.1111, 0.1164, 0.1107, 0.1420, 0.0909, 0.1287, 0.1233, 0.1561]
```
