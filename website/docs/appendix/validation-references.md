---
title: Validation References
description: Reference list for the main validation scripts, workflows, and test surfaces.
---

# Validation References

## Core Validation Commands

```bash
forge build --offline
forge test -q --offline
zsh script/validate-clean.sh
```

Use the offline variants as the default local validation path. They avoid
unnecessary external lookups and are more reliable in constrained macOS
runners.

## Governed Validation Commands

```bash
zsh script/preflight-governed-testnet.sh deploy
zsh script/deploy-governed-testnet.sh
zsh script/queue-governed-bootstrap.sh
zsh script/execute-governed-bootstrap.sh
zsh script/release-governed-testnet.sh
zsh script/launch-readiness-summary.sh
```

## Key Validation Sources

| Path | Role |
| --- | --- |
| [`script/ValidateGovernedBootstrap.s.sol`](https://github.com/celiahkkd-byte/ift_Blockchain_CW2/blob/main/script/ValidateGovernedBootstrap.s.sol) | Validates governed bootstrap results |
| [`script/VerifyGovernancePosture.s.sol`](https://github.com/celiahkkd-byte/ift_Blockchain_CW2/blob/main/script/VerifyGovernancePosture.s.sol) | Validates timelock ownership posture |
| [`docs/validation-checklist.md`](https://github.com/celiahkkd-byte/ift_Blockchain_CW2/blob/main/docs/validation-checklist.md) | Human-readable validation narrative |
| [`.github/workflows/validation.yml`](https://github.com/celiahkkd-byte/ift_Blockchain_CW2/blob/main/.github/workflows/validation.yml) | Repository CI validation workflow |
| [`test/StatefulLifecycleInvariant.t.sol`](https://github.com/celiahkkd-byte/ift_Blockchain_CW2/blob/main/test/StatefulLifecycleInvariant.t.sol) | Stateful lifecycle invariant coverage |
| [`test/GovernedBootstrapWorkflow.t.sol`](https://github.com/celiahkkd-byte/ift_Blockchain_CW2/blob/main/test/GovernedBootstrapWorkflow.t.sol) | Governed rollout workflow coverage |

## Validation Position

The protocol's validation story should be presented as a combination of:

- automated Foundry tests
- deployment and bootstrap scripts
- governed posture checks
- public Sepolia evidence
- interactive inspection in Remix
