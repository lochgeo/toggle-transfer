// SPDX-License-Identifier: GPL-3.0-only
pragma solidity ^0.8.24;

import "forge-std/Test.sol";
import {ToggleEther} from "../sol/lochToggleEther.sol";

contract ToggleEtherTest is Test {
    ToggleEther internal toggle;
    address internal acct1 = makeAddr("acct1");
    address internal acct2 = makeAddr("acct2");
    address internal stranger = makeAddr("stranger");

    uint256 internal constant AMOUNT = 0.01 ether;
    uint256 internal constant GAP = 30;

    function setUp() public {
        vm.deal(acct1, 10 ether);
        vm.prank(acct1);
        toggle = new ToggleEther{value: 1 ether}(3, GAP, acct2, AMOUNT);
    }

    function testConstructorState() public view {
        assertEq(toggle.acct1(), acct1);
        assertEq(toggle.acct2(), acct2);
        assertEq(toggle.amount(), AMOUNT);
        assertEq(toggle.togglesLeft(), 3);
        assertEq(toggle.nextTransferTime(), block.timestamp + GAP);
        assertEq(address(toggle).balance, 1 ether);
    }

    function testConstructorRejectsZeroReceiver() public {
        vm.prank(acct1);
        vm.expectRevert(bytes("receiver is the zero address"));
        new ToggleEther(1, GAP, address(0), AMOUNT);
    }

    function testConstructorRejectsSelfAsReceiver() public {
        vm.prank(acct1);
        vm.expectRevert(bytes("receiver must differ from creator"));
        new ToggleEther(1, GAP, acct1, AMOUNT);
    }

    function testConstructorRejectsZeroToggles() public {
        vm.prank(acct1);
        vm.expectRevert(bytes("numOfToggles must be > 0"));
        new ToggleEther(0, GAP, acct2, AMOUNT);
    }

    function testConstructorRejectsUnderfunding() public {
        vm.prank(acct1);
        vm.expectRevert(bytes("insufficient funding"));
        new ToggleEther(1, GAP, acct2, AMOUNT);
    }

    /// Regression test: the original `||` bug made every call revert.
    function testAcct1CanSendAfterGap() public {
        vm.warp(block.timestamp + GAP + 1);

        uint256 before = acct2.balance;
        vm.prank(acct1);
        toggle.sendEther();

        assertEq(acct2.balance, before + AMOUNT);
        assertEq(toggle.togglesLeft(), 2);
        assertEq(toggle.nextTransferTime(), block.timestamp + GAP);
    }

    function testTooSoonReverts() public {
        vm.prank(acct1);
        vm.expectRevert(bytes("too soon"));
        toggle.sendEther();
    }

    function testStrangerReverts() public {
        vm.warp(block.timestamp + GAP + 1);
        vm.prank(stranger);
        vm.expectRevert(bytes("only acct1 or acct2"));
        toggle.sendEther();
    }

    function testSameSenderTwiceReverts() public {
        vm.warp(block.timestamp + GAP + 1);
        vm.prank(acct1);
        toggle.sendEther();

        vm.warp(block.timestamp + GAP + 1);
        vm.prank(acct1);
        vm.expectRevert(bytes("same sender twice in a row"));
        toggle.sendEther();
    }

    function testAlternatesBetweenAccounts() public {
        vm.warp(block.timestamp + GAP + 1);
        vm.prank(acct1);
        toggle.sendEther();
        assertEq(acct2.balance, AMOUNT);

        vm.warp(block.timestamp + GAP + 1);
        uint256 acct1Before = acct1.balance;
        vm.prank(acct2);
        toggle.sendEther();
        assertEq(acct1.balance, acct1Before + AMOUNT);
        assertEq(toggle.togglesLeft(), 1);
    }

    /// Regression test: the original `< 0` check on a uint never fired
    /// and the counter underflowed, allowing unlimited toggles.
    function testExhaustedTogglesRevert() public {
        // Burn all 3 toggles, alternating senders.
        address[3] memory senders = [acct1, acct2, acct1];
        for (uint256 i = 0; i < 3; i++) {
            vm.warp(block.timestamp + GAP + 1);
            vm.prank(senders[i]);
            toggle.sendEther();
        }
        assertEq(toggle.togglesLeft(), 0);

        vm.warp(block.timestamp + GAP + 1);
        vm.prank(acct2);
        vm.expectRevert(bytes("no toggles left"));
        toggle.sendEther();
    }

    function testWithdrawOnlyByCreator() public {
        vm.prank(acct2);
        vm.expectRevert(bytes("only acct1"));
        toggle.withdraw();
    }

    function testWithdrawSweepsBalanceToCreator() public {
        uint256 before = acct1.balance;
        vm.prank(acct1);
        toggle.withdraw();
        assertEq(acct1.balance, before + 1 ether);
        assertEq(address(toggle).balance, 0);
    }

    function testEmitsTransfer() public {
        vm.warp(block.timestamp + GAP + 1);
        vm.expectEmit(true, true, false, true, address(toggle));
        emit ToggleEther.Transfer(acct1, acct2, AMOUNT);
        vm.prank(acct1);
        toggle.sendEther();
    }
}
