# Facet performance

Latest: `bfd8e447e99a01632029076f0b13c1d19fa79a02` on 2026-12-26T051031Z, measured on the CI Ubuntu runner by the paired performance shards.
Times are milliseconds per frame or operation: the median over paired rounds of each round's p50 and p95.
Retained heap is the scene's mounted retained Luau heap. Change compares the p50 with the previous main commit measured in the same paired shard, on the same runner.

| Scene | p50 ms | p95 ms | Retained KiB | Change |
| --- | ---: | ---: | ---: | ---: |
| adaptive-navigation-images | 0.6951 | 0.7222 | 3121 | +2.5% |
| alert-present-dismiss | 3.6646 | 4.8626 | 558 | -0.6% |
| animation-interruption | 0.0221 | 0.0235 | 346 | -1.5% |
| async-image-burst | 0.0362 | 0.0411 | 427 | -1.7% |
| async-image-grid | 1.7333 | 2.2485 | 573 | -0.3% |
| collection-mutation | 0.2635 | 0.2909 | 2311 | -0.4% |
| control-motion | 0.1254 | 0.5048 | 1469 | +1.6% |
| dense-hud | 0.0859 | 0.0933 | 604 | -0.6% |
| dense-motion | 0.8351 | 1.1421 | 1324 | -1.3% |
| hud-binding-storm | 0.2255 | 0.2388 | 419 | +1.4% |
| lab-collection-churn | 0.3744 | 0.5400 | 4048 | +0.7% |
| lab-dense-scroll | 0.1531 | 0.2208 | 4969 | +2.8% |
| locale-textsize-change | 0.0350 | 0.0363 | 462 | -0.6% |
| native-scroll-drag | 0.0392 | 0.0527 | 1711 | -1.4% |
| navigation-customization | 0.0369 | 0.0411 | 3024 | +1.6% |
| picker-menu-open-close | 6.5493 | 9.0737 | 695 | -1.4% |
| picker-segmented-textsize | 0.0785 | 0.0895 | 831 | -2.0% |
| radial-menu-open-close | 3.2632 | 4.5100 | 2047 | +1.5% |
| screen-lifecycle-churn | 10.2968 | 14.5510 | 606 | -2.2% |
| scroll-focus-traversal | 0.4781 | 0.6461 | 1200 | +1.1% |
| settings-churn | 2.5383 | 3.3997 | 427 | -0.2% |
| shadow-storm | 0.0007 | 0.0008 | 1422 | +1.3% |
| stylesheet-state-churn | 0.2434 | 0.2679 | 2060 | +0.5% |
| theme-swap-assets | 1.1460 | 1.3766 | 4536 | +1.2% |
| theme-swap-flat | 0.2541 | 0.2820 | 3305 | -1.2% |
| theme-swap-metrics | 1.6255 | 1.7288 | 4447 | -0.3% |
| virtual-list-scroll | 0.1593 | 0.2232 | 3370 | +0.1% |

| Microbenchmark | p50 ms | p95 ms | Change |
| --- | ---: | ---: | ---: |
| billboard-nameplate-storm | 0.0921 | 0.0987 | -0.7% |
| collection-mutation | 0.0063 | 0.0080 | -0.3% |
| collection-selection-update | 0.0015 | 0.0016 | -1.3% |
| hud-binding-storm | 0.3365 | 0.3511 | -0.1% |
| motion-declarative | 0.6672 | 0.9270 | +1.3% |
| motion-explicit | 0.5702 | 0.7249 | +0.1% |
| mount-ramp | 187.9854 | 203.5394 | +1.6% |
| mount-ramp-inherited | 184.9997 | 199.7112 | -2.9% |
| mounted-slice-update-storm | 0.1346 | 0.1437 | -1.4% |
| outline-measured-update | 0.9976 | 1.3503 | -0.4% |
| reserved-slot-record-update | 0.2174 | 0.2378 | +3.2% |
| settings-churn | 0.0212 | 0.0263 | -0.7% |
| sparse-update-under-load | 0.0023 | 0.0023 | -0.4% |
| table-mutation | 0.2321 | 0.2519 | -0.0% |
| table-resize-drag | 1.3532 | 1.5609 | +1.4% |
| table-sort-values | 1.1311 | 1.3772 | -0.8% |
| table-source-refresh | 0.1432 | 0.2230 | -5.5% |
| textinput-typing-storm | 0.1896 | 0.2916 | -0.6% |
| timer-readout-storm | 0.0858 | 0.4956 | -0.9% |
| zz-yardstick-cpu-after | 1.8238 | 1.8418 | -1.1% |
| zz-yardstick-cpu-before | 1.7620 | 1.7694 | -0.5% |

