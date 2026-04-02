# Governance Posture

This repository is designed to be `production-aware`, but it is not presented
as already satisfying institutional governance standards out of the box.

For this repository, `production deployment` now has an explicit governance
precondition:

- a single-EOA timelock owner is forbidden,
- `CoreTimelock.owner()` must be a multisig or governed control contract,
- any local or testnet deployment that keeps an EOA as timelock owner is
  non-production by definition.

## 1. Current On-Chain Posture

The contracts separate day-to-day operating roles:

- `owner` retains contract-level administration.
- module admins handle pricing, metadata, distribution policy, venue policy, or
  reserve operations.
- emergency guardians can freeze specific modules without taking over treasury
  or distribution configuration.
- sensitive distributor, treasury, and buyback policy changes are timelocked.
- unsupported-token recovery is queued behind a recovery delay.

That is materially stronger than a single-contract demo, but it is still an
`owner-led` system.

The repository therefore now includes two distinct deployment paths:

- `script/Deploy.s.sol`: a convenience owner-led rollout for local or testnet
  demonstration,
- `script/DeployGovernedSystem.s.sol`: a governed rollout entrypoint that
  deploys `CoreTimelock`, `RoleManager`, `MigrationCoordinator`, and the core
  modules with the timelock as owner from genesis.

`CoreTimelock` still supports owner fallback for proposer / executor /
canceller actions during bootstrap. For production, that fallback should be
treated as transitional only. Once the intended proposer, executor, and
canceller roles are in place, `disableOwnerBypass()` should be called so a
single timelock owner cannot continue bypassing the delegated governance roles.

The deployment scripts now enforce the minimum production boundary by rejecting
any `TIMELOCK_OWNER` address with no deployed code. In other words, the
governed deployment path fails fast if the timelock owner is an EOA.

## 2. Production Baseline

For a real deployment, the minimum acceptable posture should be:

- `CoreTimelock.owner()` assigned to a multisig or governed smart wallet,
- treasury, distribution, reserve, and emergency roles separated across
  distinct operators,
- high-risk parameter changes routed through the existing timelocked flows,
- emergency powers limited to freeze-and-contain actions rather than treasury
  extraction,
- recovery actions initiated and reviewed through the governing multisig.

These are not optional recommendations for a production claim. They are the
assumed governance boundary of the system.

## 3. Why This Matters

If `owner` remains a single EOA, the system still carries concentrated failure
risk:

- incorrect admin assignment,
- rushed governance execution,
- misuse of recovery functions,
- accidental emergency actions.

Timelocks help, but they do not by themselves eliminate governance
centralisation.

The practical trust model is therefore:

- the multisig or governed contract that owns `CoreTimelock` is the highest
  control point,
- proposer / executor / canceller roles must match the intended governance
  design,
- all core modules must remain owned by the timelock,
- and production acceptance should fail if any of those assumptions are false.

## 4. Recovery Posture

Recovery-sensitive modules now default to a `3 day` recovery delay. The minimum
override remains `1 day` so controlled classroom demonstrations are still
possible, but a production deployment should treat the default `3 day` delay as
the baseline rather than the exception.

## 5. Coursework Positioning

For coursework, a single-wallet deployment is acceptable as a demonstration
assumption. For any claim of production readiness, it should be stated
explicitly that the intended deployment posture is:

- `multisig owner`,
- `multisig -> CoreTimelock -> RoleManager / MigrationCoordinator / modules`,
- `disableOwnerBypass()` after governance bootstrap,
- role segregation,
- timelocked high-risk actions,
- publicly reviewable recovery requests,
- and documented incident / migration procedures.
