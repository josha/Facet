# Facet performance

Latest: `8d6f87d8530f5525272996e3c80bdcf40a170de7` on 2026-12-22T151402Z, measured on the CI Ubuntu runner by the paired performance shards.
Times are milliseconds per frame or operation: the median over paired rounds of each round's p50 and p95.
Retained heap is the scene's mounted retained Luau heap. Change compares the p50 with the previous main commit measured in the same paired shard, on the same runner.

| Scene | p50 ms | p95 ms | Retained KiB | Change |
| --- | ---: | ---: | ---: | ---: |
| adaptive-navigation-images | 0.7706 | 0.8198 | 4021 | +0.7% |
| alert-present-dismiss | 2.8416 | 4.3052 | 581 | +0.9% |
| animation-interruption | 0.0193 | 0.0203 | 367 | +2.7% |
| async-image-burst | 0.0336 | 0.0351 | 484 | +1.5% |
| async-image-grid | 1.6230 | 2.4205 | 686 | +1.1% |
| collection-mutation | 0.2741 | 0.3008 | 2943 | +2.6% |
| control-motion | 0.1288 | 0.4457 | 1809 | +0.5% |
| dense-hud | 0.1119 | 0.1211 | 720 | -1.1% |
| dense-motion | 0.7461 | 1.1440 | 1575 | -0.6% |
| hud-binding-storm | 0.1807 | 0.1899 | 454 | -0.8% |
| lab-collection-churn | 0.2117 | 0.3642 | 5007 | -3.0% |
| lab-dense-scroll | 0.1283 | 0.2023 | 6125 | +7.1% |
| locale-textsize-change | 0.0297 | 0.0317 | 515 | -1.3% |
| native-scroll-drag | 0.0248 | 0.0343 | 2037 | +2.0% |
| navigation-customization | 0.0347 | 0.0384 | 3905 | -0.3% |
| picker-menu-open-close | 6.5087 | 8.8056 | 783 | -0.8% |
| picker-segmented-textsize | 0.0690 | 0.0773 | 916 | +0.4% |
| radial-menu-open-close | 2.6431 | 3.4077 | 2283 | +0.2% |
| screen-lifecycle-churn | 11.1770 | 15.7975 | 660 | +1.7% |
| scroll-focus-traversal | 0.2715 | 0.4200 | 1350 | +0.4% |
| settings-churn | 2.7683 | 3.8159 | 578 | +0.8% |
| shadow-storm | 0.0005 | 0.0006 | 2091 | +0.8% |
| stylesheet-state-churn | 0.2505 | 0.2950 | 2618 | +1.0% |
| theme-swap-assets | 2.6663 | 3.1788 | 5736 | +0.5% |
| theme-swap-flat | 1.6561 | 1.9842 | 3766 | +1.3% |
| theme-swap-metrics | 2.3472 | 2.7838 | 5533 | -1.0% |
| virtual-list-scroll | 0.1082 | 0.1660 | 4062 | +4.5% |

| Microbenchmark | p50 ms | p95 ms | Change |
| --- | ---: | ---: | ---: |
| billboard-nameplate-storm | 0.1231 | 0.1320 | -2.3% |
| collection-mutation | 0.0060 | 0.0081 | +2.4% |
| collection-selection-update | 0.0019 | 0.0022 | +0.6% |
| hud-binding-storm | 0.3248 | 0.3390 | -0.4% |
| motion-declarative | 0.6803 | 0.8729 | +0.1% |
| motion-explicit | 0.6751 | 0.8723 | -0.4% |
| mount-ramp | 177.4610 | 215.6088 | -2.6% |
| mount-ramp-inherited | 169.2310 | 182.5812 | -1.5% |
| mounted-slice-update-storm | 0.1772 | 0.1875 | -0.0% |
| outline-measured-update | 0.8706 | 1.1712 | +4.4% |
| reserved-slot-record-update | 0.2288 | 0.2523 | -0.5% |
| settings-churn | 0.0170 | 0.0223 | -0.1% |
| sparse-update-under-load | 0.0024 | 0.0029 | -0.4% |
| table-mutation | 0.2280 | 0.2627 | -1.1% |
| table-resize-drag | 0.8805 | 1.0784 | -0.9% |
| table-sort-values | 0.8216 | 1.0426 | +0.8% |
| table-source-refresh | 0.1632 | 0.2454 | +3.4% |
| textinput-typing-storm | 0.1723 | 0.3311 | +3.0% |
| timer-readout-storm | 0.1081 | 0.6496 | +4.8% |
| zz-yardstick-cpu-after | 1.7160 | 1.7236 | -1.6% |
| zz-yardstick-cpu-before | 1.7151 | 1.7233 | -0.4% |

