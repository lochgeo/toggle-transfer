// SPDX-License-Identifier: GPL-3.0-only
pragma solidity ^0.8.24;

/// @title accountRegistry2
/// @notice Lets a seller register account numbers and authorise buyers
///         (identified by email) against them. Authorisation is proven
///         by storing a hash of `(seller, buyer email, account number)`
///         on-chain; anyone can later ask {ViewAccount} whether a given
///         triple was authorised.
///
/// @dev Modernised from the original Solidity 0.4 version. The authorise/
///      verify scheme is unchanged, including its caveat: the hash is
///      derived only from values anyone who knows them can recompute
///      (seller address, buyer email, account number), so it proves a
///      seller authorised that exact triple — it is not a secret-bearing
///      credential. See README.md ("Security notes").
///
///      Function names keep their original capitalisation so existing
///      callers' selectors keep working.
contract AccountRegistry2 {
    struct AccDet {
        string acNum;
        string acName;
    }

    struct THashes {
        bytes32 tHashKey;
    }

    /// @dev Accounts registered by each seller.
    mapping(address => AccDet[]) private accountsMap;

    /// @dev Authorisation hashes granted by each seller. Revoked entries
    ///      are zeroed in place (tombstones), never removed.
    mapping(address => THashes[]) private tHashMap;

    /// @notice Emitted with the textual outcome of every operation.
    event NotifyResult(address seller, string result);

    /// @notice Register `_accountNumber` for the seller.
    /// @dev Only the seller themself may call. Re-registering an
    ///      already-known account number is reported, not stored twice.
    function StoreAccount(address seller, string calldata accountNumber, string calldata accountName)
        external
        returns (string memory result)
    {
        require(msg.sender == seller, "only the seller can store accounts");

        uint256 accountsLen = accountsMap[msg.sender].length;
        for (uint256 i = 0; i < accountsLen; i++) {
            if (_isEqual(accountNumber, accountsMap[msg.sender][i].acNum)) {
                result = "Account already registered";
                emit NotifyResult(seller, result);
                return result;
            }
        }

        accountsMap[msg.sender].push(AccDet(accountNumber, accountName));
        result = "Account registered";
        emit NotifyResult(seller, result);
        return result;
    }

    /// @notice Authorise `_buyerEmail` for `_accountNumber`.
    /// @dev Only the seller themself may call, and only for account
    ///      numbers they have registered.
    function Authorize(address seller, string calldata buyerEmail, string calldata accountNumber)
        external
        returns (string memory result)
    {
        require(msg.sender == seller, "only the seller can authorise");

        uint256 accountsLen = accountsMap[msg.sender].length;
        if (accountsLen == 0) {
            result = "No Accounts";
            emit NotifyResult(seller, result);
            return result;
        }

        // Loop through the seller's accounts looking for a match.
        for (uint256 i = 0; i < accountsLen; i++) {
            if (_isEqual(accountNumber, accountsMap[msg.sender][i].acNum)) {
                bytes32 currentHash = _authHash(seller, buyerEmail, accountNumber);
                tHashMap[msg.sender].push(THashes(currentHash));
                result = "Buyer Authorised";
                emit NotifyResult(seller, result);
                return result;
            }
        }

        result = "Buyer Not Authorised";
        emit NotifyResult(seller, result);
        return result;
    }

    /// @notice Check whether `(seller, buyerEmail, accountNumber)` was
    ///         authorised. Callable by anyone (e.g. the buyer).
    function ViewAccount(address seller, string calldata buyerEmail, string calldata accountNumber)
        external
        returns (string memory result)
    {
        bytes32 currentHash = _authHash(seller, buyerEmail, accountNumber);

        // Seller has not provided any authorisations.
        uint256 hashesLen = tHashMap[seller].length;
        if (hashesLen == 0) {
            return "No Authorisation";
        }

        // Loop through the seller's authorisations for a match.
        for (uint256 i = 0; i < hashesLen; i++) {
            if (currentHash == tHashMap[seller][i].tHashKey) {
                result = "Valid account";
                emit NotifyResult(seller, result);
                return result;
            }
        }

        result = "Account not Valid";
        emit NotifyResult(seller, result);
        return result;
    }

    /// @notice Revoke a previously granted authorisation.
    /// @dev Only the seller themself may call. The matching entry is
    ///      zeroed (the original assigned an empty string literal to a
    ///      bytes32); the array slot is kept as a tombstone.
    function Revoke(address seller, string calldata buyerEmail, string calldata accountNumber)
        external
        returns (string memory result)
    {
        require(msg.sender == seller, "only the seller can revoke");

        bytes32 currentHash = _authHash(seller, buyerEmail, accountNumber);

        // Seller has not provided any authorisations.
        uint256 hashesLen = tHashMap[seller].length;
        if (hashesLen == 0) {
            result = "No Authorisation to be revoked";
            emit NotifyResult(seller, result);
            return result;
        }

        // Loop through the seller's authorisations for a match.
        for (uint256 i = 0; i < hashesLen; i++) {
            if (currentHash == tHashMap[seller][i].tHashKey) {
                delete tHashMap[seller][i].tHashKey;
                result = "Authorization revoked";
                emit NotifyResult(seller, result);
                return result;
            }
        }

        result = "No Authorisation to be revoked";
        emit NotifyResult(seller, result);
        return result;
    }

    /// @dev The authorisation hash: keccak256 of the packed triple.
    ///      (0.4's `sha3(a, b, c)` was packed hashing, so this preserves
    ///      the original semantics.)
    function _authHash(address seller, string calldata buyerEmail, string calldata accountNumber)
        private
        pure
        returns (bytes32)
    {
        return keccak256(abi.encodePacked(seller, buyerEmail, accountNumber));
    }

    /// @dev String equality. Replaces the original hand-rolled `Compare`
    ///      (only ever used to test for equality) and the `toString`
    ///      helper that packed a raw address into a string and was
    ///      emitted as a "result" before the caller was even checked.
    function _isEqual(string memory a, string memory b) private pure returns (bool) {
        return keccak256(bytes(a)) == keccak256(bytes(b));
    }
}