## Scene p50 over the last 14 main commits

```mermaid
xychart-beta
    title "adaptive-navigation-images (p50 ms)"
    x-axis 1 --> 14
    line [0.7259, 0.7706, 0.9891, 1.1322, 0.9545, 0.6912, 1.1218, 1.1205, 1.1344, 0.9948, 1.0386, 0.7180, 0.9431, 0.6951]
```

```mermaid
xychart-beta
    title "alert-present-dismiss (p50 ms)"
    x-axis 1 --> 14
    line [2.3518, 2.8416, 3.5572, 3.3749, 2.6387, 2.6725, 2.6086, 3.5431, 2.1583, 3.0361, 2.7834, 3.6174, 3.5307, 3.6646]
```

```mermaid
xychart-beta
    title "animation-interruption (p50 ms)"
    x-axis 1 --> 14
    line [0.0219, 0.0193, 0.0188, 0.0193, 0.0190, 0.0268, 0.0306, 0.0181, 0.0300, 0.0396, 0.0351, 0.0252, 0.0279, 0.0221]
```

```mermaid
xychart-beta
    title "async-image-burst (p50 ms)"
    x-axis 1 --> 14
    line [0.0319, 0.0336, 0.0404, 0.0343, 0.0428, 0.0280, 0.0389, 0.0284, 0.0356, 0.0305, 0.0406, 0.0408, 0.0401, 0.0362]
```

```mermaid
xychart-beta
    title "async-image-grid (p50 ms)"
    x-axis 1 --> 14
    line [1.6604, 1.6230, 1.6766, 1.6570, 1.6281, 1.7507, 2.3678, 1.5520, 2.3090, 2.5885, 2.4825, 1.6884, 1.7954, 1.7333]
```

```mermaid
xychart-beta
    title "collection-mutation (p50 ms)"
    x-axis 1 --> 14
    line [0.2725, 0.2741, 0.3841, 0.2744, 0.3493, 0.2746, 0.3853, 0.2776, 0.3436, 0.2766, 0.3534, 0.3545, 0.3463, 0.2635]
```

```mermaid
xychart-beta
    title "control-motion (p50 ms)"
    x-axis 1 --> 14
    line [0.1327, 0.1288, 0.1137, 0.1130, 0.1120, 0.1090, 0.1297, 0.1845, 0.1680, 0.1678, 0.1220, 0.1213, 0.1219, 0.1254]
```

```mermaid
xychart-beta
    title "dense-hud (p50 ms)"
    x-axis 1 --> 14
    line [0.0867, 0.1119, 0.1461, 0.1654, 0.1385, 0.0871, 0.1644, 0.1646, 0.1651, 0.1553, 0.1546, 0.1111, 0.1452, 0.0859]
```

```mermaid
xychart-beta
    title "dense-motion (p50 ms)"
    x-axis 1 --> 14
    line [0.6619, 0.7461, 0.7794, 0.7706, 0.7955, 0.7452, 0.5531, 0.5105, 0.7510, 0.5516, 0.5862, 0.8116, 0.7665, 0.8351]
```

```mermaid
xychart-beta
    title "hud-binding-storm (p50 ms)"
    x-axis 1 --> 14
    line [0.1962, 0.1807, 0.1341, 0.2079, 0.1775, 0.1921, 0.1700, 0.1800, 0.1814, 0.2493, 0.2242, 0.1289, 0.1946, 0.2255]
```

```mermaid
xychart-beta
    title "lab-collection-churn (p50 ms)"
    x-axis 1 --> 14
    line [0.2183, 0.2117, 0.3675, 0.3615, 0.2772, 0.2403, 0.2786, 0.3185, 0.1996, 0.2904, 0.2488, 0.3247, 0.3137, 0.3744]
```

```mermaid
xychart-beta
    title "lab-dense-scroll (p50 ms)"
    x-axis 1 --> 14
    line [0.1334, 0.1283, 0.1493, 0.1213, 0.1432, 0.1534, 0.1897, 0.1225, 0.1979, 0.2018, 0.1938, 0.1520, 0.1692, 0.1531]
```

```mermaid
xychart-beta
    title "locale-textsize-change (p50 ms)"
    x-axis 1 --> 14
    line [0.0250, 0.0297, 0.0372, 0.0373, 0.0379, 0.0284, 0.0230, 0.0189, 0.0297, 0.0224, 0.0211, 0.0356, 0.0271, 0.0350]
```

