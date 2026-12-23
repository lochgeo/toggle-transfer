// SPDX-License-Identifier: GPL-3.0-only
pragma solidity ^0.8.24;

/// @title lochCoin
/// @notice A minimal ERC-20 token. The creator is credited with the
///         entire initial supply at deployment.
/// @dev Modernised from the original Solidity 0.4 `MyToken`. The event is
///      now the standard ERC-20 `Transfer` (the original used a custom
///      `notifyTransfer`, which wallets and indexers do not recognise),
///      `transfer` returns `bool` as the standard requires, and a proper
///      `approve`/`Approval` pair replaces the misleading
///      `approveAndCall` (which never actually called the spender).
contract LochCoin {
    /// @notice Human-readable token name.
    string public name;

    /// @notice Ticker symbol.
    string public symbol;

    /// @notice Number of decimal places used for display amounts.
    uint8 public decimals;

    /// @notice Total tokens in existence.
    uint256 public totalSupply;

    /// @notice Token balance of each account.
    mapping(address => uint256) public balanceOf;

    /// @notice Tokens each spender is allowed to withdraw from an owner.
    mapping(address => mapping(address => uint256)) public allowance;

    /// @notice Emitted whenever tokens move between accounts.
    event Transfer(address indexed from, address indexed to, uint256 value);

    /// @notice Emitted whenever an allowance is set or changed.
    event Approval(address indexed owner, address indexed spender, uint256 value);

    /// @param initialSupply Tokens credited to the deployer.
    /// @param tokenName     Human-readable name.
    /// @param decimalUnits  Display decimals.
    /// @param tokenSymbol   Ticker symbol.
    constructor(uint256 initialSupply, string memory tokenName, uint8 decimalUnits, string memory tokenSymbol) {
        balanceOf[msg.sender] = initialSupply;
        totalSupply = initialSupply;
        name = tokenName;
        symbol = tokenSymbol;
        decimals = decimalUnits;
    }

    /// @notice Send `_value` tokens from the caller to `_to`.
    /// @return success Always true; failures revert instead.
    function transfer(address _to, uint256 _value) external returns (bool) {
        require(_to != address(0), "transfer to the zero address");
        require(balanceOf[msg.sender] >= _value, "insufficient balance");

        // Solidity ^0.8 checks arithmetic by default, so the manual
        // overflow checks of the original are no longer needed.
        balanceOf[msg.sender] -= _value;
        balanceOf[_to] += _value;

        emit Transfer(msg.sender, _to, _value);
        return true;
    }

    /// @notice Allow `_spender` to withdraw up to `_value` tokens from
    ///         the caller's balance via {transferFrom}.
    /// @dev As with every ERC-20 `approve`, there is a well-known race
    ///      between a spender using an old allowance and a new one being
    ///      set; see the ERC-20 specification for details.
    /// @return success Always true; failures revert instead.
    function approve(address _spender, uint256 _value) external returns (bool) {
        return _approve(msg.sender, _spender, _value);
    }

    /// @notice Formerly the only way to grant an allowance. Kept for
    ///         compatibility with the original contract; despite the
    ///         name it does NOT call the spender, it only records the
    ///         allowance (exactly like {approve}). Prefer {approve}.
    /// @return success Always true; failures revert instead.
    function approveAndCall(address _spender, uint256 _value) external returns (bool) {
        return _approve(msg.sender, _spender, _value);
    }

    function _approve(address _owner, address _spender, uint256 _value) internal returns (bool) {
        require(_spender != address(0), "approve to the zero address");
        allowance[_owner][_spender] = _value;
        emit Approval(_owner, _spender, _value);
        return true;
    }

    /// @notice Move `_value` tokens from `_from` to `_to`, spending the
    ///         caller's allowance over `_from`'s balance.
    /// @return success Always true; failures revert instead.
    function transferFrom(address _from, address _to, uint256 _value) external returns (bool) {
        require(_to != address(0), "transfer to the zero address");
        require(balanceOf[_from] >= _value, "insufficient balance");
        require(_value <= allowance[_from][msg.sender], "insufficient allowance");

        balanceOf[_from] -= _value;
        balanceOf[_to] += _value;
        allowance[_from][msg.sender] -= _value;

        emit Transfer(_from, _to, _value);
        return true;
    }
}
