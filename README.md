# Facet performance

Latest: `e3d2ea29a10c99e6c6a52a3df9d31dc93e7f7690` on 2026-12-19T034416Z, measured on the CI Ubuntu runner by the paired performance shards.
Times are milliseconds per frame or operation: the median over paired rounds of each round's p50 and p95.
Retained heap is the scene's mounted retained Luau heap. Change compares the p50 with the previous main commit measured in the same paired shard, on the same runner.

| Scene | p50 ms | p95 ms | Retained KiB | Change |
| --- | ---: | ---: | ---: | ---: |
| adaptive-navigation-images | 0.7259 | 0.7940 | 3868 | +0.4% |
| alert-present-dismiss | 2.3518 | 3.5884 | 564 | -0.3% |
| animation-interruption | 0.0219 | 0.0223 | 353 | +1.1% |
| async-image-burst | 0.0319 | 0.0347 | 463 | +0.0% |
| async-image-grid | 1.6604 | 2.1969 | 665 | -0.5% |
| collection-mutation | 0.2725 | 0.2955 | 2855 | +1.1% |
| control-motion | 0.1327 | 0.4671 | 1769 | +2.1% |
| dense-hud | 0.0867 | 0.0945 | 710 | -2.7% |
| dense-motion | 0.6619 | 0.9785 | 1571 | +0.0% |
| hud-binding-storm | 0.1962 | 0.2055 | 440 | +0.6% |
| lab-collection-churn | 0.2183 | 0.3692 | 4868 | +3.3% |
| lab-dense-scroll | 0.1334 | 0.2088 | 5956 | -1.9% |
| locale-textsize-change | 0.0250 | 0.0256 | 509 | -0.3% |
| native-scroll-drag | 0.0374 | 0.0538 | 1918 | +5.1% |
| navigation-customization | 0.0340 | 0.0388 | 3776 | +0.2% |
| picker-menu-open-close | 4.8845 | 7.3829 | 753 | +1.9% |
| picker-segmented-textsize | 0.0491 | 0.0553 | 909 | +0.6% |
| radial-menu-open-close | 2.5672 | 3.3446 | 2214 | +0.3% |
| screen-lifecycle-churn | 15.5164 | 20.3406 | 573 | -2.2% |
| scroll-focus-traversal | 0.3050 | 0.4753 | 1295 | +0.8% |
| settings-churn | 2.5189 | 3.8177 | 556 | +2.1% |
| shadow-storm | 0.0006 | 0.0006 | 2077 | +1.5% |
| stylesheet-state-churn | 0.2586 | 0.2905 | 2573 | +3.1% |
| theme-swap-assets | 2.5680 | 3.0096 | 5658 | -2.0% |
| theme-swap-flat | 1.6435 | 1.9538 | 3716 | +1.4% |
| theme-swap-metrics | 2.4922 | 2.9628 | 5490 | -1.1% |
| virtual-list-scroll | 0.1128 | 0.1634 | 3989 | +2.6% |

| Microbenchmark | p50 ms | p95 ms | Change |
| --- | ---: | ---: | ---: |
| billboard-nameplate-storm | 0.1609 | 0.1703 | -0.8% |
| collection-mutation | 0.0065 | 0.0081 | +0.6% |
| collection-selection-update | 0.0015 | 0.0018 | -4.5% |
| hud-binding-storm | 0.2965 | 0.3091 | -0.4% |
| motion-declarative | 0.6526 | 0.8359 | -0.2% |
| motion-explicit | 0.6666 | 0.8664 | +1.2% |
| mount-ramp | 146.7780 | 178.6201 | -4.4% |
| mount-ramp-inherited | 150.7899 | 167.2776 | +1.4% |
| mounted-slice-update-storm | 0.2356 | 0.2479 | +1.3% |
| outline-measured-update | 1.0000 | 1.2638 | +1.1% |
| reserved-slot-record-update | 0.2255 | 0.2424 | -2.1% |
| settings-churn | 0.0113 | 0.0162 | -1.4% |
| sparse-update-under-load | 0.0023 | 0.0025 | +0.0% |
| table-mutation | 0.2267 | 0.2630 | +1.0% |
| table-resize-drag | 0.8297 | 1.0449 | -0.1% |
| table-sort-values | 0.8223 | 1.1295 | -0.0% |
| table-source-refresh | 0.2463 | 0.4048 | +1.1% |
| textinput-typing-storm | 0.1567 | 0.2205 | -0.7% |
| timer-readout-storm | 0.0934 | 0.4931 | +0.5% |
| zz-yardstick-cpu-after | 1.9351 | 1.9514 | +0.5% |
| zz-yardstick-cpu-before | 1.9261 | 1.9563 | -0.8% |