## Scene p50 over the last 2 main commits

```mermaid
xychart-beta
    title "adaptive-navigation-images (p50 ms)"
    x-axis 1 --> 2
    line [0.7259, 0.7706]
```

```mermaid
xychart-beta
    title "alert-present-dismiss (p50 ms)"
    x-axis 1 --> 2
    line [2.3518, 2.8416]
```

```mermaid
xychart-beta
    title "animation-interruption (p50 ms)"
    x-axis 1 --> 2
    line [0.0219, 0.0193]
```

```mermaid
xychart-beta
    title "async-image-burst (p50 ms)"
    x-axis 1 --> 2
    line [0.0319, 0.0336]
```

```mermaid
xychart-beta
    title "async-image-grid (p50 ms)"
    x-axis 1 --> 2
    line [1.6604, 1.6230]
```

```mermaid
xychart-beta
    title "collection-mutation (p50 ms)"
    x-axis 1 --> 2
    line [0.2725, 0.2741]
```

```mermaid
xychart-beta
    title "control-motion (p50 ms)"
    x-axis 1 --> 2
    line [0.1327, 0.1288]
```

```mermaid
xychart-beta
    title "dense-hud (p50 ms)"
    x-axis 1 --> 2
    line [0.0867, 0.1119]
```

```mermaid
xychart-beta
    title "dense-motion (p50 ms)"
    x-axis 1 --> 2
    line [0.6619, 0.7461]
```

```mermaid
xychart-beta
    title "hud-binding-storm (p50 ms)"
    x-axis 1 --> 2
    line [0.1962, 0.1807]
```

```mermaid
xychart-beta
    title "lab-collection-churn (p50 ms)"
    x-axis 1 --> 2
    line [0.2183, 0.2117]
```

```mermaid
xychart-beta
    title "lab-dense-scroll (p50 ms)"
    x-axis 1 --> 2
    line [0.1334, 0.1283]
```

```mermaid
xychart-beta
    title "locale-textsize-change (p50 ms)"
    x-axis 1 --> 2
    line [0.0250, 0.0297]
```

```mermaid
xychart-beta
    title "native-scroll-drag (p50 ms)"
    x-axis 1 --> 2
    line [0.0374, 0.0248]
```

```mermaid
xychart-beta
    title "navigation-customization (p50 ms)"
    x-axis 1 --> 2
    line [0.0340, 0.0347]
```

```mermaid
xychart-beta
    title "picker-menu-open-close (p50 ms)"
    x-axis 1 --> 2
    line [4.8845, 6.5087]
```

```mermaid
xychart-beta
    title "picker-segmented-textsize (p50 ms)"
    x-axis 1 --> 2
    line [0.0491, 0.0690]
```

```mermaid
xychart-beta
    title "radial-menu-open-close (p50 ms)"
    x-axis 1 --> 2
    line [2.5672, 2.6431]
```

```mermaid
xychart-beta
    title "screen-lifecycle-churn (p50 ms)"
    x-axis 1 --> 2
    line [15.5164, 11.1770]
```

```mermaid
xychart-beta
    title "scroll-focus-traversal (p50 ms)"
    x-axis 1 --> 2
    line [0.3050, 0.2715]
```

```mermaid
xychart-beta
    title "settings-churn (p50 ms)"
    x-axis 1 --> 2
    line [2.5189, 2.7683]
```

```mermaid
xychart-beta
    title "shadow-storm (p50 ms)"
    x-axis 1 --> 2
    line [0.0006, 0.0005]
```

```mermaid
xychart-beta
    title "stylesheet-state-churn (p50 ms)"
    x-axis 1 --> 2
    line [0.2586, 0.2505]
```

```mermaid
xychart-beta
    title "theme-swap-assets (p50 ms)"
    x-axis 1 --> 2
    line [2.5680, 2.6663]
```

```mermaid
xychart-beta
    title "theme-swap-flat (p50 ms)"
    x-axis 1 --> 2
    line [1.6435, 1.6561]
```

```mermaid
xychart-beta
    title "theme-swap-metrics (p50 ms)"
    x-axis 1 --> 2
    line [2.4922, 2.3472]
```

```mermaid
xychart-beta
    title "virtual-list-scroll (p50 ms)"
    x-axis 1 --> 2
    line [0.1128, 0.1082]
```
