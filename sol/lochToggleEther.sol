// SPDX-License-Identifier: GPL-3.0-only
pragma solidity ^0.8.24;

/// @title toggleEther
/// @notice Alternately sends a fixed amount of Ether between two accounts.
///         The deployer (`acct1`) funds the contract; `acct1` and `acct2`
///         take turns calling {sendEther}, each call paying the other
///         account, subject to a minimum gap between transfers and a
///         maximum number of toggles.
/// @dev Modernised from the original Solidity 0.4 version. See README.md
///      ("Fixes and changes") for the bugs corrected in this rewrite.
contract ToggleEther {
    /// @notice The contract creator. Co-signer of every transfer and the
    ///         only account allowed to {withdraw} leftover Ether.
    address public immutable acct1;

    /// @notice The other account funds toggle between.
    address public immutable acct2;

    /// @notice Ether sent on each toggle.
    uint256 public immutable amount;

    /// @notice Minimum seconds that must pass between two toggles.
    uint256 public immutable gapInSeconds;

    /// @notice Toggles remaining. (Named `maxToggles` in the original,
    ///         where it also counted down.)
    uint256 public togglesLeft;

    /// @notice Earliest block timestamp at which the next toggle may run.
    uint256 public nextTransferTime;

    /// @notice Sender of the previous toggle; used to enforce alternation.
    address private prevSender;

    /// @notice Emitted on every successful toggle.
    event Transfer(address indexed from, address indexed to, uint256 value);

    /// @notice Emitted when the creator withdraws leftover Ether.
    event FundsWithdrawn(address indexed to, uint256 value);

    /// @param _numOfToggles How many toggles to allow in total. Must be > 0.
    /// @param _gapInSeconds Minimum seconds between toggles.
    /// @param _receiver    The second account (`acct2`).
    /// @param _amount      Ether sent per toggle, in wei.
    constructor(uint256 _numOfToggles, uint256 _gapInSeconds, address _receiver, uint256 _amount) payable {
        require(_numOfToggles > 0, "numOfToggles must be > 0");
        require(_receiver != address(0), "receiver is the zero address");
        require(_receiver != msg.sender, "receiver must differ from creator");
        require(_amount > 0, "amount must be > 0");
        require(msg.value >= _amount, "insufficient funding");

        acct1 = msg.sender;
        acct2 = _receiver;
        amount = _amount;
        gapInSeconds = _gapInSeconds;
        togglesLeft = _numOfToggles;
        nextTransferTime = block.timestamp + _gapInSeconds;
    }

    /// @dev Reverts until the minimum gap since the last toggle has passed.
    modifier afterGap() {
        require(block.timestamp > nextTransferTime, "too soon");
        _;
    }

    /// @notice Send `amount` Ether from this contract to the other account.
    ///         Only `acct1`/`acct2` may call, they must strictly alternate,
    ///         the gap must have elapsed, and toggles must remain.
    function sendEther() external afterGap {
        // FIXED: the original read `msg.sender != acct1 || msg.sender != acct2`,
        // which is true for every possible caller, so sendEther could never
        // succeed. It must be `!= acct1 && != acct2` (i.e. caller is neither).
        require(msg.sender == acct1 || msg.sender == acct2, "only acct1 or acct2");

        // Prevent the same account from sending two in a row.
        require(msg.sender != prevSender, "same sender twice in a row");

        // FIXED: the original checked `maxToggles < 0` on an unsigned
        // integer, which is never true; the countdown then underflowed
        // and toggles were effectively unlimited.
        require(togglesLeft > 0, "no toggles left");
        require(address(this).balance >= amount, "insufficient balance");

        address to = msg.sender == acct1 ? acct2 : acct1;

        // Effects before the external call (checks-effects-interactions).
        // If the call below fails the whole transaction reverts, so these
        // updates are rolled back together with the failed transfer.
        prevSender = msg.sender;
        togglesLeft--;
        nextTransferTime = block.timestamp + gapInSeconds;

        // Use `call`, not the original `send`: `send` forwards only a
        // 2300-gas stipend, which breaks transfers to contract wallets
        // (and has since the Istanbul hard fork). A failed `send` was
        // also only partially handled in the original — the counters
        // below it still decremented.
        (bool success,) = to.call{value: amount}("");
        require(success, "transfer failed");

        emit Transfer(msg.sender, to, amount);
    }

    /// @notice Withdraw any Ether held by this contract to the creator.
    ///         Replaces the original `kill()`/`selfdestruct`, whose
    ///         behaviour changed with EIP-6780 (Cancun).
    function withdraw() external {
        require(msg.sender == acct1, "only acct1");

        uint256 balance = address(this).balance;
        require(balance > 0, "nothing to withdraw");

        (bool success,) = acct1.call{value: balance}("");
        require(success, "withdraw failed");

        emit FundsWithdrawn(acct1, balance);
    }

    /// @notice Allow top-ups after deployment (the original rejected all
    ///         plain Ether transfers via a throwing fallback).
    receive() external payable {}
}