```mermaid
xychart-beta
    title "native-scroll-drag (p50 ms)"
    x-axis 1 --> 14
    line [0.0374, 0.0248, 0.0441, 0.0413, 0.0324, 0.0269, 0.0322, 0.0347, 0.0224, 0.0359, 0.0417, 0.0354, 0.0485, 0.0392]
```

```mermaid
xychart-beta
    title "navigation-customization (p50 ms)"
    x-axis 1 --> 14
    line [0.0340, 0.0347, 0.0563, 0.0347, 0.0445, 0.0398, 0.0561, 0.0400, 0.0508, 0.0422, 0.0565, 0.0593, 0.0557, 0.0369]
```

```mermaid
xychart-beta
    title "picker-menu-open-close (p50 ms)"
    x-axis 1 --> 14
    line [4.8845, 6.5087, 6.4525, 6.3602, 6.5878, 6.4210, 4.7458, 4.4147, 6.6172, 4.5146, 4.9638, 6.3823, 6.5958, 6.5493]
```

```mermaid
xychart-beta
    title "picker-segmented-textsize (p50 ms)"
    x-axis 1 --> 14
    line [0.0491, 0.0690, 0.0807, 0.0806, 0.0799, 0.0667, 0.0524, 0.0465, 0.0683, 0.0527, 0.0531, 0.0786, 0.0679, 0.0785]
```

```mermaid
xychart-beta
    title "radial-menu-open-close (p50 ms)"
    x-axis 1 --> 14
    line [2.5672, 2.6431, 3.7256, 2.7882, 3.3709, 2.7107, 3.6408, 2.7043, 3.4286, 3.1274, 4.0297, 4.0027, 3.9781, 3.2632]
```

```mermaid
xychart-beta
    title "screen-lifecycle-churn (p50 ms)"
    x-axis 1 --> 14
    line [15.5164, 11.1770, 12.3192, 9.4119, 9.3454, 15.4508, 11.5241, 11.0779, 14.8741, 15.2628, 14.2340, 15.1094, 10.8923, 10.2968]
```

```mermaid
xychart-beta
    title "scroll-focus-traversal (p50 ms)"
    x-axis 1 --> 14
    line [0.3050, 0.2715, 0.2287, 0.3141, 0.2692, 0.2999, 0.2591, 0.2660, 0.2705, 0.3775, 0.4774, 0.2414, 0.3217, 0.4781]
```

```mermaid
xychart-beta
    title "settings-churn (p50 ms)"
    x-axis 1 --> 14
    line [2.5189, 2.7683, 3.8030, 4.0136, 3.6344, 2.4153, 4.0095, 3.9900, 4.0127, 3.8670, 3.9838, 2.8082, 3.5761, 2.5383]
```

```mermaid
xychart-beta
    title "shadow-storm (p50 ms)"
    x-axis 1 --> 14
    line [0.0006, 0.0005, 0.0004, 0.0006, 0.0005, 0.0005, 0.0005, 0.0005, 0.0005, 0.0006, 0.0007, 0.0004, 0.0006, 0.0007]
```

```mermaid
xychart-beta
    title "stylesheet-state-churn (p50 ms)"
    x-axis 1 --> 14
    line [0.2586, 0.2505, 0.2179, 0.2240, 0.2297, 0.1961, 0.2717, 0.3399, 0.3270, 0.3077, 0.2514, 0.2425, 0.2531, 0.2434]
```

```mermaid
xychart-beta
    title "theme-swap-assets (p50 ms)"
    x-axis 1 --> 14
    line [2.5680, 2.6663, 2.1646, 2.1255, 2.1048, 1.9731, 3.2003, 3.3421, 3.1927, 1.5268, 1.1684, 1.1583, 1.1710, 1.1460]
```

```mermaid
xychart-beta
    title "theme-swap-flat (p50 ms)"
    x-axis 1 --> 14
    line [1.6435, 1.6561, 1.2097, 1.1979, 1.1698, 1.1477, 1.6798, 2.0682, 1.7727, 0.3389, 0.2983, 0.2985, 0.2968, 0.2541]
```

```mermaid
xychart-beta
    title "theme-swap-metrics (p50 ms)"
    x-axis 1 --> 14
    line [2.4922, 2.3472, 1.8281, 2.6795, 2.3553, 2.5613, 2.2751, 2.3610, 2.3980, 1.6845, 1.6032, 0.9713, 1.3453, 1.6255]
```

```mermaid
xychart-beta
    title "virtual-list-scroll (p50 ms)"
    x-axis 1 --> 14
    line [0.1128, 0.1082, 0.1539, 0.1469, 0.1111, 0.1164, 0.1107, 0.1420, 0.0909, 0.1287, 0.1233, 0.1561, 0.1486, 0.1593]
```
