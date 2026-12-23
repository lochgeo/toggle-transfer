// SPDX-License-Identifier: GPL-3.0-only
pragma solidity ^0.8.24;

/// @notice Minimal ERC-20 surface ToggleCoin needs. Declaring the `bool`
///         return value lets ToggleCoin check that a transfer succeeded —
///         the original interface omitted it and ignored failures.
interface IERC20TransferFrom {
    function transferFrom(address _from, address _to, uint256 _value) external returns (bool success);
}

/// @title toggleCoin
/// @notice Like {ToggleEther}, but toggles an ERC-20 token between two
///         accounts instead of Ether. Each toggle moves `amount` tokens
///         out of the caller's balance via `transferFrom`, so both
///         accounts must first `approve` this contract to spend tokens.
/// @dev Modernised from the original Solidity 0.4 version. See README.md
///      ("Fixes and changes") for the bugs corrected in this rewrite.
contract ToggleCoin {
    /// @notice The contract creator. One of the two toggling accounts.
    address public immutable acct1;

    /// @notice The other toggling account.
    address public immutable acct2;

    /// @notice The token being toggled.
    IERC20TransferFrom public immutable lochCoin;

    /// @notice Tokens moved on each toggle.
    uint256 public immutable amount;

    /// @notice Minimum seconds that must pass between two toggles.
    uint256 public immutable gapInSeconds;

    /// @notice Toggles remaining.
    uint256 public togglesLeft;

    /// @notice Earliest block timestamp at which the next toggle may run.
    uint256 public nextTransferTime;

    /// @notice Sender of the previous toggle; used to enforce alternation.
    address private prevSender;

    /// @notice Emitted on every successful toggle. (The original source
    ///         declared no event here, although its compiled ABI did.)
    event Transfer(address indexed from, address indexed to, uint256 value);

    /// @param _numOfToggles How many toggles to allow in total. Must be > 0.
    /// @param _gapInSeconds Minimum seconds between toggles.
    /// @param _receiver    The second account (`acct2`).
    /// @param _token       Address of the ERC-20 token contract.
    /// @param _amount      Tokens moved per toggle.
    constructor(uint256 _numOfToggles, uint256 _gapInSeconds, address _receiver, address _token, uint256 _amount) {
        require(_numOfToggles > 0, "numOfToggles must be > 0");
        require(_receiver != address(0), "receiver is the zero address");
        require(_receiver != msg.sender, "receiver must differ from creator");
        require(_token != address(0), "token is the zero address");
        require(_amount > 0, "amount must be > 0");

        acct1 = msg.sender;
        acct2 = _receiver;
        togglesLeft = _numOfToggles;
        gapInSeconds = _gapInSeconds;
        nextTransferTime = block.timestamp + _gapInSeconds;
        lochCoin = IERC20TransferFrom(_token);
        amount = _amount;
    }

    /// @dev Reverts until the minimum gap since the last toggle has passed.
    modifier afterGap() {
        require(block.timestamp > nextTransferTime, "too soon");
        _;
    }

    /// @notice Move `amount` tokens from the caller to the other account.
    ///         Only `acct1`/`acct2` may call, they must strictly alternate,
    ///         the gap must have elapsed, and toggles must remain. The
    ///         caller must have approved this contract for at least
    ///         `amount` tokens.
    function sendCoin() external afterGap {
        require(msg.sender == acct1 || msg.sender == acct2, "only acct1 or acct2");

        // Prevent the same account from sending two in a row.
        require(msg.sender != prevSender, "same sender twice in a row");

        // FIXED: the original checked `togglesLeft < 0` on an unsigned
        // integer, which is never true; the countdown then underflowed
        // and toggles were effectively unlimited.
        require(togglesLeft > 0, "no toggles left");

        address to = msg.sender == acct1 ? acct2 : acct1;

        // Effects before the external call; a failed transfer below
        // reverts the whole transaction, rolling these back with it.
        prevSender = msg.sender;
        togglesLeft--;
        nextTransferTime = block.timestamp + gapInSeconds;

        // FIXED: the original ignored the result of `transferFrom`, so a
        // token that reports failure instead of reverting would still
        // consume a toggle and advance the state machine.
        require(lochCoin.transferFrom(msg.sender, to, amount), "transfer failed");

        emit Transfer(msg.sender, to, amount);
    }
}
