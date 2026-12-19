# Landscape timing test

At 1340 x 800, the experimental receiver aims to schedule frames 36 ms after decode. Each frame corrects 1/32 of the difference between the schedule and the target. A large timing error resets the schedule. Portrait and the standard app retain their previous behaviour.

## Instrumented tests

Each run used the same moving desktop pattern. The table averages each run's distinct FPS, median delay and 95th percentile delay. Gaps are pooled. Delay starts at the Mac capture callback and ends at Android presentation. This excludes touch input and physical screen response. FPS counts changes in the capture timestamp among matched frames. Small differences in FPS are within the observed variation.

|Target|Runs|Distinct FPS|Gaps over 25 ms|Delay (ms)|95th percentile (ms)|Worst gap (ms)|
|---|---:|---:|---:|---:|---:|---:|
|41 ms|6|59.68|1.43%|83.58|93.20|49.55|
|37 ms|2|59.78|0.86%|81.95|90.16|49.54|
|34 ms|2|59.20|2.10%|78.07|85.14|33.12|
|24 ms|2|53.94|10.50%|70.19|80.66|49.58|
|14 ms|2|53.53|13.21%|74.16|81.70|49.54|
|36 ms adjusted|5|59.74|1.32%|79.63|87.35|49.56|


## Live Android presentation

These figures include repeats. Each set covers three runs with the interactive app. The original comparison was recorded before the timing experiments, so other load on the devices could differ.

- Previous build averaged 59.73 FPS across 49.2 seconds. 33 of 2938 gaps exceeded 25 ms (1.12%). The longest gap was 148.6 ms.
- Updated build averaged 59.83 FPS across 48.6 seconds. 34 of 2906 gaps exceeded 25 ms (1.17%). The longest gap was 49.8 ms.
