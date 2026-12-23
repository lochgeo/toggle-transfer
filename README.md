# toggle-transfer

Solidity contracts that alternately transfer Ether — or an ERC-20 token —
between two accounts, with a minimum time gap between transfers and a
fixed number of transfers ("toggles").

Originally written in 2016 against Solidity 0.4. The contracts have been
modernised to Solidity `^0.8.24`, the bugs in the originals fixed, and a
[Foundry](https://getfoundry.sh) test suite added (50 tests). This is a
learning/experimental project, **not audited** — see
[Security notes](#security-notes) before using it with real funds.

## Contracts

| File | Contract | Purpose |
| --- | --- | --- |
| `sol/lochToggleEther.sol` | `ToggleEther` | Alternately sends a fixed amount of Ether from the contract's balance to the other account. Deployer (`acct1`) funds it at deployment and can withdraw leftovers. |
| `sol/lochToggleCoin.sol` | `ToggleCoin` | Same idea for an ERC-20 token: each toggle `transferFrom`s a fixed amount out of the caller's balance, so both accounts must first `approve` the contract. |
| `sol/lochCoin.sol` | `LochCoin` | Minimal ERC-20 token (initial supply to the deployer). The token `ToggleCoin` was built for. |
| `sol/accountRegistry.sol` | `AccountRegistry` | Claim-by-name registry: first caller to claim a name owns its record and can delete it. |
| `sol/accountRegistry2.sol` | `AccountRegistry2` | Seller/buyer authorisation registry: sellers register account numbers and authorise buyers (by email), verified later via an on-chain hash. |

### How toggling works

1. The creator deploys with the total number of toggles, the minimum gap
   in seconds between toggles, the second account, and the amount per
   toggle (for `ToggleEther`, deployment is also funded with Ether).
2. Either account calls `sendEther()` / `sendCoin()` once the gap has
   elapsed. The amount is paid **to the other account**.
3. The same account cannot send twice in a row — calls must strictly
   alternate — and the toggle count decrements on every transfer.
   When it reaches zero, further calls revert.

## Build and test

Requires [Foundry](https://getfoundry.sh) (`forge`, `cast`, `anvil`).

```sh
forge build
forge test        # 50 tests
forge fmt --check # formatting (optional)
```

## Deploy

Examples use a local [Anvil](https://book.getfoundry.sh/anvil/) node;
replace the RPC URL and key with your network of choice.

```sh
RPC=http://127.0.0.1:8799
KEY=0xac0974bec39a17e36ba4a6b4d238ff944bacb478cbed5efcae784d7bf4f2ff80  # anvil account 0
ACCT2=0x1EE53b7d75D3362855B000BbC7b0106d7308BB6c                          # anvil account 1

# 1. ToggleEther: 10 toggles, 30s gap, 0.01 ether each, funded with 1 ether
forge create sol/lochToggleEther.sol:ToggleEther --broadcast \
  --rpc-url $RPC --private-key $KEY --value 1ether \
  --constructor-args 10 30 $ACCT2 0.01ether

# 2. LochCoin, then ToggleCoin against it
COIN=$(forge create sol/lochCoin.sol:LochCoin --broadcast \
  --rpc-url $RPC --private-key $KEY \
  --constructor-args 10000000 L2 0 "#" | awk '/^Deployed to/{print $3}')
forge create sol/lochToggleCoin.sol:ToggleCoin --broadcast \
  --rpc-url $RPC --private-key $KEY \
  --constructor-args 10 30 $ACCT2 $COIN 100

# Both accounts must approve ToggleCoin before toggling:
cast send $COIN "approve(address,uint256)" <ToggleCoin> 100000 --rpc-url $RPC --private-key $KEY

# Registries take no constructor arguments:
forge create sol/accountRegistry.sol:AccountRegistry --broadcast --rpc-url $RPC --private-key $KEY
forge create sol/accountRegistry2.sol:AccountRegistry2 --broadcast --rpc-url $RPC --private-key $KEY
```

## Fixes and changes from the original Solidity 0.4 code

The originals did not compile on any current compiler and contained
several bugs — two of them fatal:

- **`ToggleEther.sendEther()` could never succeed.** The guard was
  `msg.sender != acct1 || msg.sender != acct2`, which is true for every
  possible caller (nobody is both accounts at once). Fixed to require
  the caller to be one of the two accounts.
- **Toggle limits were unenforced in both toggle contracts.** The checks
  `maxToggles < 0` / `togglesLeft < 0` compared an *unsigned* integer to
  negative zero's neighbour — never true — so the countdown underflowed
  and toggles were effectively unlimited. Now reverts at zero.
- **Failed transfers still consumed a toggle.** `sendEther` decremented
  its counters even when `.send()` failed, and `ToggleCoin` ignored the
  `transferFrom` result entirely (its interface didn't even declare the
  `bool` return). Transfers now use `.call` (the 2300-gas `send` stipend
  breaks contract wallets), state changes happen before the external
  call, and a failure reverts the whole toggle.
- **`LochCoin` wasn't ERC-20 compliant:** its event was a custom
  `notifyTransfer` instead of `Transfer`, `transfer` returned nothing,
  and `approveAndCall` misleadingly only set an allowance without
  calling anyone. It now emits `Transfer`/`Approval`, returns `bool`,
  and has a proper `approve` (`approveAndCall` remains as a deprecated
  alias for compatibility).
- **`AccountRegistry` was write-only** (private mapping, no getter) and
  deletion left the old strings in storage. Added `getRecord`, events,
  and full clearing on delete.
- **`AccountRegistry2`** used removed `sha3(...)` and String→bytes32
  assignment hacks, emitted a raw address packed into a string as a
  "result" before checking the caller, and had `i <= length - 1` loop
  bounds with unused variables. Modernised to `keccak256(abi.encodePacked(...))`
  while keeping the original result strings and behaviour.
- General modernisation: `pragma ^0.8.24` + SPDX headers, `constructor`
  keyword, `require` instead of `throw`, `block.timestamp` instead of
  `now`, checked arithmetic instead of manual overflow checks,
  `immutable` config values, zero-address/self-transfer validation, and
  every state change is now covered by an event.

### Breaking changes vs the originals

- Constructor signatures changed: amounts are now parameters
  (`ToggleEther`: `uint256` toggles/gap/amount instead of `uint8` and a
  hard-coded 10 finney; `ToggleCoin` amount was hard-coded to 100).
- `maxToggles` → `togglesLeft` (it always counted down); the redundant
  `etherLeft` mirror of the balance was removed.
- Toggle/coin events renamed `notifyTransfer` → standard `Transfer`.
- `kill()`/`selfdestruct` removed: `ToggleEther.withdraw()` replaces it
  (EIP-6780 changed `selfdestruct` semantics); `ToggleCoin` held no
  funds, so it has no equivalent. `ToggleEther` now also accepts plain
  Ether top-ups via `receive()`.

### Removed

- `js/` (web3 0.x deploy scripts with hard-coded bytecode and addresses —
  long dead, and the embedded bytecode had diverged from the sources)
  and `bin/` (stale prebuilt artifacts). Deploy with `forge create`
  as shown above.

## Security notes

- **Unaudited toy code.** Test on a local chain or testnet first; don't
  fund it with money you can't afford to lose.
- `AccountRegistry2` authorisation hashes are derived from the seller
  address, buyer email and account number only. Anyone who knows those
  three values can recompute the hash, so it proves the seller
  authorised that exact triple — it is not a secret credential.
- `AccountRegistry2` scans ever-growing on-chain arrays, so operations
  get more expensive (and eventually impractical) as entries accumulate.
- Gap enforcement relies on `block.timestamp`, which validators can
  nudge by seconds. Fine for a timer between friends; not a clock.
- `LochCoin.approve` has the standard ERC-20 allowance race condition
  described in the ERC-20 specification.

## Project layout

```
sol/     contracts (ToggleEther, ToggleCoin, LochCoin, AccountRegistry, AccountRegistry2)
test/    Foundry tests (50)
foundry.toml
```

## License

GPL-3.0-only — see [LICENSE](LICENSE). Each source file carries the
matching SPDX identifier.
