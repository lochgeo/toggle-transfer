// SPDX-License-Identifier: GPL-3.0-only
pragma solidity ^0.8.24;

import "forge-std/Test.sol";
import {AccountRegistry} from "../sol/accountRegistry.sol";

contract AccountRegistryTest is Test {
    AccountRegistry internal registry;
    address internal alice = makeAddr("alice");
    address internal bob = makeAddr("bob");

    function setUp() public {
        registry = new AccountRegistry();
    }

    function testAddAndReadBack() public {
        vm.prank(alice);
        assertTrue(registry.addRecord("alice-main", "ACC-1", "Alice A"));

        (address owner, string memory accNumber, string memory accName) = registry.getRecord("alice-main");
        assertEq(owner, alice);
        assertEq(accNumber, "ACC-1");
        assertEq(accName, "Alice A");
    }

    function testDuplicateNameRejected() public {
        vm.prank(alice);
        registry.addRecord("taken", "ACC-1", "Alice A");

        vm.prank(bob);
        assertFalse(registry.addRecord("taken", "ACC-2", "Bob B"));

        (address owner,,) = registry.getRecord("taken");
        assertEq(owner, alice);
    }

    function testEmptyNameReverts() public {
        vm.prank(alice);
        vm.expectRevert(bytes("name is empty"));
        registry.addRecord("", "ACC-1", "Alice A");
    }

    function testUnknownNameReadsAsEmpty() public view {
        (address owner, string memory accNumber, string memory accName) = registry.getRecord("nope");
        assertEq(owner, address(0));
        assertEq(accNumber, "");
        assertEq(accName, "");
    }

    function testOwnerCanDeleteAndDataIsCleared() public {
        vm.prank(alice);
        registry.addRecord("alice-main", "ACC-1", "Alice A");

        vm.prank(alice);
        registry.deleteRecord("alice-main");

        (address owner, string memory accNumber, string memory accName) = registry.getRecord("alice-main");
        assertEq(owner, address(0));
        assertEq(accNumber, "");
        assertEq(accName, "");
    }

    function testNonOwnerCannotDelete() public {
        vm.prank(alice);
        registry.addRecord("alice-main", "ACC-1", "Alice A");

        vm.prank(bob);
        registry.deleteRecord("alice-main");

        (address owner,,) = registry.getRecord("alice-main");
        assertEq(owner, alice);
    }

    function testNameCanBeReclaimedAfterDelete() public {
        vm.prank(alice);
        registry.addRecord("shared", "ACC-1", "Alice A");
        vm.prank(alice);
        registry.deleteRecord("shared");

        vm.prank(bob);
        assertTrue(registry.addRecord("shared", "ACC-2", "Bob B"));

        (address owner, string memory accNumber,) = registry.getRecord("shared");
        assertEq(owner, bob);
        assertEq(accNumber, "ACC-2");
    }
}
