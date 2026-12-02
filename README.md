# PDOGE Private Vault — Prototype (TESTNET / SANDBOX ONLY)

Shielded-pool Daml prototype for private swaps & transfers of $PDOGE on
Canton. **Not audited. Not mainnet. The `PdogeCoin` / `CcCoin` templates
are STAND-INS for the real SupaNova $PDOGE instrument and Canton Coin —
they are not the live tokens.**

Design doc (Indonesian):
`~/workspace/your_files/pdoge-private-swaps-desain.md`

## What the prototype proves

- Deposit $PDOGE → fixed-denomination `ShieldedNote`s (10 / 100 / 1000).
- Private transfer inside the pool (owner change on the note only —
  no trade row, no holder row on SupaNova).
- Private OTC swap PDOGE-note ↔ CC-note, atomic (both sides move or
  neither does).
- Withdraw to a fresh address; a note can be withdrawn exactly once.
- Vault conservation invariant: deposited − withdrawn == active notes.
- Invariant tests (§11 in the design doc): conservation re-checked
  after every step of a multi-user scenario (I1/I6/I9); double-spend
  via three paths — withdraw→withdraw, swap→withdraw, accept-twice
  (I2); failed swap leaves everything unchanged (I5/I10); owner-only
  swap (I3); commitment/denomination preserved across transfer and
  swap (I8). Plus a documented known weakness: duplicate commitments
  are not rejected on-ledger (F-01, §10 T12).
- Negative cases: non-owner cannot move a note, free denominations are
  rejected, deposit/denomination mismatch is rejected, double-withdraw
  fails, wrong-asset swap fails.

## What it does NOT prove

- Anything on a live ledger (tests run in the in-memory Daml engine
  via `daml test`, plus a Canton sandbox run if it succeeded — see
  `TEST_REPORT.md`).
- Integration with the real SupaNova PDOGE instrument
  (`PDOGE-2CB20771964774F2861ECEC7`) — its Daml interface is not
  published; replacing the `PdogeCoin` stand-in is open work (§7 item 2
  in the design doc).
- Any privacy against the vault operator (the operator sees every
  note — trusted-operator model, documented in the design doc §5).
- Zero-knowledge: there is no ZK proof in this prototype.

## Prerequisites

- Daml SDK 2.10.0 (`daml --version`)
- Java 17+ (the SDK and the Canton sandbox run on the JVM)

Install the SDK (Linux):

```sh
curl -sSL https://get.daml.com/ | sh -s 2.10.0
# then add ~/.daml/bin to PATH, or run:  export PATH="$HOME/.daml/bin:$PATH"
```

## Build & test

```sh
cd ~/workspace/pdoge-private-vault
daml build        # compiles daml/PrivateVault.daml -> .daml/dist/*.dar
daml test         # runs daml/PrivateVaultTest.daml in the Daml engine
```

Expected: all 8 test scripts pass (deposit/transfer/withdraw,
private swap, negative cases, + 5 invariant tests from design §11).

**Current status on this VM: test execution is BLOCKED** — `daml test`
fails to start its scenario service (GRPCIOTimeout) and the Canton
sandbox dies at startup (see `TEST_REPORT.md` for evidence and
workarounds). The code compiles cleanly (`daml build` ✅); the tests
are written and type-correct but have not executed yet. Do not claim
they pass until `TEST_REPORT.md` says so.

## Sandbox run (local Canton ledger)

```sh
daml sandbox --dar .daml/dist/pdoge-private-vault-0.1.0.dar \
  --port 6865 --json-api-port 7575
# in a second terminal:
daml script --dar .daml/dist/pdoge-private-vault-0.1.0.dar \
  --script-name PrivateVaultTest:testDepositTransferWithdraw \
  --ledger-host localhost --ledger-port 6865
```

Note: the Canton sandbox is heavy (JVM, ~1–2 GB heap). On a small VM
it may be slow or fail to start — `daml test` is the primary proof
and the sandbox run is best-effort. See `TEST_REPORT.md` for what
actually ran on this machine.

## Files

- `daml.yaml` — SDK 2.10.0 project
- `daml/PrivateVault.daml` — `PdogeCoin`, `CcCoin`, `Vault`,
  `ShieldedNote`, `SwapOffer` + helpers
- `daml/PrivateVaultTest.daml` — Daml Script tests
- `TEST_REPORT.md` — what passed / failed / is still simulated
- `README.md` — this file
