# ECLIPSE recovery audit — 2026-12-03

- Main baseline: d85d505e5da796c0807a5c5eabb0ed22649470a2.
- PR #71 initial verified head: fa4c1ada3762c61c1dffc4b35a67fc53cb7973a5.
- Historical feature lineage: PR #69 head 66e8660ca8dd4bce8c30e2dd836c550cabe2eb8d (53 commits ahead of main; 13 successful historical checks). PR #63–66 ancestors included. Not equivalent to current combined-head CI.
- Integration commit: ea6a84d4331f375185c3f056c51712178219c4af. Three-way blob comparison found 38 changed paths, zero conflicting paths and zero deleted blobs. Original source remains untouched. App version 2.0.0/200, iOS 17.
- PR #70 iOS 15 compatibility probe not incorporated. PR #67/#68 R25/R26 research branch not incorporated; overlapping engine files and separate promotion constraints require separate review. 3.1 leaf model preserved as quarantined research.
- Hard hold: 3.1 workflow runs preliminary checks only; no IPA job. Mutable manifests and source-token matches cannot certify real runtime or Owner approval. Future promotion needs independent executable evidence and Owner review.
- Current candidate validation: exact-head CI required, physical-device tests and signed release NOT RUN. No main or VeilLink mutation, private learning exports, or release/tag changes.
