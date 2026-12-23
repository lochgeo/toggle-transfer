// SPDX-License-Identifier: GPL-3.0-only
pragma solidity ^0.8.24;

/// @title accountRegistry
/// @notice A name → account-details registry. The first caller to claim a
///         name owns its record and is the only one who can delete it;
///         after deletion the name can be claimed again.
/// @dev Modernised from the original Solidity 0.4 version. The original
///      had no way to read a record back (the mapping was private with
///      no getter) and deletion left the old strings in storage; both
///      are fixed here. See README.md.
contract AccountRegistry {
    struct RegistryEntry {
        address owner;
        string accNumber;
        string accName;
    }

    /// @dev `owner == address(0)` means "no record under this name".
    mapping(string => RegistryEntry) private records;

    /// @notice Emitted when a name is claimed.
    event RecordAdded(string indexed name, address indexed owner);

    /// @notice Emitted when a record is deleted.
    event RecordDeleted(string indexed name, address indexed owner);

    /// @notice Claim `_name` for the caller, storing the given details.
    /// @return _success False (with no state change) if the name is
    ///         already taken; true if the record was stored.
    function addRecord(string calldata _name, string calldata _accNumber, string calldata _accName)
        external
        returns (bool _success)
    {
        require(bytes(_name).length > 0, "name is empty");

        if (records[_name].owner == address(0)) {
            records[_name] = RegistryEntry(msg.sender, _accNumber, _accName);
            emit RecordAdded(_name, msg.sender);
            _success = true;
        } else {
            _success = false;
        }
    }

    /// @notice Delete the record under `_name`. Only its owner can do so;
    ///         calls from anyone else are silently ignored (as in the
    ///         original). Deleting clears the stored strings too, so a
    ///         re-claimed name never exposes the previous owner's data.
    function deleteRecord(string calldata _name) external {
        if (records[_name].owner == msg.sender) {
            address owner = records[_name].owner;
            delete records[_name];
            emit RecordDeleted(_name, owner);
        }
    }

    /// @notice Read back the record stored under `_name`.
    /// @dev Returns `owner == address(0)` and empty strings when no
    ///      record exists under that name.
    function getRecord(string calldata _name)
        external
        view
        returns (address owner, string memory accNumber, string memory accName)
    {
        RegistryEntry storage entry = records[_name];
        return (entry.owner, entry.accNumber, entry.accName);
    }
}
