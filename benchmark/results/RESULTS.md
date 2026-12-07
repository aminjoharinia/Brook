# Benchmark results

Apple M4 Pro, macOS 27.2.1 (Build 26B131), Flutter 3.50.0 • channel stable. Release (AOT) macOS builds; median time per run, best of 3 runs per library. Lower is better; **bold** is the fastest.

| Scenario | Brook | GetX 5 (upstream) | Riverpod 3.5 | BLoC 9.2 | Signals 7.1 |
|---|---|---|---|---|---|
| Create + dispose | **35 µs** | 66 µs | 1.12 ms | 141 µs | 93 µs |
| Write, 1 listener | **85 µs** | 162 µs | 1.36 ms | 301 µs | 333 µs |
| Fan-out | **222 µs** | 269 µs | 1.58 ms | 2.67 ms | 2.77 ms |
| Subscribe + unsubscribe, shared | **27 µs** | 9.76 ms | 876 µs | 78 µs | 85 µs |
| Wide derived | **1.65 ms** | 5.11 ms | 2.32 s | 4.84 ms | 12.16 ms |
| Deep chain | **2.65 ms** | 3.76 ms | 402.70 ms | 8.69 ms | 3.32 ms |
| Diamond | **90 µs** | 121 µs | 10.71 ms | 4.45 ms | 118 µs |
| Batch update | **102 µs** | 5.39 ms | 5.49 ms | 1.23 ms | 185 µs |
| Mount + unmount | 1.07 ms | **1.03 ms** | 1.76 ms | 1.10 ms | 1.17 ms |
| Mount + unmount, shared value | **1.04 ms** | 24.18 ms | 2.58 ms | 1.09 ms | 1.09 ms |
| Rebuild all | **344 µs** | 411 µs | 591 µs | 433 µs | 452 µs |
| Rebuild one | 237 µs | 236 µs | 229 µs | 230 µs | **225 µs** |

## Correctness

| Library | Diamond: listener calls / write | glitches / write | d recomputes / write | Batch: listener calls / round |
|---|---|---|---|---|
| Brook | 1.0 | 0.0 | 1.0 | 1.0 |
| GetX 5 (upstream) | 2.0 | 1.0 | 2.0 | 100.0 |
| Riverpod 3.5 | 1.0 | 0.0 | 1.0 | 1.0 |
| BLoC 9.2 | 1.0 | 0.0 | 2.0 | 1.0 |
| Signals 7.1 | 1.0 | 0.0 | 1.0 | 1.0 |

## Memory

Growth of the process's resident memory while 200,000 values are created, then while each gets one listener (lowest of the runs; a rough figure).

| Library | Bytes / value | Bytes / listener |
|---|---|---|
| Brook | 185.0 | 232.0 |
| GetX 5 (upstream) | 168.0 | 168.0 |
| Riverpod 3.5 | 1707.0 | 345.0 |
| BLoC 9.2 | 133.0 | 224.0 |
| Signals 7.1 | 364.0 | 409.0 |

Library versions: Brook (this repo); GetX 5 (upstream) (get 5.0.0-release-candidate-9.3.3); Riverpod 3.5 (riverpod 3.5.0, flutter_riverpod 3.5.0); BLoC 9.2 (bloc 9.2.1, flutter_bloc 9.1.1); Signals 7.1 (signals 7.1.0, signals_core 7.0.0, signals_flutter 7.1.0)
