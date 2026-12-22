# Facet performance

Latest: `d2ddb221772db014e94013fa805284405c4e300f` on 2026-12-22T231305Z, measured on the CI Ubuntu runner by the paired performance shards.
Times are milliseconds per frame or operation: the median over paired rounds of each round's p50 and p95.
Retained heap is the scene's mounted retained Luau heap. Change compares the p50 with the previous main commit measured in the same paired shard, on the same runner.

| Scene | p50 ms | p95 ms | Retained KiB | Change |
| --- | ---: | ---: | ---: | ---: |
| adaptive-navigation-images | 1.1205 | 1.1831 | 4021 | -0.8% |
| alert-present-dismiss | 3.5431 | 4.9649 | 579 | +1.2% |
| animation-interruption | 0.0181 | 0.0187 | 367 | +1.0% |
| async-image-burst | 0.0284 | 0.0305 | 469 | +0.7% |
| async-image-grid | 1.5520 | 2.3659 | 690 | +0.9% |
| collection-mutation | 0.2776 | 0.3152 | 2950 | +0.8% |
| control-motion | 0.1845 | 0.6137 | 1817 | -0.6% |
| dense-hud | 0.1646 | 0.1780 | 729 | -0.7% |
| dense-motion | 0.5105 | 0.8155 | 1575 | -2.6% |
| hud-binding-storm | 0.1800 | 0.1892 | 455 | -1.2% |
| lab-collection-churn | 0.3185 | 0.4577 | 5015 | -0.1% |
| lab-dense-scroll | 0.1225 | 0.1971 | 6113 | +4.3% |
| locale-textsize-change | 0.0189 | 0.0196 | 523 | +1.4% |
| native-scroll-drag | 0.0347 | 0.0440 | 2037 | +0.9% |
| navigation-customization | 0.0400 | 0.0461 | 3913 | -0.7% |
| picker-menu-open-close | 4.4147 | 6.7753 | 776 | -3.3% |
| picker-segmented-textsize | 0.0465 | 0.0515 | 924 | +1.3% |
| radial-menu-open-close | 2.7043 | 3.7414 | 2292 | +0.9% |
| screen-lifecycle-churn | 11.0779 | 14.8628 | 660 | +0.4% |
| scroll-focus-traversal | 0.2660 | 0.4273 | 1351 | -0.3% |
| settings-churn | 3.9900 | 5.6996 | 578 | -2.0% |
| shadow-storm | 0.0005 | 0.0005 | 2091 | -0.8% |
| stylesheet-state-churn | 0.3399 | 0.3972 | 2619 | -1.4% |
| theme-swap-assets | 3.3421 | 4.0491 | 5736 | +0.1% |
| theme-swap-flat | 2.0682 | 2.4427 | 3759 | -0.4% |
| theme-swap-metrics | 2.3610 | 2.7474 | 5541 | +1.8% |
| virtual-list-scroll | 0.1420 | 0.2035 | 4054 | -6.2% |

| Microbenchmark | p50 ms | p95 ms | Change |
| --- | ---: | ---: | ---: |
| billboard-nameplate-storm | 0.1243 | 0.1340 | -1.2% |
| collection-mutation | 0.0057 | 0.0078 | +0.4% |
| collection-selection-update | 0.0026 | 0.0031 | +3.6% |
| hud-binding-storm | 0.2122 | 0.2232 | -2.2% |
| motion-declarative | 0.6012 | 0.7835 | -0.1% |
| motion-explicit | 0.8124 | 1.0234 | +0.2% |
| mount-ramp | 214.2646 | 227.7611 | +0.9% |
| mount-ramp-inherited | 171.8314 | 189.0369 | -2.2% |
| mounted-slice-update-storm | 0.1777 | 0.1914 | -1.5% |
| outline-measured-update | 0.7975 | 1.1232 | -1.6% |
| reserved-slot-record-update | 0.3690 | 0.3956 | +0.1% |
| settings-churn | 0.0095 | 0.0130 | -1.4% |
| sparse-update-under-load | 0.0021 | 0.0025 | +5.2% |
| table-mutation | 0.3276 | 0.3889 | -0.2% |
| table-resize-drag | 1.2677 | 1.4672 | +0.2% |
| table-sort-values | 0.8202 | 1.1377 | +0.2% |
| table-source-refresh | 0.1613 | 0.2618 | +0.2% |
| textinput-typing-storm | 0.1618 | 0.3014 | -0.3% |
| timer-readout-storm | 0.1556 | 0.8832 | +1.8% |
| zz-yardstick-cpu-after | 1.7050 | 1.7113 | -0.3% |
| zz-yardstick-cpu-before | 1.7099 | 1.7207 | -0.0% |

## Scene p50 over the last 8 main commits

```mermaid
xychart-beta
    title "adaptive-navigation-images (p50 ms)"
    x-axis 1 --> 8
    line [0.7259, 0.7706, 0.9891, 1.1322, 0.9545, 0.6912, 1.1218, 1.1205]
```

```mermaid
xychart-beta
    title "alert-present-dismiss (p50 ms)"
    x-axis 1 --> 8
    line [2.3518, 2.8416, 3.5572, 3.3749, 2.6387, 2.6725, 2.6086, 3.5431]
```

```mermaid
xychart-beta
    title "animation-interruption (p50 ms)"
    x-axis 1 --> 8
    line [0.0219, 0.0193, 0.0188, 0.0193, 0.0190, 0.0268, 0.0306, 0.0181]
```

```mermaid
xychart-beta
    title "async-image-burst (p50 ms)"
    x-axis 1 --> 8
    line [0.0319, 0.0336, 0.0404, 0.0343, 0.0428, 0.0280, 0.0389, 0.0284]
```

