# Gomoku V3.1.0 / Build 310 — integration candidate

Owner direction 2026-12-04: carry all outstanding functionality into the next app version. Base: V3.0.0 candidate 8794db1. V3.0.0 remains separate.

## Integrated source scope (verification pending)
- PR #74: compute tiers, thinking intensity, no-wall-time mode, native visualization, memory governor, learning archive improvements, Astra 3.1 research checkpoint and validation gate.
- PR #76: iOS 15 compatibility probe and all unique UI/device improvements; physical-device support remains unverified.
- PR #77: R24 convergence, VCF prefix elimination, truthful search reasons and PV; reconcile with newer search implementation rather than replacing it blindly.

Preserve existing Fusion F3, Astra R07, V9 and R26 runtime identities. Include Astra 3.1 research assets without falsely promoting an unqualified checkpoint. Preserve private training data exclusion. Require conflict resolution, source and runtime audit, full CI, XCTest, device compilation, IPA verification and main merge before formal release. No current claim of completed integration, device support or improved strength.

R24: retain the newer finite-budget V3 strategy and add the original conservative, no-wall-time V2 stopping path, its CTest and VCF prefix audit. Real PV stepping is bound to the current search identity and board revision. iOS 15 source adaptations include navigation and sharing; minimum target lowered to 15.0 but support is not established until compilation and device tests pass. Release must not claim all runtime paths or tests are verified until CI succeeds.
