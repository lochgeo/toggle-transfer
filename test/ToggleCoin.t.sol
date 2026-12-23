// SPDX-License-Identifier: GPL-3.0-only
pragma solidity ^0.8.24;

import "forge-std/Test.sol";
import {ToggleCoin} from "../sol/lochToggleCoin.sol";
import {LochCoin} from "../sol/lochCoin.sol";

contract ToggleCoinTest is Test {
    LochCoin internal coin;
    ToggleCoin internal toggle;
    address internal acct1 = makeAddr("acct1");
    address internal acct2 = makeAddr("acct2");
    address internal stranger = makeAddr("stranger");

    uint256 internal constant AMOUNT = 100;
    uint256 internal constant GAP = 30;

    function setUp() public {
        vm.prank(acct1);
        coin = new LochCoin(10_000, "L2", 0, "#");

        vm.startPrank(acct1);
        toggle = new ToggleCoin(3, GAP, acct2, address(coin), AMOUNT);
        coin.approve(address(toggle), AMOUNT * 10);
        vm.stopPrank();

        // Give acct2 tokens and an allowance so it can toggle back.
        vm.prank(acct1);
        coin.transfer(acct2, 1_000);
        vm.prank(acct2);
        coin.approve(address(toggle), AMOUNT * 10);
    }

    function testConstructorRejectsZeroToken() public {
        vm.prank(acct1);
        vm.expectRevert(bytes("token is the zero address"));
        new ToggleCoin(1, GAP, acct2, address(0), AMOUNT);
    }

    function testAcct1CanSendAfterGap() public {
        vm.warp(block.timestamp + GAP + 1);

        uint256 acct1Before = coin.balanceOf(acct1);
        vm.prank(acct1);
        toggle.sendCoin();

        assertEq(coin.balanceOf(acct2), 1_000 + AMOUNT);
        assertEq(coin.balanceOf(acct1), acct1Before - AMOUNT);
        assertEq(toggle.togglesLeft(), 2);
    }

    function testAlternatesBetweenAccounts() public {
        vm.warp(block.timestamp + GAP + 1);
        vm.prank(acct1);
        toggle.sendCoin();

        vm.warp(block.timestamp + GAP + 1);
        vm.prank(acct2);
        toggle.sendCoin();

        assertEq(coin.balanceOf(acct2), 1_000);
        assertEq(toggle.togglesLeft(), 1);
    }

    function testTooSoonReverts() public {
        vm.prank(acct1);
        vm.expectRevert(bytes("too soon"));
        toggle.sendCoin();
    }

    function testStrangerReverts() public {
        vm.warp(block.timestamp + GAP + 1);
        vm.prank(stranger);
        vm.expectRevert(bytes("only acct1 or acct2"));
        toggle.sendCoin();
    }

    function testSameSenderTwiceReverts() public {
        vm.warp(block.timestamp + GAP + 1);
        vm.prank(acct1);
        toggle.sendCoin();

        vm.warp(block.timestamp + GAP + 1);
        vm.prank(acct1);
        vm.expectRevert(bytes("same sender twice in a row"));
        toggle.sendCoin();
    }

    /// Without an allowance the token transfer reverts, and the toggle
    /// must not be consumed (state rolls back with the revert).
    function testMissingAllowanceRevertsAndKeepsToggle() public {
        // Fund the creator so the balance check passes and the missing
        // allowance is what actually fails.
        vm.prank(acct1);
        coin.transfer(stranger, 1_000);
        ToggleCoin fresh = _deployFor(stranger);
        vm.warp(block.timestamp + GAP + 1);
        vm.prank(stranger);
        vm.expectRevert(bytes("insufficient allowance"));
        fresh.sendCoin();
        assertEq(fresh.togglesLeft(), 3);
    }

    /// Regression test: the original `< 0` check on a uint never fired
    /// and the counter underflowed, allowing unlimited toggles.
    function testExhaustedTogglesRevert() public {
        address[3] memory senders = [acct1, acct2, acct1];
        for (uint256 i = 0; i < 3; i++) {
            vm.warp(block.timestamp + GAP + 1);
            vm.prank(senders[i]);
            toggle.sendCoin();
        }
        assertEq(toggle.togglesLeft(), 0);

        vm.warp(block.timestamp + GAP + 1);
        vm.prank(acct2);
        vm.expectRevert(bytes("no toggles left"));
        toggle.sendCoin();
    }

    function testEmitsTransfer() public {
        vm.warp(block.timestamp + GAP + 1);
        vm.expectEmit(true, true, false, true, address(toggle));
        emit ToggleCoin.Transfer(acct1, acct2, AMOUNT);
        vm.prank(acct1);
        toggle.sendCoin();
    }

    function _deployFor(address creator) internal returns (ToggleCoin) {
        vm.prank(creator);
        return new ToggleCoin(3, GAP, acct2, address(coin), AMOUNT);
    }
}
