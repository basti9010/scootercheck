# ScooterCheck — PR Dependency Audit (TestFlight Readiness)

**Date:** 2026-12-05 (Europe/Berlin)  
**RC branch:** `cursor/testflight-readiness-rc-b100`  
**RC SHA (bootstrap):** `6ca8a8b49bd0f983c04ed77e587340e2680dcee2`  
**Source tip:** `cursor/design-completion-visual-validation-b100` (PR #153)  
**Machine-readable graph:** [`SCOOTERCHECK_PR_DEPENDENCY_GRAPH.json`](SCOOTERCHECK_PR_DEPENDENCY_GRAPH.json)

## Method

1. Refresh PR metadata via GitHub API.  
2. `git merge-base --is-ancestor <PR-head> <RC>` for every tip.  
3. No blind merges; no cherry-picks; no force-push to stack branches; no merge to `main`.

## Stack (newest → older)

```
RC testflight-readiness-rc-b100 @ 6ca8a8b
 └─ #153 design-completion-visual-validation ← ui50
     └─ #152 ui50-approved-design ← scootercheck-5-uvi
         └─ #151 scootercheck-5-uvi ← shu-deep-readout
             └─ #150 shu-deep-readout ← scooter-thumbs
                 └─ #149 scooter-thumbs ← zt3-enc2
                     └─ #148 zt3-enc2 ← clear-enc2-pairing
                         └─ #147 clear-enc2-pairing ← region-shu
                             └─ #146 region-shu ← forensic-parser
                                 └─ #144 forensic-parser ← result-integrity
                                     └─ #143 result-integrity ← hetzner-deploy-cd
                                         ├─ #140 navigation-4-admin (MERGED)
                                         └─ #139 release-stabilize-tf ← integration-auth-gate
```

## Ancestry verdict

| PR | State | Contained in RC? | Notes |
|----|-------|------------------|-------|
| 139 | OPEN | **YES** | Tip `1304ecc` ancestor of RC |
| 140 | MERGED | **YES** | Tip `e92dee8` ancestor of RC |
| 143 | OPEN | **YES** | Tip `5b2a2a0` |
| 144 | OPEN | **YES** | Tip `9136725` |
| 146 | OPEN | **YES** | Tip `25881fa` (older tip CI may fail; commits present) |
| 147 | OPEN | **YES** | Tip `20ef224` |
| 148 | OPEN | **YES** | Tip `a9b0c7a` |
| 149 | OPEN | **YES** | Tip `5bc6e6f` |
| 150 | OPEN | **YES** | Tip `edbfc1b` |
| 151 | OPEN | **YES** | Tip `7da08e8` |
| 152 | OPEN | **YES** | Tip `e6a3571` |
| 153 | OPEN | **YES** | Tip `6ca8a8b` = RC bootstrap |

**Conclusion:** Separate merges of #139–#153 into RC are **not required**. All listed tips are already ancestors of the RC SHA. `main` is **not** an ancestor (intentional — no main merge).

## Gates

| Gate | Status |
|------|--------|
| `PR_DEPENDENCY_GRAPH_COMPLETE` | **PASS** |
| `RELEASE_ANCESTRY_VALIDATED` | **PASS** |
| `NO_DUPLICATE_INTEGRATION` | **PASS** (no re-integration performed) |
| `NO_MISSING_REQUIRED_COMMITS` | **PASS** (for the ScooterCheck 5.0 stack listed above) |

## Explicitly not done

- No merge of open stack PRs into each other or `main`  
- No uncontrolled cherry-pick  
- No TestFlight / ASC / Hetzner actions  

## Follow-up

Specialist agents add release audits under `docs/release/SCOOTERCHECK_TF_*.md` and quality gates / Abschlussbericht on this RC branch only.
