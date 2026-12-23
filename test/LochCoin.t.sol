// SPDX-License-Identifier: GPL-3.0-only
pragma solidity ^0.8.24;

import "forge-std/Test.sol";
import {LochCoin} from "../sol/lochCoin.sol";

contract LochCoinTest is Test {
    LochCoin internal coin;
    address internal owner = makeAddr("owner");
    address internal spender = makeAddr("spender");
    address internal receiver = makeAddr("receiver");

    function setUp() public {
        vm.prank(owner);
        coin = new LochCoin(10_000, "L2", 0, "#");
    }

    function testMetadataAndInitialSupply() public view {
        assertEq(coin.name(), "L2");
        assertEq(coin.symbol(), "#");
        assertEq(coin.decimals(), 0);
        assertEq(coin.totalSupply(), 10_000);
        assertEq(coin.balanceOf(owner), 10_000);
    }

    function testTransferMovesBalanceAndReturnsTrue() public {
        vm.prank(owner);
        assertTrue(coin.transfer(receiver, 250));
        assertEq(coin.balanceOf(owner), 9_750);
        assertEq(coin.balanceOf(receiver), 250);
    }

    function testTransferEmitsStandardTransfer() public {
        vm.expectEmit(true, true, false, true, address(coin));
        emit LochCoin.Transfer(owner, receiver, 10);
        vm.prank(owner);
        coin.transfer(receiver, 10);
    }

    function testTransferRevertsOnInsufficientBalance() public {
        vm.prank(receiver);
        vm.expectRevert(bytes("insufficient balance"));
        coin.transfer(owner, 1);
    }

    function testTransferRevertsToZeroAddress() public {
        vm.prank(owner);
        vm.expectRevert(bytes("transfer to the zero address"));
        coin.transfer(address(0), 1);
    }

    function testApproveSetsAllowanceAndEmitsApproval() public {
        vm.expectEmit(true, true, false, true, address(coin));
        emit LochCoin.Approval(owner, spender, 500);
        vm.prank(owner);
        assertTrue(coin.approve(spender, 500));
        assertEq(coin.allowance(owner, spender), 500);
    }

    /// `approveAndCall` is kept as a compatibility alias; it records the
    /// allowance exactly like `approve` (it never called the spender).
    function testApproveAndCallAliasSetsAllowance() public {
        vm.prank(owner);
        assertTrue(coin.approveAndCall(spender, 42));
        assertEq(coin.allowance(owner, spender), 42);
    }

    function testTransferFromSpendsAllowance() public {
        vm.prank(owner);
        coin.approve(spender, 300);

        vm.prank(spender);
        assertTrue(coin.transferFrom(owner, receiver, 120));

        assertEq(coin.balanceOf(receiver), 120);
        assertEq(coin.allowance(owner, spender), 180);
    }

    function testTransferFromRevertsBeyondAllowance() public {
        vm.prank(owner);
        coin.approve(spender, 10);

        vm.prank(spender);
        vm.expectRevert(bytes("insufficient allowance"));
        coin.transferFrom(owner, receiver, 11);
    }
}