```mermaid
xychart-beta
    title "async-image-grid (p50 ms)"
    x-axis 1 --> 8
    line [1.6604, 1.6230, 1.6766, 1.6570, 1.6281, 1.7507, 2.3678, 1.5520]
```

```mermaid
xychart-beta
    title "collection-mutation (p50 ms)"
    x-axis 1 --> 8
    line [0.2725, 0.2741, 0.3841, 0.2744, 0.3493, 0.2746, 0.3853, 0.2776]
```

```mermaid
xychart-beta
    title "control-motion (p50 ms)"
    x-axis 1 --> 8
    line [0.1327, 0.1288, 0.1137, 0.1130, 0.1120, 0.1090, 0.1297, 0.1845]
```

```mermaid
xychart-beta
    title "dense-hud (p50 ms)"
    x-axis 1 --> 8
    line [0.0867, 0.1119, 0.1461, 0.1654, 0.1385, 0.0871, 0.1644, 0.1646]
```

```mermaid
xychart-beta
    title "dense-motion (p50 ms)"
    x-axis 1 --> 8
    line [0.6619, 0.7461, 0.7794, 0.7706, 0.7955, 0.7452, 0.5531, 0.5105]
```

```mermaid
xychart-beta
    title "hud-binding-storm (p50 ms)"
    x-axis 1 --> 8
    line [0.1962, 0.1807, 0.1341, 0.2079, 0.1775, 0.1921, 0.1700, 0.1800]
```

```mermaid
xychart-beta
    title "lab-collection-churn (p50 ms)"
    x-axis 1 --> 8
    line [0.2183, 0.2117, 0.3675, 0.3615, 0.2772, 0.2403, 0.2786, 0.3185]
```

```mermaid
xychart-beta
    title "lab-dense-scroll (p50 ms)"
    x-axis 1 --> 8
    line [0.1334, 0.1283, 0.1493, 0.1213, 0.1432, 0.1534, 0.1897, 0.1225]
```

```mermaid
xychart-beta
    title "locale-textsize-change (p50 ms)"
    x-axis 1 --> 8
    line [0.0250, 0.0297, 0.0372, 0.0373, 0.0379, 0.0284, 0.0230, 0.0189]
```

```mermaid
xychart-beta
    title "native-scroll-drag (p50 ms)"
    x-axis 1 --> 8
    line [0.0374, 0.0248, 0.0441, 0.0413, 0.0324, 0.0269, 0.0322, 0.0347]
```

```mermaid
xychart-beta
    title "navigation-customization (p50 ms)"
    x-axis 1 --> 8
    line [0.0340, 0.0347, 0.0563, 0.0347, 0.0445, 0.0398, 0.0561, 0.0400]
```

```mermaid
xychart-beta
    title "picker-menu-open-close (p50 ms)"
    x-axis 1 --> 8
    line [4.8845, 6.5087, 6.4525, 6.3602, 6.5878, 6.4210, 4.7458, 4.4147]
```

```mermaid
xychart-beta
    title "picker-segmented-textsize (p50 ms)"
    x-axis 1 --> 8
    line [0.0491, 0.0690, 0.0807, 0.0806, 0.0799, 0.0667, 0.0524, 0.0465]
```

```mermaid
xychart-beta
    title "radial-menu-open-close (p50 ms)"
    x-axis 1 --> 8
    line [2.5672, 2.6431, 3.7256, 2.7882, 3.3709, 2.7107, 3.6408, 2.7043]
```

```mermaid
xychart-beta
    title "screen-lifecycle-churn (p50 ms)"
    x-axis 1 --> 8
    line [15.5164, 11.1770, 12.3192, 9.4119, 9.3454, 15.4508, 11.5241, 11.0779]
```

```mermaid
xychart-beta
    title "scroll-focus-traversal (p50 ms)"
    x-axis 1 --> 8
    line [0.3050, 0.2715, 0.2287, 0.3141, 0.2692, 0.2999, 0.2591, 0.2660]
```

```mermaid
xychart-beta
    title "settings-churn (p50 ms)"
    x-axis 1 --> 8
    line [2.5189, 2.7683, 3.8030, 4.0136, 3.6344, 2.4153, 4.0095, 3.9900]
```

```mermaid
xychart-beta
    title "shadow-storm (p50 ms)"
    x-axis 1 --> 8
    line [0.0006, 0.0005, 0.0004, 0.0006, 0.0005, 0.0005, 0.0005, 0.0005]
```

```mermaid
xychart-beta
    title "stylesheet-state-churn (p50 ms)"
    x-axis 1 --> 8
    line [0.2586, 0.2505, 0.2179, 0.2240, 0.2297, 0.1961, 0.2717, 0.3399]
```

```mermaid
xychart-beta
    title "theme-swap-assets (p50 ms)"
    x-axis 1 --> 8
    line [2.5680, 2.6663, 2.1646, 2.1255, 2.1048, 1.9731, 3.2003, 3.3421]
```

```mermaid
xychart-beta
    title "theme-swap-flat (p50 ms)"
    x-axis 1 --> 8
    line [1.6435, 1.6561, 1.2097, 1.1979, 1.1698, 1.1477, 1.6798, 2.0682]
```

```mermaid
xychart-beta
    title "theme-swap-metrics (p50 ms)"
    x-axis 1 --> 8
    line [2.4922, 2.3472, 1.8281, 2.6795, 2.3553, 2.5613, 2.2751, 2.3610]
```

```mermaid
xychart-beta
    title "virtual-list-scroll (p50 ms)"
    x-axis 1 --> 8
    line [0.1128, 0.1082, 0.1539, 0.1469, 0.1111, 0.1164, 0.1107, 0.1420]
```
