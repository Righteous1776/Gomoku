# Gomoku V3.1.0 / Build 310 — integration candidate

Owner direction 2026-12-04: carry all outstanding functionality into the next app version. Base: V3.0.0 candidate 8794db1. V3.0.0 remains separate.

## Required integration (not yet completed)
- PR #74: compute tiers, thinking intensity, no-wall-time mode, native visualization, memory governor, learning archive improvements, Astra 3.1 research checkpoint and validation gate.
- PR #76: iOS 15 compatibility probe and all unique UI/device improvements; physical-device support remains unverified.
- PR #77: R24 convergence, VCF prefix elimination, truthful search reasons and PV; reconcile with newer search implementation rather than replacing it blindly.

Preserve existing Fusion F3, Astra R07, V9 and R26 runtime identities. Include Astra 3.1 research assets without falsely promoting an unqualified checkpoint. Preserve private training data exclusion. Require conflict resolution, source and runtime audit, full CI, XCTest, device compilation, IPA verification and main merge before formal release. No current claim of completed integration, device support or improved strength.
